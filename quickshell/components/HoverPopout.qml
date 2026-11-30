import QtQuick
import "../core"
// Bar-side trigger: hover opens panel `popId` instantly, leaving closes after 250 ms
// (Ui), click pins. Content goes inside.
Item {
    id: h
    property string popId: ""
    property var screenObj: null
    property bool interactive: true
    default property alias content: holder.data
    property bool hot: Ui.isOpen(popId, screenObj ? screenObj.name : "")
    signal wheel(int dy)
    implicitWidth: holder.childrenRect.width
    implicitHeight: parent ? parent.height : Theme.bar
    Item { id: holder; anchors.fill: parent }
    function anchor() { return h.mapToItem(null, h.width / 2, 0).x; }
    HoverHandler {
        enabled: h.interactive
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: if (hovered) Ui.hover(h.popId, h.screenObj.name, h.anchor()); else Ui.leave()
    }
    TapHandler { enabled: h.interactive; onTapped: Ui.toggle(h.popId, h.screenObj.name, h.anchor()) }
    WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => h.wheel(e.angleDelta.y) }
}
