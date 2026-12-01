import QtQuick
import "../../core"
import ".."
// Top of a focused status view: a round icon, a title with a subtitle and one big value.
Item {
    id: h
    property string icon: ""
    property string title: ""
    property string sub: ""
    property string value: ""
    property color tone: Theme.accent
    implicitHeight: Theme.sp(52)
    Rectangle { id: disc; width: Theme.sp(46); height: width; radius: width / 2; color: Qt.rgba(h.tone.r, h.tone.g, h.tone.b, 0.2); anchors.verticalCenter: parent.verticalCenter
        Icon { anchors.centerIn: parent; name: h.icon; size: Theme.sp(28); check: "box"; color: h.tone } }
    Column { x: disc.width + Theme.s3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - valueLabel.implicitWidth - Theme.s3; spacing: 0
        Label { width: parent.width; text: h.title; font.weight: Font.DemiBold; font.pixelSize: Theme.fsBig }
        Label { width: parent.width; text: h.sub; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
    Label { id: valueLabel; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: h.value; font.pixelSize: Theme.fsXl; font.weight: Font.Light; font.features: { "tnum": 1 }; elide: Text.ElideNone }
}
