import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Keeps the frame thickness free on one edge (topReserve on top, thickness on other sides) so windows sit flush
// against the frame borders without sliding under the line. One invisible 1x1 surface per edge, anchored to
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
    // Niri's `gaps` already equals `Cfg.thickness` on all 4 edges; only reserve the extra top bezel height above `thickness`.
    readonly property int zone: (edge === 0 && Cfg.statusStyle === "bezel") ? Math.max(0, Cfg.topReserve - Cfg.thickness) : 0
    exclusionMode: zone > 0 ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: zone
    WlrLayershell.namespace: "modex-reserve"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
}
