import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"

// Reserves the top space and draws the frame / strip backgrounds (namespace modex-bar). The islands
// themselves (left, centre, right) live in the island window. This is the only top surface with an
// exclusive zone, so windows start below the islands with `topGap`.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string layout: Settings.layout
    readonly property bool frame: layout === "frame"
    readonly property bool strip: layout === "strip"
    readonly property int reserve: frame ? Theme.bar : Island.topReserve
    anchors { top: true; left: true; right: true }
    implicitHeight: Math.max(1, (frame || strip ? Theme.bar + Theme.sp(6) : 1))
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: reserve
    WlrLayershell.namespace: "modex-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: bg }
    BackgroundEffect.blurRegion: Theme.blur && frame ? blurShape : null
    Region { id: blurShape; item: bg }
    Item { id: bg; width: win.frame ? win.width : 0; height: win.frame ? Theme.bar : 0
        Rectangle { visible: win.frame; anchors.fill: parent; color: Theme.surface } }
    Rectangle { visible: win.strip; width: win.width; height: Theme.bar + Theme.sp(6)
        gradient: Gradient { GradientStop { position: 0; color: Theme.surface } GradientStop { position: 1; color: "transparent" } } }
    Rectangle { visible: win.frame && Theme.rim.a > 0; y: Theme.bar - 1; width: win.width; height: 1; color: Theme.rim }
}
