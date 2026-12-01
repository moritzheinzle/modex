import QtQuick
import "../core"
import "../services"
import "../components"
// Assistant asked to run a command and the island is not open on the assistant: show the confirmation as is, on the surface.
Item {
    id: c
    implicitWidth: Theme.sp(520 * Settings.islandScale)
    implicitHeight: card.implicitHeight + Theme.sp(40)
    readonly property real rimAmtWant: 0.45
    readonly property real rimSpeedWant: 0
    ConfirmCard { id: card; x: Theme.sp(24); y: Theme.sp(20); width: parent.width - Theme.sp(48) }
}
