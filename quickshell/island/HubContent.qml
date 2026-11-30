import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../services"
import "../components"

// Hub: cards that open when hovering the resting island.
Item {
    id: c
    property string scrName: ""
    implicitWidth: Theme.sp(450 * Settings.islandScale)
    readonly property real outH: { for (const s of Quickshell.screens) if (s.name === scrName) return s.height; return 900; }
    readonly property real capH: outH * 0.7
    implicitHeight: Math.min(capH, Island.restH + grid.implicitHeight + Theme.pad * 2)
    RowLayout { x: Theme.sp(18); width: parent.width - Theme.sp(36); height: Island.restH
        Label { text: Clock.dateShort; color: Theme.muted; font.weight: Font.Medium }
        Item { Layout.fillWidth: true }
        Label { text: Clock.timeFull; font.weight: Font.DemiBold; font.pixelSize: Theme.fs + 1 }
        Item { Layout.fillWidth: true }
        IconButton { icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Ui.pin("settings", c.scrName, 0) } }
    Flickable { id: hf; x: Theme.pad; y: Island.restH; width: parent.width - Theme.pad * 2; height: c.implicitHeight - Island.restH - Theme.pad; clip: true
        contentHeight: grid.implicitHeight; boundsBehavior: Flickable.StopAtBounds
    GridLayout {
        id: grid; x: 0; y: 0; width: hf.width; columns: 2; columnSpacing: Theme.sp(8); rowSpacing: Theme.sp(8)
        Repeater {
            model: Settings.hub
            Rectangle {
                id: card
                required property string modelData
                readonly property bool wide: modelData === "ask" || modelData === "shelf" || modelData === "widget"
                Layout.columnSpan: wide ? 2 : 1
                Layout.fillWidth: true
                Layout.fillHeight: !wide
                implicitHeight: ld.implicitHeight + (modelData === "widget" ? 0 : Theme.sp(20))
                radius: Theme.radius * 0.8; color: modelData === "widget" ? "transparent" : Theme.chip
                Loader { id: ld; x: modelData === "widget" ? 0 : Theme.sp(10); y: modelData === "widget" ? 0 : Theme.sp(10); width: parent.width - (modelData === "widget" ? 0 : Theme.sp(20))
                    source: ({ ask: "../panels/AskView.qml", calendar: "../panels/CalendarView.qml", media: "../panels/MediaView.qml",
                               system: "../panels/SystemView.qml", notifications: "../panels/NotifView.qml", shelf: "../panels/ShelfView.qml", widget: "../panels/PinnedWidget.qml" })[card.modelData] }
            }
        }
    }
    }
}
