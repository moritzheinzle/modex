import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// One edge strip of an output: draws the continuous frame line and stays 100% click-through at rest.
// Input is accepted only on the inner drag handle while `field.editing` is active.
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
    Region {
        id: editMask
        Region { item: editHandle }
    }
    Region {
        id: dropMask
        Region { item: dropTrack }
    }
    mask: w.field.editing ? editMask : (!w.field.clean ? dropMask : emptyMask)

    LineFx { anchors.fill: parent; field: w.field; origin: w.origin }

    // liquid mode only: slim 10 px track directly on the border so the liquid drop glides with the cursor without touching windows
    Item {
        id: dropTrack
        readonly property real hz: Math.max(10, Cfg.thickness + 2)
        visible: !w.field.editing && !w.field.clean
        x: w.horiz ? 0 : (w.edge === 3 ? 0 : w.width - hz)
        y: !w.horiz ? 0 : (w.edge === 0 ? 0 : w.height - hz)
        width: w.horiz ? Math.max(0, w.width) : hz
        height: w.horiz ? hz : Math.max(0, w.height)
        HoverHandler {
            id: dropHv
            enabled: dropTrack.visible
            onHoveredChanged: {
                if (hovered) {
                    const p = point.position;
                    w.field.moveDrop(w.edge, w.horiz ? p.x : (w.origin.y + p.y));
                } else {
                    w.field.leaveDrop(w.edge);
                }
            }
            onPointChanged: {
                if (!hovered) return;
                const p = point.position;
                w.field.moveDrop(w.edge, w.horiz ? p.x : (w.origin.y + p.y));
            }
        }
    }

    // edit mode only: pull the line inwards or push it out to set its thickness, live
    Item {
        id: editHandle
        readonly property real hz: 28
        visible: w.field.editing
        x: w.horiz ? 0 : (w.edge === 3 ? 0 : w.width - hz)
        y: !w.horiz ? 0 : (w.edge === 0 ? 0 : w.height - hz)
        width: w.horiz ? Math.max(0, w.width) : hz
        height: w.horiz ? hz : Math.max(0, w.height)
        DragHandler {
            id: dh
            target: null
            enabled: w.field.editing
            property real t0: 5
            property bool held: false
            onActiveChanged: {
                if (active && !held) { held = true; w.field.dragging++; Cfg.begin(); t0 = Cfg.thickness; }
                else if (!active && held) { held = false; w.field.dragging = Math.max(0, w.field.dragging - 1); }
            }
            onEnabledChanged: if (!enabled && held) { held = false; w.field.dragging = Math.max(0, w.field.dragging - 1); }
            onTranslationChanged: {
                if (!active) return;
                const inward = w.edge === 0 ? translation.y : w.edge === 2 ? -translation.y : w.edge === 3 ? translation.x : -translation.x;
                Cfg.live("thickness", Math.max(3, Math.min(10, Math.round(t0 + inward / 4))));
            }
        }
    }
}
