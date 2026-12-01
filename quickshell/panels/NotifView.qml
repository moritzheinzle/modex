import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    id: v
    property int maxItems: 20
    property int maxH: Theme.sp(230)
    spacing: Theme.sp(6)
    Component.onCompleted: Notifs.unread = 0
    RowLayout { width: parent.width
        Title { text: "Notifications"; Layout.fillWidth: true; Layout.minimumWidth: implicitWidth }
        Label { text: "Quiet"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
        Toggle { checked: Notifs.dnd; onToggled: c => Notifs.dnd = c }
        IconButton { icon: "trash"; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Notifs.clear() } }
    Label { visible: Notifs.history.length === 0; text: "No notifications"; color: Theme.muted; width: parent.width }
    Flickable { id: fl; width: parent.width; height: Math.min(v.maxH, inner.implicitHeight); contentHeight: inner.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: inner; width: fl.width; spacing: Theme.sp(6)
    Repeater {
        model: Notifs.history.slice(0, v.maxItems)
        Rectangle {
            width: inner.width; height: nc.implicitHeight + Theme.sp(12); radius: Theme.radius * 0.6; color: Theme.chip
            ColumnLayout { id: nc; x: Theme.sp(10); y: Theme.sp(6); width: parent.width - Theme.sp(20); spacing: 2
                RowLayout { Layout.fillWidth: true
                    Label { text: modelData.app; color: Theme.muted; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true }
                    Label { text: modelData.time; color: Theme.muted; font.pixelSize: Theme.fsSmall }
                    Item { Layout.preferredWidth: Theme.sp(16); Layout.preferredHeight: Theme.sp(16); Icon { anchors.centerIn: parent; name: "close"; size: Theme.sp(14); color: Theme.muted; check: "box" }
                        MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: Notifs.remove(modelData.id) } } }
                Label { Layout.fillWidth: true; text: modelData.summary; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                Label { Layout.fillWidth: true; visible: text !== ""; text: modelData.body; color: Theme.muted; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; font.pixelSize: Theme.fsSmall }
                Flow { Layout.fillWidth: true; spacing: 6; visible: modelData.actions.length > 0
                    Repeater { model: modelData.actions
                        Chip { width: al.implicitWidth + 16; height: Theme.sp(22); onClicked: Notifs.invoke(nc.parent.nid, modelData.id)
                            Label { id: al; anchors.centerIn: parent; text: modelData.text; font.pixelSize: Theme.fsSmall } } } }
            }
            property int nid: modelData.id
        }
    }
        }
    }
}
