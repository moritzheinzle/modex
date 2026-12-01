import QtQuick
import "../core"
// Drop into any item (not into a layout-managed item that animates its own opacity/scale): when that item is created while a
// side panel is opening, it fades and lifts in once, staggered by `index` x 25 ms; a hero can also scale up from `scaleFrom`.
// Property animations only; created later (a view change inside an open panel) it does nothing.
Item {
    id: r
    property int order: 0
    property real lift: Theme.sp(8)
    property real scaleFrom: 1
    visible: false
    width: 0; height: 0
    Translate { id: tr; y: 0 }
    SequentialAnimation {
        id: anim
        PauseAnimation { duration: Math.min(r.order, 10) * 25 }
        ParallelAnimation {
            NumberAnimation { target: r.parent; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
            NumberAnimation { target: tr; property: "y"; to: 0; duration: 260; easing.type: Easing.OutCubic }
            NumberAnimation { target: r.parent; property: "scale"; to: 1; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 0.6 }
        }
    }
    Component.onCompleted: {
        if (!Island.panelFresh || !Theme.motion || !parent) return;
        parent.opacity = 0; parent.scale = r.scaleFrom; tr.y = r.lift; parent.transform = [tr];
        anim.start();
    }
}
