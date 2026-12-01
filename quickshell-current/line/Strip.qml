import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// One edge strip of an output: draws what travels along that edge (the top line, gauges) and is click-through.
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
    Connections { target: w.contentItem ? w.contentItem.Window.window : null; ignoreUnknownSignals: true; function onFrameSwapped() { Cur.tick('strip' + w.edge); } }

    Region { id: emptyMask }
    Region { id: dropMask; Region { item: dropTrack } }
    mask: dropTrack.visible ? dropMask : emptyMask

    LineFx { anchors.fill: parent; field: w.field; origin: w.origin }

    // line rest, liquid mode: a slim track on the top line so the droplet glides with the pointer without touching windows
    Item {
        id: dropTrack
        visible: w.edge === 0 && w.field.lineRest && !w.field.clean
        width: parent.width
        height: visible ? Math.max(8, Cfg.thickness + 2) : 0
        HoverHandler {
            enabled: dropTrack.visible
            onHoveredChanged: if (hovered) w.field.moveDrop(0, point.position.x); else w.field.leaveDrop(0)
            onPointChanged: if (hovered) w.field.moveDrop(0, point.position.x)
        }
    }
}
