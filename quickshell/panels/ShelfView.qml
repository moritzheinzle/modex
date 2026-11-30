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
    ShelfTiles { width: parent.width }
}
