import QtQuick
import "../core"
// Pressable cell built on a MouseArea so it reliably takes the click away from a tap-anywhere background.
Rectangle {
    id: b
    property bool active: false
    property bool danger: false
    property alias hovered: ma.containsMouse
    signal clicked()
    radius: Math.min(Theme.radius, height / 2)
    color: active ? Theme.accent : (ma.containsMouse ? Theme.chipHover : Theme.chip)
    Behavior on color { enabled: Theme.motion; ColorAnimation { duration: 90 } }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton; onClicked: b.clicked() }
}
