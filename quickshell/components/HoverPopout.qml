import QtQuick
import "../core"
// Bar-side trigger: hover opens panel `popId` instantly, leaving closes after 250 ms
// (Ui), click pins. Content goes inside.
Item {
    id: h
    property string popId: ""
    property var screenObj: null
    property bool interactive: true
    property string side: "left"
    default property alias content: holder.data
    property bool hot: Ui.isOpen(popId, screenObj ? screenObj.name : "") && Ui.openSide === side
    signal wheel(int dy)
    implicitHeight: parent ? parent.height : Theme.bar
    Rectangle { anchors.fill: parent; anchors.topMargin: Theme.sp(3); anchors.bottomMargin: Theme.sp(3); radius: height / 2; color: Theme.chipHover; opacity: h.hot ? 0.9 : 0
        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } } }
    Item { id: holder; anchors.fill: parent }
    function anchor() { return h.mapToItem(null, h.width / 2, 0).x; }
    HoverHandler {
        enabled: h.interactive
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: if (hovered) Ui.hover(h.popId, h.screenObj.name, h.anchor(), h.side); else Ui.leave()
    }
    TapHandler { enabled: h.interactive; onTapped: { Ui.toggle(h.popId, h.screenObj.name, h.anchor(), h.side); if (h.side === "right") Island.ccPage = Island.pageFor(h.popId); } }
    WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => h.wheel(e.angleDelta.y) }
}
