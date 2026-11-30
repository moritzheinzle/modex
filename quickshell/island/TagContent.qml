import QtQuick
import "../core"
import "../components"
// Small label shown by the island while a pinned panel (settings) hangs from it.
Item {
    id: c
    property string icon: ""
    property string text: "Settings"
    implicitHeight: Island.restH
    implicitWidth: Math.max(Theme.sp(Settings.islandWidth), row.implicitWidth + Theme.sp(36))
    Row { id: row; anchors.centerIn: parent; spacing: Theme.sp(8)
        Glyph { text: c.icon; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
        Label { text: c.text; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
}
