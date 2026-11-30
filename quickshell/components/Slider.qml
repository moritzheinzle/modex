import QtQuick
import "../core"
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
    Rectangle { id: track; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Theme.sp(6); radius: height / 2; color: Theme.chipHover
        Rectangle { width: Math.max(parent.height, parent.width * s.frac); height: parent.height; radius: parent.radius; color: Theme.accent } }
    Rectangle { width: Theme.sp(14); height: width; radius: width / 2; anchors.verticalCenter: parent.verticalCenter
        x: (s.width - width) * s.frac; color: Theme.text; border.width: 1; border.color: Theme.rim }
    function setFrom(x) { s.moved(s.from + (s.to - s.from) * Math.max(0, Math.min(1, x / s.width))); }
    DragHandler { target: null; onActiveChanged: { if (active) Ui.dragStart(); else Ui.dragEnd(); } Component.onDestruction: if (active) Ui.dragEnd(); onCentroidChanged: if (active) s.setFrom(centroid.position.x) }
    TapHandler { onTapped: (p) => s.setFrom(p.position.x) }
    WheelHandler { onWheel: e => s.moved(Math.max(s.from, Math.min(s.to, s.value + (e.angleDelta.y > 0 ? 1 : -1) * s.step * (s.to - s.from)))) }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
