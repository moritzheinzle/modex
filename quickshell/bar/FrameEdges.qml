import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
// Frame style: 7 px left/right/bottom edges that reserve space (the bar reserves the top).
Scope {
    id: f
    required property var scr
    readonly property bool on: Settings.barStyle === "frame"
    readonly property int w: Theme.sp(7)
    component Edge: PanelWindow {
        screen: f.scr
        visible: f.on
        color: Theme.surface
        exclusiveZone: f.w
        WlrLayershell.namespace: "modex-bar"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    }
    Edge { anchors { left: true; top: true; bottom: true } margins.top: Theme.bar; implicitWidth: f.w }
    Edge { anchors { right: true; top: true; bottom: true } margins.top: Theme.bar; implicitWidth: f.w }
    Edge { anchors { left: true; right: true; bottom: true } implicitHeight: f.w }
}
