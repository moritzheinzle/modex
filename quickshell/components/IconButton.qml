import QtQuick
import "../core"
Chip {
    id: b
    property string icon: ""
    property color iconColor: active ? Theme.accentText : Theme.text
    implicitWidth: Theme.sp(28); implicitHeight: Theme.sp(28)
    Icon { anchors.centerIn: parent; name: b.icon; color: b.iconColor; size: Theme.sp(16); check: "box" }
}
