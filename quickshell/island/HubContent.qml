import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../services"
import "../components"

// The hub, in the left island: opens in place when the pointer is on the island. Workspaces and their windows first (the
// workspace under the pointer on the bar is highlighted here), then the cards in the order of Settings.hub. Scrolls inside.
Item {
    id: c
    property var screenObj
    property real capH: Theme.sp(520)              // set by the panel: most of the output, minus the bar row
    readonly property string scrName: screenObj ? screenObj.name : ""
    readonly property var wsList: Niri.wsFor(scrName)
    implicitWidth: Theme.sp(450 * Settings.islandScale)
    readonly property real headH: Theme.sp(34)
    implicitHeight: Math.max(headH + Theme.sp(40), Math.min(capH, headH + flick.contentHeight + Theme.pad))

    RowLayout { x: Theme.sp(10); width: parent.width - Theme.sp(20); height: c.headH
        Label { text: Clock.dateLong; color: Theme.muted; font.weight: Font.Medium; Layout.fillWidth: true }
        Label { text: Clock.timeFull; font.weight: Font.DemiBold; font.pixelSize: Theme.fs + 1; elide: Text.ElideNone }
        RiseIn { order: 0 } }

    Flickable { id: flick; x: Theme.sp(6); y: c.headH; width: parent.width - Theme.sp(12); height: c.implicitHeight - c.headH - Theme.sp(6); clip: true
        contentWidth: width; contentHeight: body.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        ColumnLayout { id: body; x: Theme.sp(4); width: flick.width - Theme.sp(8); spacing: Theme.sp(8)
            // ---- workspaces and their windows
            Title { text: "Workspaces"; RiseIn { order: 1 } }
            Repeater { model: c.wsList
                Rectangle { id: ws; required property var modelData; required property int index
                    Layout.fillWidth: true; implicitHeight: wcol.implicitHeight + Theme.sp(12); radius: Theme.radius * 0.8
                    readonly property bool lit: Island.hoverWs === modelData.id
                    readonly property var wins: Niri.winsFor(modelData.id)
                    color: lit ? Theme.chipHover : Theme.chip
                    border.width: lit || modelData.is_active ? 1 : 0; border.color: lit ? Theme.accent : Theme.rim
                    Behavior on color { enabled: Theme.motion; ColorAnimation { duration: 140 } }
                    ColumnLayout { id: wcol; x: Theme.sp(8); y: Theme.sp(6); width: parent.width - Theme.sp(16); spacing: Theme.sp(3)
                        RowLayout { Layout.fillWidth: true; spacing: Theme.sp(8)
                            Rectangle { Layout.preferredWidth: modelData.is_active ? Theme.sp(20) : Theme.sp(8); Layout.preferredHeight: Theme.sp(8); radius: height / 2; color: modelData.is_active ? Theme.accent : (ws.lit ? Theme.text : Theme.muted) }
                            Label { Layout.fillWidth: true; text: "Workspace " + modelData.idx + (modelData.name ? "  " + modelData.name : ""); font.weight: modelData.is_active ? Font.DemiBold : Font.Medium; color: modelData.is_active ? Theme.text : Theme.muted }
                            Label { visible: ws.wins.length === 0; text: "Empty"; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
                            TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Niri.focusWorkspace(ws.modelData.idx) } }
                        Repeater { model: ws.wins
                            Chip { required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(28); active: false; color: modelData.is_focused ? Theme.chipHover : (hovered ? Theme.chipHover : "transparent")
                                onClicked: Niri.focusWindow(modelData.id); onMiddle: Niri.closeWindow(modelData.id)
                                Row { anchors.fill: parent; anchors.leftMargin: Theme.sp(6); anchors.rightMargin: Theme.sp(6); spacing: Theme.sp(8)
                                    Item { width: Theme.sp(18); height: parent.height
                                        Image { id: wi; anchors.centerIn: parent; width: Theme.sp(18); height: width; source: Niri.iconFor(modelData.app_id); sourceSize.width: 36; sourceSize.height: 36; visible: status === Image.Ready; asynchronous: true }
                                        Icon { anchors.centerIn: parent; name: "app"; size: Theme.sp(14); visible: wi.status !== Image.Ready; color: Theme.muted } }
                                    Label { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.sp(26); text: modelData.title || modelData.app_id || "Window"; font.weight: modelData.is_focused ? Font.DemiBold : Font.Normal } } } } }
                    RiseIn { order: 2 + ws.index } } }
            Label { visible: c.wsList.length > 0; text: "Click a window to focus it, middle click closes"; color: Theme.muted; font.pixelSize: Theme.fsXs; elide: Text.ElideNone; Layout.fillWidth: true }

            // ---- cards
            GridLayout {
                id: grid; Layout.fillWidth: true; columns: 2; columnSpacing: Theme.sp(8); rowSpacing: Theme.sp(8)
                Repeater {
                    model: Settings.hub.filter(id => id !== "ask")
                    Rectangle {
                        id: card
                        required property string modelData; required property int index
                        readonly property bool wide: modelData === "shelf" || modelData === "widget" || modelData === "notifications" || modelData === "calendar" || modelData === "events" || modelData === "clipboard"
                        Layout.columnSpan: wide ? 2 : 1
                        Layout.fillWidth: true
                        Layout.fillHeight: !wide
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: ld.implicitHeight + (modelData === "widget" ? 0 : Theme.sp(20))
                        radius: Theme.radius * 0.8; color: modelData === "widget" ? "transparent" : Theme.chip
                        Loader { id: ld; x: modelData === "widget" ? 0 : Theme.sp(10); y: modelData === "widget" ? 0 : Theme.sp(10); width: parent.width - (modelData === "widget" ? 0 : Theme.sp(20))
                            source: ({ calendar: "../panels/CalendarView.qml", events: "../panels/EventsView.qml", clipboard: "../panels/ClipboardView.qml",
                                       media: "../panels/MediaView.qml", system: "../panels/SystemView.qml",
                                       notifications: "../panels/NotifView.qml", shelf: "../panels/ShelfView.qml", widget: "../panels/PinnedWidget.qml" })[card.modelData] }
                        RiseIn { order: 4 + card.index }
                    }
                }
            }
        }
    }
}
