import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"

// Hover popouts for bar modules and the settings panel (namespace modex-panel).
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string pid: Ui.openId
    readonly property bool shown: pid !== "" && pid !== "hub" && pid !== "tray" && Ui.openScreen === scr.name && views[pid] !== undefined
    visible: shown
    readonly property var views: ({
        workspaces: "WorkspacesView.qml", title: "TitleView.qml", clock: "CalendarView.qml", media: "MediaView.qml", volume: "AudioView.qml",
        brightness: "BrightnessView.qml", network: "NetworkView.qml", bluetooth: "BluetoothView.qml", battery: "BatteryView.qml",
        cpu: "SystemView.qml", ram: "SystemView.qml", notifications: "NotifView.qml", focus: "FocusView.qml", ai: "AskView.qml", settings: "SettingsView.qml"
    })
    readonly property var widths: ({ workspaces: 320, title: 280, clock: 280, media: 300, volume: 280, brightness: 260, network: 260, bluetooth: 260,
        battery: 260, cpu: 260, ram: 260, notifications: 340, focus: 220, ai: 360, settings: 480 })

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (shown && Ui.kbd) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: frame }
    BackgroundEffect.blurRegion: Theme.blur ? blurShape : null
    Region { id: blurShape; item: frame; radius: Theme.radius }


    readonly property int barBottom: Theme.bar + (Settings.barStyle === "islands" ? Theme.sp(7) : 0) + Theme.sp(2)

    PanelFrame {
        id: frame
        width: Theme.sp(win.widths[win.pid] || 280)
        height: Math.min(win.height - win.barBottom - 16, implicitHeight)
        x: Math.max(8, Math.min(win.width - width - 8, (win.pid === "settings" ? win.width / 2 : Ui.anchorX) - width / 2))
        y: win.barBottom
        Behavior on x { enabled: Theme.motion && win.shown; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
        NumberAnimation on opacity { from: 0; to: 1; duration: Theme.dur / 2; running: win.shown && Theme.motion }
        Loader {
            id: ld
            width: parent.width
            source: win.shown ? win.views[win.pid] : ""
            onLoaded: if (item && "screenObj" in item) item.screenObj = win.scr
        }
        Keys.onEscapePressed: Ui.dismiss()
    }
}
