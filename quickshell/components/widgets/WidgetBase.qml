import QtQuick
import "../../core"
import "../../services"
import ".."

// What every assistant widget shares: no card, no frame; it sits directly on the glass, on the grid of the answer
// (type scale hero 40 light, body 15, label 12 muted, micro 11; rows 32 or 40; 24 between blocks). A small pin appears on hover.
Item {
    id: w
    property string kind: ""
    property bool pinnable: true
    readonly property int fsHero: Theme.sp(40)
    readonly property int fsBody: Theme.sp(15)
    readonly property int fsLabel: Theme.sp(12)
    readonly property int fsMicro: Theme.sp(11)
    readonly property color hair: Theme.alpha(Theme.text, 0.14)
    readonly property color quiet: Theme.alpha(Theme.text, 0.06)
    readonly property bool pinned: Settings.hubWidget === kind
    readonly property bool hovered: hh.hovered
    default property alias body: holder.data
    HoverHandler { id: hh }
    Item { id: holder; anchors.fill: parent }
    Item {
        id: pin
        visible: w.pinnable && Settings.widgetKinds.indexOf(w.kind) >= 0
        z: 10; width: Theme.sp(28); height: width
        anchors.right: parent.right; anchors.top: parent.top
        opacity: w.hovered || w.pinned || pm.activeFocus ? (pm.containsMouse || w.pinned ? 1 : 0.6) : 0
        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
        Icon { anchors.centerIn: parent; name: "pin"; size: Theme.sp(14); color: w.pinned ? Theme.accent : Theme.text }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: pin.opacity > 0.3
            onClicked: Settings.pinWidget(w.pinned ? "" : w.kind) }
        Accessible.name: w.pinned ? "Unpin from hub" : "Pin to hub"
    }
}
