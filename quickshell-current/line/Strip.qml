import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"

// One edge strip of an output: draws the line and owns the thin hot zone (input only there). Windows stay clickable.
PanelWindow {
    id: w
    required property var scr
    required property var field
    required property int edge                      // 0 top 1 right 2 bottom 3 left
    screen: scr
    readonly property real tk: field.strip
    readonly property bool horiz: edge === 0 || edge === 2
    anchors {
        top: edge !== 2
        bottom: edge !== 0
        left: edge !== 1
        right: edge !== 3
    }
    margins {
        top: !horiz ? tk : 0
        bottom: !horiz ? tk : 0
    }
    // a strip hugs its own edge: top/bottom span the width, left/right the height between them
    implicitWidth: horiz ? 0 : tk
    implicitHeight: horiz ? tk : 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore            // reserve space is kept by line/Reserve.qml
    WlrLayershell.namespace: "modex-line"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    readonly property point origin: edge === 0 ? Qt.point(0, 0) : edge === 2 ? Qt.point(0, field.oh - tk) : edge === 3 ? Qt.point(0, tk) : Qt.point(field.ow - tk, tk)
    Connections { target: w.contentItem.Window.window; ignoreUnknownSignals: true; function onFrameSwapped() { Cur.tick('strip' + w.edge); } }
    mask: Region { item: hot }
    LineFx { anchors.fill: parent; field: w.field; origin: w.origin }

    Item {
        id: hot
        readonly property real hz: w.field.editing ? 28 : field.hot
        x: w.horiz ? field.corner : (w.edge === 3 ? 0 : w.width - hz)
        y: !w.horiz ? 0 : (w.edge === 0 ? 0 : w.height - hz)
        width: w.horiz ? w.width - 2 * field.corner : hz
        height: w.horiz ? hz : w.height
        HoverHandler {
            id: hh
            onHoveredChanged: if (!hovered) w.field.hotLeave(w.edge)
            onPointChanged: {
                if (!hovered) return;
                const p = point.position;
                if (w.horiz) w.field.hotMove(w.edge, w.origin.x + hot.x + p.x, w.edge === 0 ? p.y : hot.height - p.y);
                else w.field.hotMove(w.edge, w.origin.y + hot.y + p.y, w.edge === 3 ? p.x : hot.width - p.x);
            }
        }
        // edit mode: pull the line inwards or push it out to set its thickness, live
        DragHandler {
            id: dh
            target: null
            enabled: w.field.editing
            property real t0: 5
            onActiveChanged: if (active) { Cfg.begin(); t0 = Cfg.thickness; }
            onTranslationChanged: {
                if (!active) return;
                const inward = w.edge === 0 ? translation.y : w.edge === 2 ? -translation.y : w.edge === 3 ? translation.x : -translation.x;
                Cfg.live("thickness", Math.max(3, Math.min(10, Math.round(t0 + inward / 4))));
            }
        }
        WheelHandler {
            enabled: w.edge === 3 || w.edge === 1
            onWheel: e => { if (w.field.purposeOf(w.edge) === "workspaces") Niri.step(e.angleDelta.y < 0 ? 1 : -1); }
        }
    }
}
