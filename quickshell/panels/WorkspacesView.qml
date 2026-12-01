import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Flickable {
    id: v
    property var screenObj
    width: parent ? parent.width : 300
    height: Math.min(Theme.sp(380), col.implicitHeight)
    contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
    Column {
        id: col; width: v.width; spacing: Theme.sp(6)
        Repeater {
            model: Niri.wsFor(v.screenObj ? v.screenObj.name : "")
            Column {
                width: col.width; spacing: 3
                readonly property var wins: Niri.winsFor(modelData.id)
                Title { text: "Workspace " + modelData.idx + (modelData.name ? "  " + modelData.name : "") + (modelData.is_active ? "  ·  active" : ""); color: modelData.is_active ? Theme.accent : Theme.muted
                    MouseArea { anchors.fill: parent; onClicked: Niri.focusWorkspace(modelData.idx) } }
                Label { visible: wins.length === 0; text: "Empty"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
                Repeater { model: wins
                    Chip { width: col.width; height: Theme.sp(30); active: false; color: modelData.is_focused ? Theme.chipHover : hovered ? Theme.chipHover : Theme.chip
                        onClicked: Niri.focusWindow(modelData.id); onMiddle: Niri.closeWindow(modelData.id)
                        Row { anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                            Item { width: Theme.sp(18); height: parent.height
                                Image { anchors.centerIn: parent; width: Theme.sp(18); height: width; source: Niri.iconFor(modelData.app_id); sourceSize.width: 36; visible: status === Image.Ready; asynchronous: true }
                                Icon { anchors.centerIn: parent; name: "app"; visible: parent.children[0].status !== Image.Ready; color: Theme.muted; size: Theme.sp(16) } }
                            Label { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.sp(26); text: modelData.title || modelData.app_id || "Window"; font.weight: modelData.is_focused ? Font.DemiBold : Font.Normal } } } }
            }
        }
        Label { text: "Click focuses, middle click closes"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
    }
}
