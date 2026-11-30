import QtQuick
import "../core"
import "../services"
import "../components"
// Small line shown instead of a pop-up while the user is typing in the island.
Item {
    id: b
    visible: Notifs.toast !== null
    implicitHeight: visible ? Theme.sp(24) : 0
    Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.chip
        Row { anchors.verticalCenter: parent.verticalCenter; x: Theme.sp(10); spacing: Theme.sp(6); width: parent.width - Theme.sp(20)
            Glyph { text: ""; font.pixelSize: Theme.sp(11); color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
            Label { width: parent.width - Theme.sp(24); anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Theme.fsSmall
                text: Notifs.toast ? (Notifs.toast.app !== "" ? Notifs.toast.app + ": " : "") + Notifs.toast.summary : "" } }
        MouseArea { anchors.fill: parent; onClicked: Notifs.dismissToast() } }
}
