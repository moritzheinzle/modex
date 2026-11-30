import QtQuick
import "../core"
Chip {
    id: b
    property string icon: ""
    property color iconColor: active ? Theme.accentText : Theme.text
    implicitWidth: Theme.sp(28); implicitHeight: Theme.sp(28)
    Glyph { anchors.centerIn: parent; text: b.icon; color: b.iconColor; font.pixelSize: Theme.sp(13) }
}
