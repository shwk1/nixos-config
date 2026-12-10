import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker

PlasmoidItem {
    id: root

    switchWidth: Kirigami.Units.gridUnit * 10
    switchHeight: Kirigami.Units.gridUnit * 10

    // Classic NixOS snowflake button in the taskbar
    compactRepresentation: MouseArea {
        id: compactBtn
        implicitWidth: Kirigami.Units.iconSizes.medium + 8
        implicitHeight: Kirigami.Units.iconSizes.medium + 4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expanded = !root.expanded

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.width - 4, Kirigami.Units.iconSizes.medium)
            height: width
            source: Kirigami.Theme.backgroundColor.hslLightness < 0.5
                ? "nix-snowflake-white"
                : "nix-snowflake"
            smooth: true
            active: compactBtn.containsMouse
        }
    }

    fullRepresentation: Item {
        id: menuRoot
        Layout.minimumWidth: 468
        Layout.preferredWidth: 468
        Layout.minimumHeight: 480
        Layout.preferredHeight: 500

        property int activeCategory: 0
        property var activeSubModel: null
        property string searchQuery: ""
        property var searchResults: []
        property int selectedSearchIndex: 0

        Kicker.RootModel {
            id: rootModel
            autoPopulate: true
            appletInterface: root
            showAllApps: false
            showRecentApps: false
            showRecentDocs: false
            showPowerSession: false
            onRefreshed: {
                menuRoot.updateSubModel();
                menuRoot.updateSearchResults();
            }
            onCountChanged: {
                menuRoot.updateSubModel();
                menuRoot.updateSearchResults();
            }
        }

        Kicker.SystemModel {
            id: systemModel
            favoritesModel: null
        }

        function updateSubModel() {
            if (rootModel.count === 0) {
                activeSubModel = null;
                return;
            }
            if (activeCategory < 0 || activeCategory >= rootModel.count)
                activeCategory = 0;
            activeSubModel = rootModel.modelForRow(activeCategory);
        }

        function collectMatches(model, depth, seen, results, query) {
            if (!model || depth > 4)
                return;
            var n = model.count || 0;
            for (var i = 0; i < n; i++) {
                var child = model.modelForRow(i);
                if (child && child.count > 0) {
                    collectMatches(child, depth + 1, seen, results, query);
                } else {
                    var idx = model.index(i, 0);
                    var name = String(model.data(idx, Qt.DisplayRole) || "");
                    if (name.length === 0)
                        continue;
                    var lower = name.toLowerCase();
                    var pos = lower.indexOf(query);
                    if (pos !== -1) {
                        var icon = model.data(idx, Qt.DecorationRole) || "application-x-executable";
                        var key = lower + "|" + String(icon);
                        if (!seen[key]) {
                            seen[key] = true;
                            results.push({
                                display: name,
                                decoration: icon,
                                subModel: model,
                                row: i,
                                startsWith: pos === 0
                            });
                        }
                    }
                }
            }
        }

        function updateSearchResults() {
            var q = searchQuery.trim().toLowerCase();
            if (q.length === 0) {
                searchResults = [];
                selectedSearchIndex = 0;
                return;
            }
            var seen = {};
            var results = [];
            collectMatches(rootModel, 0, seen, results, q);
            results.sort(function(a, b) {
                if (a.startsWith !== b.startsWith)
                    return a.startsWith ? -1 : 1;
                return a.display.localeCompare(b.display);
            });
            searchResults = results;
            selectedSearchIndex = 0;
        }

        function launchSearchResult(idx) {
            if (idx < 0 || idx >= searchResults.length)
                return;
            var item = searchResults[idx];
            if (item && item.subModel) {
                item.subModel.trigger(item.row, "", null);
                root.expanded = false;
            }
        }

        function launchFirstMatch() {
            if (searchResults.length > 0)
                launchSearchResult(selectedSearchIndex);
        }

        Connections {
            target: root
            function onExpandedChanged() {
                if (root.expanded) {
                    searchField.text = "";
                    menuRoot.searchQuery = "";
                    menuRoot.searchResults = [];
                    menuRoot.selectedSearchIndex = 0;
                    menuRoot.updateSubModel();
                    searchField.forceActiveFocus();
                }
            }
        }

        Component.onCompleted: updateSubModel()

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // Classic Windows 98 vertical blue sidebar ("NixOS 98")
            Rectangle {
                id: win98Sidebar
                Layout.fillHeight: true
                Layout.preferredWidth: 32
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#000080" }
                    GradientStop { position: 0.65; color: "#000090" }
                    GradientStop { position: 1.0; color: "#1084d0" }
                }

                // Vertical rotated distro text anchored near the bottom-left like Win98
                Item {
                    anchors.fill: parent
                    clip: true

                    Row {
                        id: brandRow
                        spacing: 0
                        rotation: -90
                        transformOrigin: Item.TopLeft
                        x: Math.round((win98Sidebar.width - height) / 2)
                        y: win98Sidebar.height - 12

                        Text {
                            text: "NixOS"
                            color: "#ffffff"
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: 20
                            font.bold: true
                        }
                        Text {
                            text: "98"
                            color: "#d8e8ff"
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: 20
                            font.weight: Font.Normal
                        }
                    }
                }
            }

            // Right content area (adapts automatically to Light & Dark Neo-Win98)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 6
                spacing: 6

                // Quick search bar
                QQC2.TextField {
                    id: searchField
                    Layout.fillWidth: true
                    placeholderText: "Buscar aplicaciones..."
                    onTextChanged: {
                        menuRoot.searchQuery = text;
                        menuRoot.updateSearchResults();
                    }
                    Keys.onDownPressed: {
                        if (menuRoot.searchResults.length > 0)
                            menuRoot.selectedSearchIndex = Math.min(menuRoot.searchResults.length - 1, menuRoot.selectedSearchIndex + 1);
                    }
                    Keys.onUpPressed: {
                        if (menuRoot.searchResults.length > 0)
                            menuRoot.selectedSearchIndex = Math.max(0, menuRoot.selectedSearchIndex - 1);
                    }
                    Keys.onReturnPressed: menuRoot.launchFirstMatch()
                    Keys.onEnterPressed: menuRoot.launchFirstMatch()
                    Keys.onEscapePressed: root.expanded = false
                }

                // Two-column classic menu (Categories | Applications) when not searching
                RowLayout {
                    visible: menuRoot.searchQuery.trim().length === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    // Categories list
                    ListView {
                        id: categoryList
                        Layout.preferredWidth: 162
                        Layout.fillHeight: true
                        clip: true
                        model: rootModel
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: catDelegate
                            width: categoryList.width
                            height: 30
                            color: (index === menuRoot.activeCategory || catMouse.containsMouse)
                                ? "#000080"
                                : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 6

                                Kirigami.Icon {
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                    source: model.decoration || "folder"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: model.display || ""
                                    color: (index === menuRoot.activeCategory || catMouse.containsMouse)
                                        ? "#ffffff"
                                        : Kirigami.Theme.textColor
                                    font.family: Kirigami.Theme.defaultFont.family
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: "▸"
                                    color: (index === menuRoot.activeCategory || catMouse.containsMouse)
                                        ? "#ffffff"
                                        : Kirigami.Theme.disabledTextColor
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    menuRoot.activeCategory = index;
                                    menuRoot.updateSubModel();
                                }
                                onClicked: {
                                    menuRoot.activeCategory = index;
                                    menuRoot.updateSubModel();
                                }
                            }
                        }
                    }

                    // Classic 3D vertical divider
                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: "#808080"
                    }

                    // Apps in selected category
                    ListView {
                        id: appsList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: menuRoot.activeSubModel
                        boundsBehavior: Flickable.StopAtBounds
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: QQC2.ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            width: appsList.width
                            height: 30
                            color: appMouse.containsMouse ? "#000080" : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8

                                Kirigami.Icon {
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    source: model.decoration || "application-x-executable"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: model.display || ""
                                    color: appMouse.containsMouse ? "#ffffff" : Kirigami.Theme.textColor
                                    font.family: Kirigami.Theme.defaultFont.family
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: appMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (menuRoot.activeSubModel) {
                                        menuRoot.activeSubModel.trigger(index, "", null);
                                        root.expanded = false;
                                    }
                                }
                            }
                        }
                    }
                }

                // Live filtered search results
                Item {
                    visible: menuRoot.searchQuery.trim().length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: searchList
                        anchors.fill: parent
                        clip: true
                        model: menuRoot.searchResults
                        boundsBehavior: Flickable.StopAtBounds
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: QQC2.ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            readonly property bool highlighted: sMouse.containsMouse || index === menuRoot.selectedSearchIndex
                            width: searchList.width
                            height: 32
                            color: highlighted ? "#000080" : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8

                                Kirigami.Icon {
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    source: modelData.decoration || "application-x-executable"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.display || ""
                                    color: highlighted ? "#ffffff" : Kirigami.Theme.textColor
                                    font.family: Kirigami.Theme.defaultFont.family
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: sMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: menuRoot.selectedSearchIndex = index
                                onClicked: menuRoot.launchSearchResult(index)
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: menuRoot.searchResults.length === 0
                        text: "Sin resultados para \"" + menuRoot.searchQuery.trim() + "\""
                        color: Kirigami.Theme.disabledTextColor
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pixelSize: 13
                    }
                }

                // Classic horizontal divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#808080"
                }

                // System / Power actions bar: secondary actions in a popup menu, essentials directly visible
                RowLayout {
                    id: powerBar
                    Layout.fillWidth: true
                    spacing: 6

                    function isPrimaryPowerAction(displayName, iconName) {
                        var d = (displayName || "").replace(/&/g, "").toLowerCase();
                        var ic = (iconName || "").toLowerCase();
                        return d.indexOf("shut down") !== -1 || d.indexOf("shutdown") !== -1 || d.indexOf("apagar") !== -1
                            || d.indexOf("restart") !== -1 || d.indexOf("reboot") !== -1 || d.indexOf("reiniciar") !== -1
                            || d.indexOf("hibernate") !== -1 || d.indexOf("hibernar") !== -1
                            || ic === "system-shutdown" || ic === "system-reboot" || ic === "system-suspend-hibernate";
                    }

                    // Secondary actions popup button (Lock, Log Out, Switch User, Sleep)
                    QQC2.ToolButton {
                        id: morePowerBtn
                        icon.name: "system-log-out"
                        text: "Session ▴"
                        display: QQC2.AbstractButton.TextBesideIcon
                        font.pixelSize: 12
                        onClicked: {
                            if (morePowerMenu.visible)
                                morePowerMenu.close();
                            else
                                morePowerMenu.popup(morePowerBtn, 0, -morePowerMenu.implicitHeight);
                        }

                        QQC2.Menu {
                            id: morePowerMenu
                            Repeater {
                                model: systemModel
                                delegate: QQC2.MenuItem {
                                    readonly property bool isSecondary: !powerBar.isPrimaryPowerAction(model.display, model.decoration)
                                    visible: isSecondary
                                    height: isSecondary ? implicitHeight : 0
                                    icon.name: model.decoration || ""
                                    text: (model.display || "").replace(/&/g, "")
                                    onTriggered: {
                                        systemModel.trigger(index, "", null);
                                        root.expanded = false;
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Essential power buttons directly on the bar (Hibernate, Restart, Shut Down)
                    Repeater {
                        model: systemModel
                        delegate: QQC2.ToolButton {
                            readonly property bool isPrimary: powerBar.isPrimaryPowerAction(model.display, model.decoration)
                            visible: isPrimary
                            icon.name: model.decoration || ""
                            text: (model.display || "").replace(/&/g, "")
                            display: QQC2.AbstractButton.TextBesideIcon
                            font.pixelSize: 12
                            onClicked: {
                                systemModel.trigger(index, "", null);
                                root.expanded = false;
                            }
                        }
                    }
                }
            }
        }
    }
}
