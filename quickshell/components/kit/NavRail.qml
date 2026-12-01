import QtQuick
import "../../core"
import ".."
// Vertical category list: icon and label, never elided.
Column {
    id: n
    property var items: []                // [{id, icon, label}]
    property string current: ""
    signal picked(string id)
    spacing: Theme.s1
    Repeater { model: n.items
        Rectangle { required property var modelData
            width: n.width; height: Theme.sp(36); radius: Theme.corner(height) * 0.8
            color: n.current === modelData.id ? Theme.accent : (ma.containsMouse ? Theme.chipHover : "transparent")
            Row { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.s3
                Item { width: Theme.sp(24); height: Theme.sp(24); anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; name: modelData.icon; color: n.current === modelData.id ? Theme.accentText : Theme.text; size: Theme.sp(20); check: "box" } }
                Label { anchors.verticalCenter: parent.verticalCenter; text: modelData.label; font.weight: Font.Medium; elide: Text.ElideNone; color: n.current === modelData.id ? Theme.accentText : Theme.text } }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: n.picked(modelData.id) } }
    }
}
