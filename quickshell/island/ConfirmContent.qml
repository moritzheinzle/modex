import QtQuick
import "../core"
import "../services"
import "../components"
// Assistant asked to run a command and the island is not open on the assistant: show the card as is.
Item {
    id: c
    implicitWidth: Theme.sp(470 * Settings.islandScale)
    implicitHeight: card.implicitHeight + Theme.sp(28)
    ConfirmCard { id: card; x: Theme.sp(14); y: Theme.sp(14); width: parent.width - Theme.sp(28) }
}
