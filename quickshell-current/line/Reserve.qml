import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Keeps free only what the resting content needs at the top: nothing when hidden, the line's thickness, or the height of
// the minimal content. An invisible 1x1 surface anchored to that edge alone (an unambiguous exclusive edge).
PanelWindow {
    id: w
    required property var scr
    screen: scr
    anchors { top: true }
    implicitWidth: 1; implicitHeight: 1
    color: "transparent"
    exclusionMode: Cfg.topZone > 0 ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: Cfg.topZone
    WlrLayershell.namespace: "modex-reserve"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
}
