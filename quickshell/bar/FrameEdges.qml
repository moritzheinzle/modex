import QtQuick
import QtQuick.Shapes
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
        color: "transparent"
        mask: Region {}
        exclusiveZone: f.w
        WlrLayershell.namespace: "modex-bar"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    }
    Edge { anchors { left: true; top: true; bottom: true } margins.top: Theme.bar; implicitWidth: f.w }
    Edge { anchors { right: true; top: true; bottom: true } margins.top: Theme.bar; implicitWidth: f.w }
    Edge { anchors { left: true; right: true; bottom: true } implicitHeight: f.w }

    PanelWindow {
        id: ring
        screen: f.scr
        visible: f.on
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "modex-frame"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Theme.surface; strokeWidth: -1; fillRule: ShapePath.OddEvenFill
                PathRectangle { x: 0; y: Theme.bar; width: ring.width; height: ring.height - Theme.bar }
                PathRectangle { x: f.w; y: Theme.bar; width: ring.width - f.w * 2; height: ring.height - Theme.bar - f.w; radius: Theme.radius }
            }
        }
    }
}
