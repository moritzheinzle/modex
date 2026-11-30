import QtQuick
import "../core"
// Pressable rounded cell with hover feedback.
Rectangle {
    id: c
    property bool active: false
    property bool hovered: hh.hovered
    property alias containsMouse: hh.hovered
    signal clicked()
    signal secondary()
    signal middle()
    signal wheel(int dy)
    radius: Math.min(Theme.radius, height / 2)
    color: active ? Theme.accent : (hh.hovered ? Theme.chipHover : Theme.chip)
    Behavior on color { enabled: Theme.motion; ColorAnimation { duration: Theme.dur / 2 } }
    HoverHandler { id: hh; cursorShape: Qt.PointingHandCursor }
    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: c.clicked() }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: c.secondary() }
    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: c.middle() }
    WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => c.wheel(e.angleDelta.y) }
}
