import QtQuick
import "../core"
Rectangle {
    id: t
    property bool checked: false
    signal toggled(bool value)
    implicitWidth: Theme.sp(34); implicitHeight: Theme.sp(18)
    radius: height / 2
    color: checked ? Theme.accent : Theme.chipHover
    Behavior on color { enabled: Theme.motion; ColorAnimation { duration: Theme.dur / 2 } }
    Rectangle {
        width: parent.height - 4; height: width; radius: width / 2; y: 2
        x: t.checked ? parent.width - width - 2 : 2
        color: t.checked ? Theme.accentText : Theme.text
        Behavior on x { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
    }
    TapHandler { onTapped: t.toggled(!t.checked) }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
