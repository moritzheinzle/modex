import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    spacing: Theme.sp(8)
    Label { anchors.horizontalCenter: parent.horizontalCenter; text: Focus.text; font.pixelSize: Theme.sp(26); font.weight: Font.DemiBold }
    Rectangle { width: parent.width; height: Theme.sp(5); radius: height / 2; color: Theme.chipHover
        Rectangle { width: parent.width * Focus.progress; height: parent.height; radius: parent.radius; color: Theme.accent } }
    Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.sp(8)
        IconButton { icon: Focus.running ? "" : ""; active: true; onClicked: Focus.toggle() }
        IconButton { icon: ""; onClicked: Focus.reset() } }
}
