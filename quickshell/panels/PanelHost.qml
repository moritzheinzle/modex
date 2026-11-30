import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"

// Hover and pinned panels of the bar modules and the settings panel (namespace modex-panel). The panel
// is the same glass surface as the islands and visibly grows out of the bar: it starts as a small pill
// under the island and springs open.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string pid: Ui.openId
    readonly property var views: ({
        workspaces: "WorkspacesView.qml", title: "TitleView.qml", clock: "CalendarView.qml", media: "MediaView.qml", volume: "AudioView.qml",
        brightness: "BrightnessView.qml", network: "NetworkView.qml", bluetooth: "BluetoothView.qml", battery: "BatteryView.qml",
        cpu: "SystemView.qml", ram: "SystemView.qml", notifications: "NotifView.qml", focus: "FocusView.qml", ai: "AskView.qml", settings: "SettingsView.qml"
    })
    readonly property var widths: ({ workspaces: 320, title: 280, clock: 290, media: 310, volume: 290, brightness: 270, network: 270, bluetooth: 270,
        battery: 270, cpu: 270, ram: 270, notifications: 350, focus: 230, ai: 380, settings: 500 })
    readonly property bool want: pid !== "" && pid !== "hub" && pid !== "tray" && Ui.openScreen === scr.name && views[pid] !== undefined
    property string showPid: ""
    onWantChanged: if (want) showPid = pid
    onPidChanged: if (want) showPid = pid
    property real t: want ? 1 : 0
    Behavior on t { enabled: Theme.motion; SpringAnimation { spring: Theme.springK * 1.1; damping: 0.34; epsilon: 0.002 } }
    readonly property real tt: Math.max(0, Math.min(1.04, t))
    visible: want || t > 0.01

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (want && Ui.kbd) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: frame; radius: frame.blurRadius }
    BackgroundEffect.blurRegion: Theme.blur ? blurShape : null
    Region { id: blurShape; item: frame; radius: frame.blurRadius }

    readonly property int barBottom: (Settings.barStyle === "islands" ? Theme.islandTop + Theme.islandH : Theme.bar) + Theme.sp(6)
    readonly property real fullW: Theme.sp(widths[showPid] || 280)
    readonly property real pad: Theme.sp(14)
    readonly property real fullH: Math.min(win.height - barBottom - 16, ld.height + pad * 2)
    readonly property real centerX: showPid === "settings" ? win.width / 2 : Ui.anchorX

    GlassSurface {
        id: frame
        readonly property real k: Math.min(1, win.tt)
        width: Theme.sp(96) + (win.fullW - Theme.sp(96)) * Math.min(1.03, win.tt)
        height: Math.max(Theme.sp(6), win.fullH * win.tt)
        x: Math.max(8, Math.min(win.width - width - 8, win.centerX - width / 2))
        y: win.barBottom
        radius: Theme.sp(10) + (Math.min(Theme.sp(24), Theme.radius * 1.3) - Theme.sp(10)) * k
        tint: Theme.panel
        Behavior on x { enabled: Theme.motion && win.want && win.t > 0.9; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
        Item {
            anchors.fill: parent; clip: true
            opacity: Math.max(0, Math.min(1, (win.tt - 0.5) / 0.45))
            Loader {
                id: ld
                x: win.pad; y: win.pad
                width: win.fullW - win.pad * 2
                source: win.showPid !== "" && win.views[win.showPid] ? win.views[win.showPid] : ""
                onLoaded: if (item && "screenObj" in item) item.screenObj = win.scr
            }
        }
        HoverHandler { onHoveredChanged: if (hovered) Ui.keep(); else Ui.leave() }
    }
}
