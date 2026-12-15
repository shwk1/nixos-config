import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.VirtualKeyboard
import Qt.labs.folderlistmodel

Rectangle {
    id: root
    width: 1920
    height: 1200
    color: "#008080"

    readonly property string uiFont: config.Font || "DepartureMono Nerd Font"
    readonly property int uiFontSize: parseInt(config.FontSize) || 10
    readonly property string fallbackWallpaper: config.Background || "win98-wallpaper.jpg"
    readonly property string wallpaperDir: config.BackgroundDir || ""
    property string selectedWallpaper: ""
    property bool wallpaperPicked: false
    property int sessionIndex: (sessionModel && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0
    property int userIndex: (userModel && userModel.lastIndex >= 0) ? userModel.lastIndex : 0
    property string statusText: ""
    property bool statusIsError: false
    property bool loggingIn: false
    property bool sessionMenuOpen: false
    property bool showHelpTip: false
    property bool virtualKeyboardOpen: false
    property date currentTime: new Date()

    function toggleVirtualKeyboard(targetInput) {
        if (targetInput)
            targetInput.forceActiveFocus();
        virtualKeyboardOpen = !virtualKeyboardOpen;
        if (virtualKeyboardOpen)
            Qt.inputMethod.show();
        else
            Qt.inputMethod.hide();
    }

    function hideVirtualKeyboard() {
        virtualKeyboardOpen = false;
        Qt.inputMethod.hide();
    }

    function currentSessionName() {
        if (!sessionModel || sessionModel.rowCount() === 0)
            return "Plasma";
        var idx = sessionModel.index(sessionIndex, 0);
        return sessionModel.data(idx, Qt.DisplayRole) || "Session";
    }

    function initialUserName() {
        if (userModel && userModel.lastUser && userModel.lastUser.length > 0)
            return userModel.lastUser;
        if (userModel && userModel.rowCount() > 0) {
            var idx = userModel.index(0, 0);
            return userModel.data(idx, Qt.UserRole + 1) || userModel.data(idx, Qt.DisplayRole) || "";
        }
        return "";
    }

    function cycleUser() {
        if (!userModel || userModel.rowCount() <= 1)
            return;
        userIndex = (userIndex + 1) % userModel.rowCount();
        var idx = userModel.index(userIndex, 0);
        var name = userModel.data(idx, Qt.UserRole + 1) || userModel.data(idx, Qt.DisplayRole) || "";
        if (name.length > 0)
            userInput.text = name;
    }

    function submitLogin() {
        if (loggingIn)
            return;
        var u = userInput.text.trim();
        if (u.length === 0) {
            statusText = "Enter a user name.";
            statusIsError = true;
            userInput.forceActiveFocus();
            return;
        }
        loggingIn = true;
        statusIsError = false;
        statusText = "Logging on...";
        sddm.login(u, passwordInput.text, sessionIndex);
    }

    function pickRandomWallpaper() {
        if (wallpaperPicked || wallpaperFolder.status !== FolderListModel.Ready || wallpaperFolder.count <= 0)
            return;
        wallpaperPicked = true;
        var idx = Math.floor(Math.random() * wallpaperFolder.count);
        var picked = String(wallpaperFolder.get(idx, "fileUrl") || "");
        if (picked.length > 0)
            selectedWallpaper = picked;
    }

    Component.onCompleted: {
        pickRandomWallpaper();
        userInput.text = initialUserName();
        if (userInput.text.length > 0)
            passwordInput.forceActiveFocus();
        else
            userInput.forceActiveFocus();
    }

    FolderListModel {
        id: wallpaperFolder
        folder: root.wallpaperDir.length > 0
                ? (root.wallpaperDir.startsWith("file://") ? root.wallpaperDir : "file://" + root.wallpaperDir)
                : ""
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP"]
        showDirs: false
        showDotAndDotDot: false
        showHidden: false
        onStatusChanged: root.pickRandomWallpaper()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.loggingIn = false;
            root.statusIsError = true;
            root.statusText = "Incorrect password. Try again.";
            passwordInput.text = "";
            passwordInput.forceActiveFocus();
        }
        function onLoginSucceeded() {
            root.loggingIn = false;
            root.statusIsError = false;
            root.statusText = "Starting session...";
        }
    }

    // Reusable Win98 3D bevel button
    component Win98Button: Item {
        id: btn
        property string text: ""
        property string iconSource: ""
        property bool isDefault: false
        property bool pressedVisual: mouseArea.pressed && enabled
        signal clicked()

        implicitHeight: 26
        implicitWidth: Math.max(76, contentRow.implicitWidth + 18)
        opacity: enabled ? 1.0 : 0.55

        // Outer default black border when isDefault
        Rectangle {
            anchors.fill: parent
            color: "#c0c0c0"
            border.width: btn.isDefault ? 1 : 0
            border.color: "#000000"

            Item {
                anchors.fill: parent
                anchors.margins: btn.isDefault ? 1 : 0

                // Outer bevel
                Rectangle {
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    height: 1
                    color: btn.pressedVisual ? "#000000" : "#ffffff"
                }
                Rectangle {
                    anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom
                    width: 1
                    color: btn.pressedVisual ? "#000000" : "#ffffff"
                }
                Rectangle {
                    anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                    height: 1
                    color: btn.pressedVisual ? "#ffffff" : "#000000"
                }
                Rectangle {
                    anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom
                    width: 1
                    color: btn.pressedVisual ? "#ffffff" : "#000000"
                }

                // Inner bevel
                Rectangle {
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1
                    height: 1
                    color: btn.pressedVisual ? "#808080" : "#dfdfdf"
                }
                Rectangle {
                    anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom
                    anchors.margins: 1
                    width: 1
                    color: btn.pressedVisual ? "#808080" : "#dfdfdf"
                }
                Rectangle {
                    anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1
                    height: 1
                    color: btn.pressedVisual ? "#dfdfdf" : "#808080"
                }
                Rectangle {
                    anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom
                    anchors.margins: 1
                    width: 1
                    color: btn.pressedVisual ? "#dfdfdf" : "#808080"
                }

                Row {
                    id: contentRow
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: btn.pressedVisual ? 1 : 0
                    anchors.verticalCenterOffset: btn.pressedVisual ? 1 : 0
                    spacing: 5

                    Image {
                        visible: btn.iconSource.length > 0
                        source: btn.iconSource
                        width: 14
                        height: 14
                        sourceSize.width: 14
                        sourceSize.height: 14
                        anchors.verticalCenter: parent.verticalCenter
                        smooth: true
                    }

                    Text {
                        text: btn.text
                        font.family: root.uiFont
                        font.pointSize: root.uiFontSize
                        font.bold: btn.isDefault
                        color: "#000000"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            enabled: btn.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    // Full-screen wallpaper
    Image {
        id: wallpaper
        anchors.fill: parent
        source: root.selectedWallpaper.length > 0 ? root.selectedWallpaper : root.fallbackWallpaper
        fillMode: Image.PreserveAspectCrop
        smooth: true
        onStatusChanged: {
            if (status === Image.Error && root.selectedWallpaper.length > 0)
                root.selectedWallpaper = "";
        }
    }

    // Dismiss session popup on background click
    MouseArea {
        anchors.fill: parent
        enabled: root.sessionMenuOpen
        onClicked: root.sessionMenuOpen = false
    }

    // Floating Win98 Login Window (compact, positioned on the right)
    Item {
        id: loginWindowContainer
        width: 416
        height: windowContent.implicitHeight + 8
        anchors.right: parent.right
        anchors.rightMargin: Math.max(48, Math.round(root.width * 0.055))
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: keyboardDock.visible ? -Math.min(180, Math.round(keyboardDock.height * 0.45)) : -20

        // Subtle crisp retro drop shadow
        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.topMargin: 4
            anchors.rightMargin: -4
            anchors.bottomMargin: -4
            color: "#55000000"
        }

        // Window body with authentic Win98 double outset bevel
        Rectangle {
            id: loginWindow
            anchors.fill: parent
            color: "#c0c0c0"

            // Outer bevel
            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#dfdfdf" }
            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; width: 1; color: "#dfdfdf" }
            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#000000" }
            Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1; color: "#000000" }

            // Inner bevel
            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#ffffff" }
            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#ffffff" }
            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#808080" }
            Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#808080" }

            ColumnLayout {
                id: windowContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 4
                spacing: 0

                // Classic Win98 gradient title bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#000080" }
                        GradientStop { position: 1.0; color: "#1084d0" }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 5
                        anchors.rightMargin: 3
                        spacing: 6

                        Image {
                            source: "nix-snowflake-white.svg"
                            Layout.preferredWidth: 15
                            Layout.preferredHeight: 15
                            sourceSize.width: 15
                            sourceSize.height: 15
                            smooth: true
                        }

                        Text {
                            text: config.WindowTitle || "Log On to NixOS"
                            font.family: root.uiFont
                            font.pointSize: root.uiFontSize
                            font.bold: true
                            color: "#ffffff"
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        // Help '?' titlebar button
                        Win98Button {
                            text: "?"
                            implicitWidth: 18
                            implicitHeight: 16
                            onClicked: root.showHelpTip = !root.showHelpTip
                        }

                        // Close/clear 'x' titlebar button
                        Win98Button {
                            text: "x"
                            implicitWidth: 18
                            implicitHeight: 16
                            onClicked: {
                                passwordInput.text = "";
                                root.statusText = "";
                                passwordInput.forceActiveFocus();
                            }
                        }
                    }
                }

                // Retro Windows 98/2000 style header banner
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    Layout.topMargin: 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#000080" }
                        GradientStop { position: 0.55; color: "#0a4c8a" }
                        GradientStop { position: 1.0; color: "#008080" }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Image {
                            source: "nix-snowflake-white.svg"
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            sourceSize.width: 36
                            sourceSize.height: 36
                            smooth: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: config.BannerTitle || "NixOS"
                                font.family: root.uiFont
                                font.pointSize: root.uiFontSize + 5
                                font.bold: true
                                color: "#ffffff"
                            }

                            Text {
                                text: config.BannerSubtitle || "Neo-Win98 Workstation"
                                font.family: root.uiFont
                                font.pointSize: root.uiFontSize - 1
                                color: "#d8ecf8"
                            }
                        }
                    }

                    // Bottom crisp accent stripe
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 3
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#1084d0" }
                            GradientStop { position: 0.5; color: "#ffffff" }
                            GradientStop { position: 1.0; color: "#00a0a0" }
                        }
                    }
                }

                // Form body
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: 14
                    spacing: 10

                    Text {
                        text: "Type a user name and password to log on."
                        font.family: root.uiFont
                        font.pointSize: root.uiFontSize - 1
                        color: "#000000"
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }

                    // User name row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "User name:"
                            font.family: root.uiFont
                            font.pointSize: root.uiFontSize
                            color: "#000000"
                            Layout.preferredWidth: 96
                        }

                        // Inset 3D TextField wrapper
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            color: "#ffffff"

                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#808080" }
                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; width: 1; color: "#808080" }
                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#ffffff" }
                            Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1; color: "#ffffff" }
                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#000000" }
                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#000000" }
                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#dfdfdf" }
                            Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#dfdfdf" }

                            TextInput {
                                id: userInput
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: root.uiFont
                                font.pointSize: root.uiFontSize
                                color: "#000000"
                                selectionColor: "#000080"
                                selectedTextColor: "#ffffff"
                                clip: true
                                KeyNavigation.tab: passwordInput
                                Keys.onReturnPressed: passwordInput.forceActiveFocus()
                                Keys.onEnterPressed: passwordInput.forceActiveFocus()
                                Keys.onEscapePressed: root.hideVirtualKeyboard()

                                TapHandler {
                                    acceptedButtons: Qt.LeftButton
                                    gesturePolicy: TapHandler.ReleaseWithinBounds
                                    onDoubleTapped: root.toggleVirtualKeyboard(userInput)
                                }
                            }
                        }

                        Win98Button {
                            visible: userModel && userModel.rowCount() > 1
                            text: "v"
                            implicitWidth: 24
                            implicitHeight: 26
                            onClicked: root.cycleUser()
                        }
                    }

                    // Password row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Password:"
                            font.family: root.uiFont
                            font.pointSize: root.uiFontSize
                            color: "#000000"
                            Layout.preferredWidth: 96
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            color: "#ffffff"

                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#808080" }
                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; width: 1; color: "#808080" }
                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#ffffff" }
                            Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1; color: "#ffffff" }
                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#000000" }
                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#000000" }
                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#dfdfdf" }
                            Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#dfdfdf" }

                            TextInput {
                                id: passwordInput
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                passwordCharacter: "*"
                                font.family: root.uiFont
                                font.pointSize: root.uiFontSize
                                color: "#000000"
                                selectionColor: "#000080"
                                selectedTextColor: "#ffffff"
                                clip: true
                                KeyNavigation.tab: userInput
                                Keys.onReturnPressed: root.submitLogin()
                                Keys.onEnterPressed: root.submitLogin()
                                Keys.onEscapePressed: root.hideVirtualKeyboard()

                                TapHandler {
                                    acceptedButtons: Qt.LeftButton
                                    gesturePolicy: TapHandler.ReleaseWithinBounds
                                    onDoubleTapped: root.toggleVirtualKeyboard(passwordInput)
                                }
                            }
                        }
                    }

                    // Status / CapsLock / Help message line
                    Text {
                        visible: root.statusText.length > 0 || (keyboard && keyboard.capsLock) || root.showHelpTip
                        text: {
                            if (root.statusText.length > 0)
                                return root.statusText;
                            if (keyboard && keyboard.capsLock)
                                return "CAPS LOCK is on.";
                            return "Enter: Log on | Double-click input: Virtual keyboard | Bottom-left: Session";
                        }
                        font.family: root.uiFont
                        font.pointSize: root.uiFontSize - 1
                        color: root.statusIsError ? "#800000" : "#000080"
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }

                    // Classic 3D horizontal divider
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 2
                        Layout.topMargin: 2
                        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#808080" }
                        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#ffffff" }
                    }

                    // Dialog buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Item { Layout.fillWidth: true }

                        Win98Button {
                            text: "OK"
                            isDefault: true
                            enabled: !root.loggingIn
                            implicitWidth: 84
                            onClicked: root.submitLogin()
                        }

                        Win98Button {
                            text: "Clear"
                            enabled: !root.loggingIn
                            implicitWidth: 84
                            onClicked: {
                                passwordInput.text = "";
                                root.statusText = "";
                                passwordInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    // Start-Menu style Session Picker popup
    Rectangle {
        id: sessionPopup
        visible: root.sessionMenuOpen
        width: 240
        height: Math.max(48, sessionListCol.implicitHeight + 10)
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.bottom: taskbar.top
        anchors.bottomMargin: 2
        color: "#c0c0c0"
        z: 20

        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#dfdfdf" }
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; width: 1; color: "#dfdfdf" }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#000000" }
        Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1; color: "#000000" }
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#ffffff" }
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#ffffff" }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#808080" }
        Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#808080" }

        // Vertical Win98 Start-Menu side strip
        Rectangle {
            id: sideStrip
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: 3
            width: 22
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#000080" }
                GradientStop { position: 1.0; color: "#1084d0" }
            }

            Text {
                text: "NixOS 98"
                color: "#ffffff"
                font.family: root.uiFont
                font.pointSize: root.uiFontSize - 1
                font.bold: true
                rotation: -90
                anchors.centerIn: parent
            }
        }

        ColumnLayout {
            id: sessionListCol
            anchors.left: sideStrip.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 4
            spacing: 2

            Repeater {
                model: sessionModel
                delegate: Rectangle {
                    id: sessionItem
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    color: (itemMouse.containsMouse || index === root.sessionIndex) ? "#000080" : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        text: (index === root.sessionIndex ? "* " : "  ") + model.name
                        font.family: root.uiFont
                        font.pointSize: root.uiFontSize
                        color: (itemMouse.containsMouse || index === root.sessionIndex) ? "#ffffff" : "#000000"
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.sessionIndex = index;
                            root.sessionMenuOpen = false;
                            passwordInput.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }

    // Embedded on-demand Qt Virtual Keyboard (hidden at startup; double-click an input box to toggle).
    // Instantiating InputPanel directly in the scene prevents qtvirtualkeyboard from spawning a desktop popup.
    Rectangle {
        id: keyboardDock
        visible: root.virtualKeyboardOpen && inputPanel.active
        width: Math.min(root.width - 32, 920)
        height: keyboardDockCol.implicitHeight + 8
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: taskbar.top
        anchors.bottomMargin: 4
        color: "#c0c0c0"
        z: 30

        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#dfdfdf" }
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; width: 1; color: "#dfdfdf" }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#000000" }
        Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1; color: "#000000" }
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#ffffff" }
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#ffffff" }
        Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 1; height: 1; color: "#808080" }
        Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 1; width: 1; color: "#808080" }

        ColumnLayout {
            id: keyboardDockCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 4
            spacing: 2

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#000080" }
                    GradientStop { position: 1.0; color: "#1084d0" }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 3
                    spacing: 6

                    Text {
                        text: "On-Screen Keyboard"
                        font.family: root.uiFont
                        font.pointSize: root.uiFontSize - 1
                        font.bold: true
                        color: "#ffffff"
                        Layout.fillWidth: true
                    }

                    Win98Button {
                        text: "x"
                        implicitWidth: 18
                        implicitHeight: 16
                        onClicked: root.hideVirtualKeyboard()
                    }
                }
            }

            InputPanel {
                id: inputPanel
                Layout.fillWidth: true
                onActiveChanged: {
                    if (!active)
                        root.virtualKeyboardOpen = false;
                }
            }
        }
    }

    // Bottom Classic Win98 Taskbar
    Rectangle {
        id: taskbar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 36
        color: "#c0c0c0"
        z: 10

        // Top 3D border
        Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#dfdfdf" }
        Rectangle { anchors.top: parent.top; anchors.topMargin: 1; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#ffffff" }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 6
            anchors.topMargin: 4
            anchors.bottomMargin: 3
            spacing: 6

            // Start-style Session Selector button
            Win98Button {
                iconSource: "nix-snowflake.svg"
                text: "Session: " + root.currentSessionName()
                isDefault: root.sessionMenuOpen
                implicitHeight: 26
                onClicked: root.sessionMenuOpen = !root.sessionMenuOpen
            }

            // Vertical divider
            Item {
                Layout.preferredWidth: 2
                Layout.fillHeight: true
                Layout.topMargin: 2
                Layout.bottomMargin: 2
                Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: "#808080" }
                Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: "#ffffff" }
            }

            Item { Layout.fillWidth: true }

            // Power action buttons
            Win98Button {
                text: "Suspend"
                enabled: sddm.canSuspend
                implicitHeight: 26
                onClicked: sddm.suspend()
            }

            Win98Button {
                text: "Restart"
                enabled: sddm.canReboot
                implicitHeight: 26
                onClicked: sddm.reboot()
            }

            Win98Button {
                text: "Shut Down"
                enabled: sddm.canPowerOff
                implicitHeight: 26
                onClicked: sddm.powerOff()
            }

            // Sunken System Tray clock & date
            Rectangle {
                Layout.preferredHeight: 26
                Layout.preferredWidth: trayClockText.implicitWidth + 18
                color: "#c0c0c0"

                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#808080" }
                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.bottom: parent.bottom; width: 1; color: "#808080" }
                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#ffffff" }
                Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1; color: "#ffffff" }

                Text {
                    id: trayClockText
                    anchors.centerIn: parent
                    text: Qt.formatDateTime(root.currentTime, "ddd dd MMM  HH:mm")
                    font.family: root.uiFont
                    font.pointSize: root.uiFontSize
                    color: "#000000"
                }
            }
        }
    }
}
