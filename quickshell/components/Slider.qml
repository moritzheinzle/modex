import QtQuick
import "../core"
import "../shared/ui"
// 0..1 slider; drag, click, wheel.
Item {
    id: s
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0.05
    signal moved(real v)
    implicitHeight: Theme.sp(18); implicitWidth: Theme.sp(120)
    readonly property real frac: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
    Bar { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Theme.sp(9); value: s.frac; knob: true
        fill: Theme.accent; ink: Theme.text; animate: Theme.motion && !drag.active }
    function setFrom(x) { s.moved(s.from + (s.to - s.from) * Math.max(0, Math.min(1, x / s.width))); }
    DragHandler { id: drag; target: null; onActiveChanged: { if (active) Ui.dragStart(); else Ui.dragEnd(); } Component.onDestruction: if (active) Ui.dragEnd(); onCentroidChanged: if (active) s.setFrom(centroid.position.x) }
    TapHandler { onTapped: (p) => s.setFrom(p.position.x) }
    WheelHandler { onWheel: e => s.moved(Math.max(s.from, Math.min(s.to, s.value + (e.angleDelta.y > 0 ? 1 : -1) * s.step * (s.to - s.from)))) }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
