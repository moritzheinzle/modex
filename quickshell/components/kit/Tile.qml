import QtQuick
import "../../core"
import ".."
// Control tile: icon, label, optional sub line and chevron. Same unit everywhere.
Rectangle {
    id: t
    property string icon: ""
    property string label: ""
    property string sub: ""
    property bool active: false
    property bool wide: false
    property bool highlighted: false
    property bool chevron: false
    signal clicked()
    signal detail()
    implicitHeight: Theme.tile
    implicitWidth: wide ? Theme.tile * 2.4 : Theme.tile
    radius: Theme.corner(Theme.tile) * 0.7
    color: active ? Theme.accent : (ma.containsMouse ? Theme.chipHover : Theme.chip)
    border.width: highlighted ? 2 : 0; border.color: Theme.text
    Behavior on color { enabled: Theme.motion; ColorAnimation { duration: Theme.dur / 2 } }
    readonly property color fg: active ? Theme.accentText : Theme.text
    Icon { id: g; x: wide ? Theme.s3 : (t.width - width) / 2; y: wide ? (t.height - height) / 2 : Theme.s3; name: t.icon; color: t.fg; size: Theme.sp(20) }
    Column { visible: t.wide; x: g.x + g.width + Theme.s2; width: t.width - x - (t.chevron ? Theme.s5 + Theme.s2 : Theme.s3); anchors.verticalCenter: parent.verticalCenter; spacing: 0
        Label { width: parent.width; text: t.label; color: t.fg; font.weight: Font.DemiBold }
        Label { width: parent.width; text: t.sub; color: t.fg; opacity: 0.8; font.pixelSize: Theme.fsSmall; visible: text !== "" } }
    Label { visible: !t.wide; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.s2; width: parent.width - Theme.s2
        horizontalAlignment: Text.AlignHCenter; text: t.label; color: t.fg; font.pixelSize: Theme.fsSmall; elide: Text.ElideRight }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.clicked() }
    Rectangle { visible: t.chevron; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: Theme.s5 + Theme.s3; radius: t.radius; color: cm.containsMouse ? Qt.rgba(0, 0, 0, 0.12) : "transparent"
        Icon { anchors.centerIn: parent; name: "chevron-right"; color: t.fg; size: Theme.sp(16); check: "box" }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.detail() } }
}
