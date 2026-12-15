import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    switchWidth: Kirigami.Units.gridUnit * 10
    switchHeight: Kirigami.Units.gridUnit * 10

    // Live clock state
    property date now: new Date()
    property bool isDark: Kirigami.Theme.backgroundColor.hslLightness < 0.5

    // Neo-Win98 Light & Dark palette
    readonly property color bgFace: isDark ? "#2b2b2b" : "#c0c0c0"
    readonly property color bgField: isDark ? "#1c1c1c" : "#ffffff"
    readonly property color bgButton: isDark ? "#383838" : "#c0c0c0"
    readonly property color bgButtonHover: isDark ? "#444444" : "#d4d0c8"
    readonly property color bevelLight: isDark ? "#585858" : "#ffffff"
    readonly property color bevelMidLight: isDark ? "#3f3f3f" : "#dfdfdf"
    readonly property color bevelShadow: isDark ? "#161616" : "#808080"
    readonly property color bevelDark: isDark ? "#0a0a0a" : "#404040"
    readonly property color textMain: isDark ? "#e6e6e6" : "#000000"
    readonly property color textMuted: isDark ? "#888888" : "#808080"
    readonly property color navyStart: "#000080"
    readonly property color navyEnd: "#1084d0"
    readonly property color clockTeal: isDark ? "#20b2aa" : "#008080"

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var weekdayNamesFull: [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    ]
    readonly property var weekdayHeaders: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

    function pad2(n) {
        return n < 10 ? "0" + n : String(n);
    }

    function formatTimeHM(d) {
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes());
    }

    function formatTimeHMS(d) {
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes()) + ":" + pad2(d.getSeconds());
    }

    function formatFullDate(d) {
        return weekdayNamesFull[d.getDay()] + ", " + monthNames[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear();
    }

    function formatTimezone(d) {
        var offsetMin = -d.getTimezoneOffset();
        var sign = offsetMin >= 0 ? "+" : "-";
        var absMin = Math.abs(offsetMin);
        var h = Math.floor(absMin / 60);
        var m = absMin % 60;
        return "UTC" + sign + pad2(h) + ":" + pad2(m);
    }

    // Tick every second while popup is open; every 15s when collapsed to save CPU
    Timer {
        id: clockTimer
        interval: root.expanded ? 1000 : 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    onExpandedChanged: {
        if (expanded) {
            root.now = new Date();
        }
    }

    toolTipMainText: formatTimeHM(root.now)
    toolTipSubText: formatFullDate(root.now)

    // =========================================================================
    // Compact Representation: Classic Win98 sunken tray clock (24h)
    // =========================================================================
    compactRepresentation: MouseArea {
        id: compactClock
        Layout.minimumWidth: Math.max(66, clockText.implicitWidth + 20)
        Layout.preferredWidth: Layout.minimumWidth
        Layout.fillHeight: true
        implicitWidth: Layout.minimumWidth
        implicitHeight: Math.max(24, clockText.implicitHeight + 8)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expanded = !root.expanded

        // Sunken 3D Win98 tray recess
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 3
            anchors.bottomMargin: 3
            anchors.leftMargin: 2
            anchors.rightMargin: 2
            color: compactClock.containsMouse ? root.bgButtonHover : root.bgFace

            // Top & Left dark shadow (sunken)
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: root.bevelShadow
            }
            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: 1
                color: root.bevelShadow
            }
            // Bottom & Right highlight (sunken)
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: root.bevelLight
            }
            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                width: 1
                color: root.bevelLight
            }

            Text {
                id: clockText
                anchors.centerIn: parent
                text: root.formatTimeHM(root.now)
                color: root.textMain
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }

    // =========================================================================
    // Full Representation: Classic Win98 "Propiedades de Fecha y Hora"
    // =========================================================================
    fullRepresentation: Rectangle {
        id: popupRoot
        Layout.minimumWidth: 460
        Layout.preferredWidth: 460
        Layout.minimumHeight: 295
        Layout.preferredHeight: 295
        color: root.bgFace

        property int viewYear: root.now.getFullYear()
        property int viewMonth: root.now.getMonth()
        property int selectedYear: root.now.getFullYear()
        property int selectedMonth: root.now.getMonth()
        property int selectedDay: root.now.getDate()

        function resetToToday() {
            var d = new Date();
            root.now = d;
            viewYear = d.getFullYear();
            viewMonth = d.getMonth();
            selectedYear = d.getFullYear();
            selectedMonth = d.getMonth();
            selectedDay = d.getDate();
        }

        function prevMonth() {
            if (viewMonth === 0) {
                viewMonth = 11;
                viewYear -= 1;
            } else {
                viewMonth -= 1;
            }
        }

        function nextMonth() {
            if (viewMonth === 11) {
                viewMonth = 0;
                viewYear += 1;
            } else {
                viewMonth += 1;
            }
        }

        function buildCalendarCells(year, month) {
            var cells = [];
            var firstOfMonth = new Date(year, month, 1);
            // Monday = 0 ... Sunday = 6
            var startOffset = (firstOfMonth.getDay() + 6) % 7;
            var daysInMonth = new Date(year, month + 1, 0).getDate();
            var daysInPrevMonth = new Date(year, month, 0).getDate();

            var prevY = month === 0 ? year - 1 : year;
            var prevM = month === 0 ? 11 : month - 1;
            var nextY = month === 11 ? year + 1 : year;
            var nextM = month === 11 ? 0 : month + 1;

            for (var i = 0; i < 42; i++) {
                if (i < startOffset) {
                    cells.push({
                        day: daysInPrevMonth - startOffset + i + 1,
                        month: prevM,
                        year: prevY,
                        inMonth: false
                    });
                } else if (i < startOffset + daysInMonth) {
                    cells.push({
                        day: i - startOffset + 1,
                        month: month,
                        year: year,
                        inMonth: true
                    });
                } else {
                    cells.push({
                        day: i - startOffset - daysInMonth + 1,
                        month: nextM,
                        year: nextY,
                        inMonth: false
                    });
                }
            }
            return cells;
        }

        property var calendarCells: buildCalendarCells(viewYear, viewMonth)

        Connections {
            target: root
            function onExpandedChanged() {
                if (root.expanded) {
                    popupRoot.resetToToday();
                }
            }
        }

        // Outer raised 3D Win98 window border
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelLight }
        Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: root.bevelLight }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelDark }
        Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: root.bevelDark }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 8

            // =================================================================
            // Classic Win98 Navy Titlebar
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.navyStart }
                    GradientStop { position: 1.0; color: root.navyEnd }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 3
                    spacing: 6

                    Text {
                        text: "Date/Time Properties"
                        color: "#ffffff"
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pixelSize: 12
                        font.bold: true
                        Layout.fillWidth: true
                    }

                    // Classic Win98 raised [x] close button
                    Rectangle {
                        id: closeBtn
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 16
                        color: closeMouse.pressed ? root.bevelShadow : root.bgButton

                        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: closeMouse.pressed ? root.bevelDark : root.bevelLight }
                        Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: closeMouse.pressed ? root.bevelDark : root.bevelLight }
                        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: closeMouse.pressed ? root.bevelLight : root.bevelDark }
                        Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: closeMouse.pressed ? root.bevelLight : root.bevelDark }

                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: root.textMain
                            font.pixelSize: 13
                            font.bold: true
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.expanded = false
                        }
                    }
                }
            }

            // =================================================================
            // Main Content: Left = Fecha (Calendar), Right = Hora (Analog + Digital)
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                spacing: 10

                // -------------------------------------------------------------
                // LEFT GROUPBOX: FECHA
                // -------------------------------------------------------------
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 250

                    // Etched Win98 GroupBox border
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 7
                        color: "transparent"
                        border.width: 1
                        border.color: root.bevelShadow
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 8
                        anchors.leftMargin: 1
                        anchors.rightMargin: -1
                        anchors.bottomMargin: -1
                        color: "transparent"
                        border.width: 1
                        border.color: root.bevelLight
                        z: -1
                    }

                    // GroupBox label
                    Rectangle {
                        x: 8
                        y: 0
                        width: fechaLbl.implicitWidth + 8
                        height: 14
                        color: root.bgFace
                        Text {
                            id: fechaLbl
                            anchors.centerIn: parent
                            text: "Date"
                            color: root.textMain
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: 11
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: 18
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.bottomMargin: 8
                        spacing: 6

                        // Month/Year navigation bar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            // Prev month button
                            Rectangle {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                color: prevMouse.pressed ? root.bevelShadow : (prevMouse.containsMouse ? root.bgButtonHover : root.bgButton)
                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: prevMouse.pressed ? root.bevelDark : root.bevelLight }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: prevMouse.pressed ? root.bevelDark : root.bevelLight }
                                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: prevMouse.pressed ? root.bevelLight : root.bevelDark }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: prevMouse.pressed ? root.bevelLight : root.bevelDark }

                                Text {
                                    anchors.centerIn: parent
                                    text: "◀"
                                    color: root.textMain
                                    font.pixelSize: 9
                                }
                                MouseArea {
                                    id: prevMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popupRoot.prevMonth()
                                }
                            }

                            // Month + Year sunken box
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22
                                color: root.bgField
                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelShadow }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: root.bevelShadow }
                                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelLight }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: root.bevelLight }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.monthNames[popupRoot.viewMonth] + " " + popupRoot.viewYear
                                    color: root.textMain
                                    font.family: Kirigami.Theme.defaultFont.family
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            // Next month button
                            Rectangle {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                color: nextMouse.pressed ? root.bevelShadow : (nextMouse.containsMouse ? root.bgButtonHover : root.bgButton)
                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: nextMouse.pressed ? root.bevelDark : root.bevelLight }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: nextMouse.pressed ? root.bevelDark : root.bevelLight }
                                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: nextMouse.pressed ? root.bevelLight : root.bevelDark }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: nextMouse.pressed ? root.bevelLight : root.bevelDark }

                                Text {
                                    anchors.centerIn: parent
                                    text: "▶"
                                    color: root.textMain
                                    font.pixelSize: 9
                                }
                                MouseArea {
                                    id: nextMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popupRoot.nextMonth()
                                }
                            }

                            // "Today" button
                            Rectangle {
                                Layout.preferredWidth: 46
                                Layout.preferredHeight: 22
                                color: todayMouse.pressed ? root.bevelShadow : (todayMouse.containsMouse ? root.bgButtonHover : root.bgButton)
                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: todayMouse.pressed ? root.bevelDark : root.bevelLight }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: todayMouse.pressed ? root.bevelDark : root.bevelLight }
                                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: todayMouse.pressed ? root.bevelLight : root.bevelDark }
                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: todayMouse.pressed ? root.bevelLight : root.bevelDark }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Today"
                                    color: root.textMain
                                    font.family: Kirigami.Theme.defaultFont.family
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: todayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: popupRoot.resetToToday()
                                }
                            }
                        }

                        // Sunken Calendar Box (Header + 6x7 Grid)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: root.bgField

                            // Sunken 3D border
                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelShadow; z: 2 }
                            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: root.bevelShadow; z: 2 }
                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelLight; z: 2 }
                            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: root.bevelLight; z: 2 }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 2
                                spacing: 0

                                // Weekday headers bar (classic dark gray / navy strip)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 20
                                    color: root.isDark ? "#383838" : "#808080"

                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: 0
                                        Repeater {
                                            model: root.weekdayHeaders
                                            Text {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                text: modelData
                                                color: "#ffffff"
                                                font.family: Kirigami.Theme.defaultFont.family
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                        }
                                    }
                                }

                                // 6x7 Days Grid
                                GridLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    columns: 7
                                    rows: 6
                                    columnSpacing: 0
                                    rowSpacing: 0

                                    Repeater {
                                        model: popupRoot.calendarCells

                                        Rectangle {
                                            required property var modelData
                                            readonly property bool isToday:
                                                modelData.year === root.now.getFullYear() &&
                                                modelData.month === root.now.getMonth() &&
                                                modelData.day === root.now.getDate()
                                            readonly property bool isSelected:
                                                modelData.year === popupRoot.selectedYear &&
                                                modelData.month === popupRoot.selectedMonth &&
                                                modelData.day === popupRoot.selectedDay

                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            color: isSelected
                                                ? root.navyStart
                                                : (dayMouse.containsMouse ? root.bgButtonHover : "transparent")
                                            border.width: isToday && !isSelected ? 1 : 0
                                            border.color: root.clockTeal

                                            Text {
                                                anchors.centerIn: parent
                                                text: String(modelData.day)
                                                color: isSelected
                                                    ? "#ffffff"
                                                    : (modelData.inMonth ? root.textMain : root.textMuted)
                                                font.family: Kirigami.Theme.defaultFont.family
                                                font.pixelSize: 11
                                                font.bold: isToday || isSelected
                                            }

                                            MouseArea {
                                                id: dayMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    popupRoot.selectedYear = modelData.year;
                                                    popupRoot.selectedMonth = modelData.month;
                                                    popupRoot.selectedDay = modelData.day;
                                                    if (!modelData.inMonth) {
                                                        popupRoot.viewYear = modelData.year;
                                                        popupRoot.viewMonth = modelData.month;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // RIGHT GROUPBOX: HORA (Analog Clock + Digital Readout)
                // -------------------------------------------------------------
                Item {
                    Layout.preferredWidth: 182
                    Layout.fillHeight: true

                    // Etched Win98 GroupBox border
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 7
                        color: "transparent"
                        border.width: 1
                        border.color: root.bevelShadow
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 8
                        anchors.leftMargin: 1
                        anchors.rightMargin: -1
                        anchors.bottomMargin: -1
                        color: "transparent"
                        border.width: 1
                        border.color: root.bevelLight
                        z: -1
                    }

                    // GroupBox label
                    Rectangle {
                        x: 8
                        y: 0
                        width: horaLbl.implicitWidth + 8
                        height: 14
                        color: root.bgFace
                        Text {
                            id: horaLbl
                            anchors.centerIn: parent
                            text: "Time"
                            color: root.textMain
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: 11
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: 18
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.bottomMargin: 8
                        spacing: 8

                        // Classic Windows 98 Analog Clock Canvas
                        Canvas {
                            id: analogClock
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 144
                            Layout.preferredHeight: 144

                            property date currentTime: root.now
                            onCurrentTimeChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d");
                                var w = width;
                                var h = height;
                                var cx = w / 2;
                                var cy = h / 2;
                                var r = Math.min(cx, cy) - 6;

                                ctx.clearRect(0, 0, w, h);

                                // 60 minute dots & 12 classic Win98 beveled hour squares
                                for (var i = 0; i < 60; i++) {
                                    var angle = (i * 6 - 90) * Math.PI / 180;
                                    var px = cx + Math.cos(angle) * r;
                                    var py = cy + Math.sin(angle) * r;

                                    if (i % 5 === 0) {
                                        var sz = (i % 15 === 0) ? 5 : 4;
                                        var half = sz / 2;
                                        // Bevel shadow
                                        ctx.fillStyle = root.bevelShadow;
                                        ctx.fillRect(Math.round(px - half) + 1, Math.round(py - half) + 1, sz, sz);
                                        // Classic teal marker
                                        ctx.fillStyle = root.clockTeal;
                                        ctx.fillRect(Math.round(px - half), Math.round(py - half), sz, sz);
                                    } else {
                                        ctx.fillStyle = root.bevelShadow;
                                        ctx.fillRect(Math.round(px), Math.round(py), 1, 1);
                                    }
                                }

                                var sec = currentTime.getSeconds();
                                var min = currentTime.getMinutes() + sec / 60;
                                var hr = (currentTime.getHours() % 12) + min / 60;

                                function drawHand(angleDeg, length, thickness, color) {
                                    var rad = (angleDeg - 90) * Math.PI / 180;
                                    ctx.save();
                                    ctx.strokeStyle = color;
                                    ctx.lineWidth = thickness;
                                    ctx.lineCap = "butt";
                                    ctx.beginPath();
                                    ctx.moveTo(cx, cy);
                                    ctx.lineTo(cx + Math.cos(rad) * length, cy + Math.sin(rad) * length);
                                    ctx.stroke();
                                    ctx.restore();
                                }

                                // Hour hand (with subtle shadow)
                                drawHand(hr * 30, r * 0.52, 3.5, root.bevelShadow);
                                drawHand(hr * 30, r * 0.52, 2.5, root.clockTeal);

                                // Minute hand
                                drawHand(min * 6, r * 0.74, 2.5, root.bevelShadow);
                                drawHand(min * 6, r * 0.74, 1.8, root.clockTeal);

                                // Second hand
                                drawHand(sec * 6, r * 0.80, 1.0, root.textMain);

                                // Center pin
                                ctx.fillStyle = root.clockTeal;
                                ctx.fillRect(cx - 2, cy - 2, 5, 5);
                                ctx.fillStyle = root.bevelLight;
                                ctx.fillRect(cx - 1, cy - 1, 2, 2);
                            }
                        }

                        // Sunken digital HH:MM:SS box
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            color: root.bgField

                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelShadow }
                            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: root.bevelShadow }
                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelLight }
                            Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: root.bevelLight }

                            Text {
                                anchors.centerIn: parent
                                text: root.formatTimeHMS(root.now)
                                color: root.textMain
                                font.family: "DepartureMono Nerd Font"
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }

                        // Timezone caption
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.formatTimezone(root.now)
                            color: root.textMuted
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: 10
                        }
                    }
                }
            }

            // =================================================================
            // Bottom status bar (full localized date)
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 20
                Layout.leftMargin: 4
                Layout.rightMargin: 4
                color: root.bgFace

                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelShadow }
                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: root.bevelShadow }
                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: root.bevelLight }
                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: 1; color: root.bevelLight }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    text: root.formatFullDate(root.now)
                    color: root.textMain
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: 10
                }
            }
        }
    }
}
