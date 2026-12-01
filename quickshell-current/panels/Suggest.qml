import QtQuick
import "../core"
import "../services"
import "../ui"

// One quiet offer on a drop of its own: what happened, and one tap actions.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0
    property var last: ({ kind: "link", title: "", detail: "", actions: [] })
    readonly property var o: Suggest.offer
    onOChanged: if (o) last = o
    Component.onCompleted: if (o) last = o
    HoverHandler { onHoveredChanged: Suggest.hovered = hovered }
    Row {
        id: acts
        anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 6
        Repeater { model: p.last.actions
            Rectangle { required property var modelData; required property int index; width: al.width + 24; height: 28; radius: 14
                color: index === 0 ? Pal.accent : (ma.containsMouse ? Pal.chipHover : Pal.chip)
                CText { id: al; anchors.centerIn: parent; text: parent.modelData.label; px: 12; bold: true; color: parent.index === 0 ? Pal.accentText : Pal.text }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Suggest.run(parent.index) } } }
        Item { width: 24; height: 28
            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Pal.muted }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Suggest.dismiss() } }
    }
    Column {
        x: 8; width: Math.max(0, acts.x - x - 10); anchors.verticalCenter: parent.verticalCenter
        CText { text: p.last.title; bold: true; px: 14; boxH: 20; maxW: parent.width }
        CText { visible: text !== ""; text: p.last.detail; px: 12; color: Pal.muted; boxH: 18; maxW: parent.width; elide: Text.ElideMiddle }
    }
}
