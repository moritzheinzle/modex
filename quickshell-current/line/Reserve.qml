import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Keeps `reserve` px free on one edge so windows never sit under the line. One invisible 1x1 surface per edge, anchored to
// that edge alone (an unambiguous exclusive edge); the strips themselves ignore exclusive zones, so they stay at the screen
// edges and meet exactly in the corners.
PanelWindow {
    id: w
    required property var scr
    required property int edge                      // 0 top 1 right 2 bottom 3 left
    screen: scr
    anchors { top: edge === 0; right: edge === 1; bottom: edge === 2; left: edge === 3 }
    implicitWidth: 1; implicitHeight: 1
    color: "transparent"
    exclusionMode: Cfg.reserve > 0 ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: Cfg.reserve
    WlrLayershell.namespace: "modex-reserve"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
}
