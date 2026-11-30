import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    id: v
    spacing: Theme.sp(6)
    RowLayout { width: parent.width
        Title { text: "Drop shelf"; Layout.fillWidth: true }
        Label { visible: Shelf.items.length > 0; text: "Clear"; color: Theme.muted; font.pixelSize: Theme.fsSmall; MouseArea { anchors.fill: parent; onClicked: Shelf.clear() } } }
    Rectangle { visible: Shelf.items.length === 0; width: parent.width; height: Theme.sp(44); radius: Theme.radius * 0.6; color: "transparent"; border.width: 1; border.color: Theme.rim
        Label { anchors.centerIn: parent; text: "Drop files here"; color: Theme.muted } }
    Flow { width: parent.width; spacing: 6
        Repeater { model: Shelf.items
            Rectangle { id: it; width: Math.min(v.width, fl.implicitWidth + Theme.sp(34)); height: Theme.sp(26); radius: height / 2; color: Theme.chip
                Drag.active: dh.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.proposedAction: Qt.CopyAction
                Drag.mimeData: ({ "text/uri-list": modelData + "\r\n" })
                DragHandler { id: dh; target: null }
                Label { id: fl; x: 10; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, v.width - Theme.sp(34)); text: Shelf.name(modelData); font.pixelSize: Theme.fsSmall }
                Label { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: "×"; color: Theme.muted
                    MouseArea { anchors.fill: parent; anchors.margins: -5; onClicked: Shelf.remove(modelData) } } } } }
}
