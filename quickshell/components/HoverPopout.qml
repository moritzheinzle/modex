import QtQuick
import "../core"
// Bar-side trigger for the right island: hovering opens the panel for `popId` (60 ms from rest, at once between icons, 120 ms
// when the pointer is travelling down towards the panel), leaving closes after 250 ms (Ui), a click pins. The highlight that
// marks the open icon is one soft pill that slides under the whole row (IslandWindow), not a rectangle per icon.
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
    Item { id: holder; anchors.fill: parent }
    function anchor() { return h.mapToItem(null, h.width / 2, 0).x; }
    HoverHandler {
        id: hh
        enabled: h.interactive
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: if (hovered) Ui.hoverIntent(h.popId, h.screenObj.name, h.anchor(), h.side); else { Ui.cancelIntent(h.popId); Ui.leave(); }
        onPointChanged: if (hovered) Ui.notePtr(point.scenePosition.y)
    }
    TapHandler { enabled: h.interactive; onTapped: { Ui.toggle(h.popId, h.screenObj.name, h.anchor(), h.side); } }
    WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => h.wheel(e.angleDelta.y) }
}
