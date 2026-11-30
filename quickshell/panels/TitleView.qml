import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    spacing: Theme.sp(6)
    Label { width: parent.width; text: Niri.windowTitle !== "" ? Niri.windowTitle : "No window"; wrapMode: Text.Wrap; maximumLineCount: 3; font.weight: Font.DemiBold }
    Label { width: parent.width; visible: Niri.focusedWindow !== null; text: Niri.focusedWindow ? Niri.focusedWindow.app_id : ""; color: Theme.muted; font.pixelSize: Theme.fsSmall }
    Chip { visible: Niri.focusedWindow !== null; width: Theme.sp(80); height: Theme.sp(24); onClicked: Niri.closeWindow(Niri.focusedWindow.id)
        Label { anchors.centerIn: parent; text: "Close"; font.pixelSize: Theme.fsSmall } }
}
