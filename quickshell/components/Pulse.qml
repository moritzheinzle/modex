import QtQuick
import "../core"
// Small attention dot; animates only while running.
Rectangle {
    id: p
    property bool running: false
    property color tone: Theme.accent
    width: Theme.sp(7); height: width; radius: width / 2; color: tone
    visible: running
    opacity: 1
    SequentialAnimation on opacity {
        running: p.running && p.visible && Theme.motion
        loops: Animation.Infinite
        NumberAnimation { to: 0.3; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
    }
}
