import QtQuick
import "../../core"
import "../../services"
import ".."

// Frame every AI widget shares: rounded card, pin to the hub, plain-text only content.
Rectangle {
    id: w
    property string kind: ""
    property bool pinnable: true
    property bool light: false             // content sits on a dark photo-like backdrop (weather)
    default property alias body: holder.data
    readonly property bool pinned: Settings.hubWidget === kind
    radius: Theme.corner(Theme.tile) * 0.7
    color: Theme.chip
    clip: true
    Item { id: holder; anchors.fill: parent }
    Rectangle {
        id: pin
        visible: w.pinnable && Settings.widgetKinds.indexOf(w.kind) >= 0
        z: 10; width: Theme.sp(24); height: width; radius: width / 2
        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: Theme.s2
        color: w.pinned ? Theme.accent : (pm.containsMouse ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(0, 0, 0, w.light ? 0.22 : 0.0))
        border.width: pm.activeFocus ? 2 : 0; border.color: Theme.text
        opacity: pm.containsMouse || w.pinned || w.hoverShow ? 1 : 0.55
        Glyph { anchors.centerIn: parent; text: ""; font.pixelSize: Theme.sp(11); color: w.pinned ? Theme.accentText : (w.light ? "#FFFFFF" : Theme.text) }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: Settings.pinWidget(w.pinned ? "" : w.kind) }
        Accessible.name: w.pinned ? "Unpin from hub" : "Pin to hub"
    }
    property bool hoverShow: false
}
