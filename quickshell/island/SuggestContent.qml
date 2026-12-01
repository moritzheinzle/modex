import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"

// One quiet offer: what happened, and one tap actions.
Item {
    id: c
    property var last: ({ kind: "link", title: "", detail: "", actions: [] })
    readonly property var o: Suggest.offer
    onOChanged: if (o) last = o
    Component.onCompleted: if (o) last = o
    implicitWidth: Theme.sp(300) + acts.implicitWidth
    implicitHeight: Theme.sp(52)
    HoverHandler { onHoveredChanged: Suggest.hovered = hovered }
    RowLayout {
        anchors.fill: parent; anchors.leftMargin: Theme.sp(14); anchors.rightMargin: Theme.sp(10); spacing: Theme.sp(10)
        Icon { name: ({ link: "link", screenshot: "camera", battery: "battery:0", calendar: "calendar", download: "file" })[c.last.kind] || "info"; size: Theme.sp(18); color: Theme.accent }
        ColumnLayout { Layout.fillWidth: true; spacing: 0
            Label { Layout.fillWidth: true; text: c.last.title; font.weight: Font.DemiBold }
            Label { Layout.fillWidth: true; visible: text !== ""; text: c.last.detail; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideMiddle } }
        Row { id: acts; spacing: Theme.sp(6)
            Repeater { model: c.last.actions
                Btn { required property var modelData; required property int index; width: al.implicitWidth + Theme.sp(22); height: Theme.sp(28); active: index === 0
                    onClicked: Suggest.run(index)
                    Label { id: al; anchors.centerIn: parent; text: parent.modelData.label; color: parent.active ? Theme.accentText : Theme.text; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } } }
            Item { width: Theme.sp(24); height: Theme.sp(28)
                Icon { anchors.centerIn: parent; name: "close"; size: Theme.sp(12); color: Theme.muted; check: "box" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Suggest.dismiss() } } }
    }
}
