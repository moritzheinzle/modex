import QtQuick
import "../../core"
import ".."
// Thick horizontal slider with its icon inside; click, drag and wheel.
Item {
    id: s
    property real value: 0
    property string icon: ""
    property string label: ""
    property bool highlighted: false
    signal moved(real v)
    signal iconClicked()
    implicitHeight: Math.round(Theme.tile * 0.7); implicitWidth: Theme.tile * 4
    Rectangle { id: track; anchors.fill: parent; radius: Theme.corner(height); color: Theme.chip; border.width: s.highlighted ? 2 : 0; border.color: Theme.text; clip: true
        Rectangle { height: parent.height; width: Math.max(height, parent.width * Math.min(1, Math.max(0, s.value))); radius: parent.radius; color: Theme.accent
            Behavior on width { enabled: Theme.motion && !dh.active; NumberAnimation { duration: 90 } } } }
    Icon { x: Theme.s3 + Theme.s1; anchors.verticalCenter: parent.verticalCenter; name: s.icon; size: Theme.sp(20); color: s.value > 0.12 ? Theme.accentText : Theme.text
        MouseArea { anchors.fill: parent; anchors.margins: -Theme.s2; onClicked: s.iconClicked() } }
    Label { anchors.right: parent.right; anchors.rightMargin: Theme.s3 + Theme.s1; anchors.verticalCenter: parent.verticalCenter; text: Math.round(s.value * 100); color: s.value > 0.9 ? Theme.accentText : Theme.text; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
    function setFrom(x) { s.moved(Math.max(0, Math.min(1, x / s.width))); }
    DragHandler { id: dh; target: null; onActiveChanged: { if (active) Ui.dragStart(); else Ui.dragEnd(); } Component.onDestruction: if (active) Ui.dragEnd(); onCentroidChanged: if (active) s.setFrom(centroid.position.x) }
    TapHandler { onTapped: p => s.setFrom(p.position.x) }
    WheelHandler { onWheel: e => s.moved(Math.max(0, Math.min(1, s.value + (e.angleDelta.y > 0 ? 0.04 : -0.04)))) }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
