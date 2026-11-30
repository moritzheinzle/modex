import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"
import "../bar"
import "../panels"

// Centre notch: clock pill that grows into the hub on hover. Also hosts toasts, OSD and file drops.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string style: Settings.barStyle
    readonly property bool hub: Ui.isOpen("hub", scr.name)
    readonly property bool hair: style === "hairline"
    readonly property bool islands: style === "islands"
    readonly property int top: islands ? Theme.sp(7) : 0
    readonly property real pillH: hair && !hub ? Theme.sp(20) : Theme.bar
    readonly property real hubW: Theme.sp(440)
    readonly property real collapsedW: Math.max(Theme.sp(hair ? 96 : 104), row.implicitWidth + Theme.sp(28) + (AiService.busy || AiService.attention ? Theme.sp(16) : 0))

    anchors { top: true }
    implicitWidth: Theme.sp(480)
    implicitHeight: Theme.sp(660)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-notch"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (hub && Ui.kbd) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region { Region { item: pill } Region { item: toast } }
    BackgroundEffect.blurRegion: Theme.blur ? blurShape : null
    Region { id: blurShape; Region { item: pill; radius: Theme.radius } Region { item: toast.visible ? toast : null; radius: Theme.radius } }


    // ---- pill / hub
    Item {
        id: pill
        x: (win.width - width) / 2
        y: win.top
        width: win.hub ? win.hubW : win.collapsedW
        height: win.hub ? Math.min(win.height - win.top, Theme.bar + (hubLoader.item ? hubLoader.item.implicitHeight : Theme.sp(120)) + Theme.pad * 2) : win.pillH
        Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }

        TabShape {
            anchors.fill: parent
            fill: win.hub ? Theme.panel : Theme.surface
            stroke: win.islands || win.hub ? Theme.rim : "transparent"
            tl: win.islands ? Theme.radius : 0
            tr: win.islands ? Theme.radius : 0
            bl: win.hub ? Theme.radius * 1.4 : Math.min(Theme.radius, win.pillH / 2 + 2)
            br: bl
        }
        HoverHandler {
            id: hh
            onHoveredChanged: if (hovered) Ui.hover("hub", win.scr.name, win.width / 2); else Ui.leave()
        }
        TapHandler { acceptedButtons: Qt.LeftButton; onTapped: Ui.toggle("hub", win.scr.name, win.width / 2) }
        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onEntered: Ui.hover("hub", win.scr.name, win.width / 2)
            onExited: Ui.leave()
            onDropped: d => { if (d.hasUrls) { Shelf.add(d.urls); d.acceptProposedAction(); } }
        }
        // collapsed row, always at the top
        Item {
            width: parent.width; height: win.hair && !win.hub ? Theme.sp(20) : Theme.bar
            Pulse { id: pulse; running: AiService.busy || AiService.attention; tone: AiService.attention ? Theme.warn : Theme.accent
                anchors.left: parent.left; anchors.leftMargin: Theme.sp(10); anchors.verticalCenter: parent.verticalCenter }
            ModuleRow { id: row; anchors.centerIn: parent; height: parent.height; ids: Settings.center; screenObj: win.scr; compact: true }
        }
        // hub body, built only while open
        Loader {
            id: hubLoader
            active: win.hub
            x: Theme.pad; y: Theme.bar; width: parent.width - Theme.pad * 2
            sourceComponent: Item {
                implicitHeight: hubCol.implicitHeight
                opacity: 1
                NumberAnimation on opacity { from: 0; to: 1; duration: Theme.dur; running: Theme.motion }
                GridLayout {
                    id: hubCol; width: parent.width; columns: 2; columnSpacing: Theme.sp(8); rowSpacing: Theme.sp(8)
                    Repeater {
                        model: Settings.hub
                        Rectangle {
                            id: card
                            readonly property bool wide: modelData === "ask" || modelData === "shelf"
                            Layout.columnSpan: wide ? 2 : 1
                            Layout.fillWidth: true
                            Layout.fillHeight: !wide
                            implicitHeight: ld.implicitHeight + Theme.sp(20)
                            radius: Theme.radius * 0.7; color: Theme.chip
                            Loader { id: ld; x: Theme.sp(10); y: Theme.sp(10); width: parent.width - Theme.sp(20)
                                source: ({ ask: "../panels/AskView.qml", calendar: "../panels/CalendarView.qml", media: "../panels/MediaView.qml",
                                           system: "../panels/SystemView.qml", notifications: "../panels/NotifView.qml", shelf: "../panels/ShelfView.qml" })[modelData] }
                        }
                    }
                }
            }
        }
        // settings gear when the hub is open
        IconButton { visible: win.hub; icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24)
            anchors.right: parent.right; anchors.rightMargin: Theme.sp(8); y: (Theme.bar - height) / 2
            onClicked: Ui.pin("settings", win.scr.name, win.width / 2) }
    }

    // ---- toast: notification popup, else OSD / HUD
    Rectangle {
        id: toast
        readonly property var n: Notifs.toast
        readonly property bool showN: n !== null && !win.hub
        readonly property bool showO: !showN && Ui.toastText !== "" && !win.hub && Ui.toastScreen === win.scr.name
        visible: showN || showO
        x: (win.width - width) / 2
        y: win.top + win.pillH + Theme.sp(8)
        width: showN ? Theme.sp(360) : Theme.sp(200)
        height: showN ? nl.implicitHeight + Theme.sp(20) : Theme.sp(40)
        radius: Theme.radius; color: Theme.panel; border.width: 1; border.color: Theme.rim
        NumberAnimation on opacity { from: 0; to: 1; duration: Theme.dur / 2; running: toast.visible && Theme.motion }
        ColumnLayout { id: nl; visible: toast.showN; x: Theme.sp(12); y: Theme.sp(10); width: parent.width - Theme.sp(24); spacing: 2
            Label { Layout.fillWidth: true; text: toast.n ? toast.n.app : ""; color: Theme.muted; font.pixelSize: Theme.fsSmall }
            Label { Layout.fillWidth: true; text: toast.n ? toast.n.summary : ""; font.weight: Font.DemiBold; wrapMode: Text.Wrap; maximumLineCount: 2 }
            Label { Layout.fillWidth: true; visible: text !== ""; text: toast.n ? toast.n.body : ""; color: Theme.muted; wrapMode: Text.Wrap; maximumLineCount: 4; font.pixelSize: Theme.fsSmall } }
        TapHandler { enabled: toast.showN; onTapped: Notifs.dismissToast() }
        RowLayout { visible: toast.showO; anchors.fill: parent; anchors.leftMargin: Theme.sp(12); anchors.rightMargin: Theme.sp(12); spacing: Theme.sp(8)
            Glyph { text: Ui.toastIcon; Layout.preferredWidth: Theme.sp(18) }
            Rectangle { visible: Ui.toastValue >= 0; Layout.fillWidth: true; height: Theme.sp(5); radius: height / 2; color: Theme.chipHover
                Rectangle { width: parent.width * Math.min(1, Ui.toastValue); height: parent.height; radius: parent.radius; color: Theme.accent } }
            Label { Layout.fillWidth: Ui.toastValue < 0; text: Ui.toastValue >= 0 ? Math.round(Ui.toastValue * 100) : Ui.toastText } }
    }
}
