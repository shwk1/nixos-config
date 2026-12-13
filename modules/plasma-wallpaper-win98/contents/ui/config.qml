import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: root
    twinFormLayouts: parentLayout

    property alias cfg_FolderPath: folderField.text
    property alias cfg_FallbackImage: fallbackField.text
    property alias cfg_IntervalMinutes: intervalSpin.value
    property alias cfg_RandomOrder: randomCheck.checked
    property alias cfg_PauseOnMaximized: pauseCheck.checked
    property alias cfg_MuteVideo: muteCheck.checked
    property string cfg_TransitionType: "crossfade"
    property int cfg_TransitionDurationMs: 650
    property string cfg_TransitionEasing: "in_out_cubic"
    property string cfg_FillMode: "crop"
    property alias formLayout: root

    QQC2.Label {
        Kirigami.FormData.label: "Shutter:"
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: "Las transiciones, pools, monitores y horarios se gestionan en vivo desde la app Shutter (~/.config/shutter/config.json)."
    }

    QQC2.TextField {
        id: folderField
        Kirigami.FormData.label: "Wallpaper folder:"
        Layout.fillWidth: true
        placeholderText: "/home/user/Pictures/Wallpapers"
    }

    QQC2.TextField {
        id: fallbackField
        Kirigami.FormData.label: "Fallback image:"
        Layout.fillWidth: true
        placeholderText: "Optional fallback image path"
    }

    QQC2.SpinBox {
        id: intervalSpin
        Kirigami.FormData.label: "Change every (minutes):"
        from: 1
        to: 1440
        editable: true
    }

    QQC2.CheckBox {
        id: randomCheck
        Kirigami.FormData.label: "Order:"
        text: "Randomize wallpaper order"
    }

    QQC2.CheckBox {
        id: pauseCheck
        Kirigami.FormData.label: "Performance:"
        text: "Pause video/GIF when a window is maximized or fullscreen"
    }

    QQC2.CheckBox {
        id: muteCheck
        Kirigami.FormData.label: "Audio:"
        text: "Mute video wallpapers"
    }
}
