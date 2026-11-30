import QtQuick
import "../../core"
import ".."
// Segmented control for a few discrete values.
Row {
    id: seg
    property var options: []              // [{id, label}]
    property var current
    signal picked(var id)
    spacing: 0
    Repeater { model: seg.options
        Rectangle { required property var modelData; required property int index
            width: sl.implicitWidth + Theme.s4 * 1.5; height: Theme.sp(30)
            color: seg.current === modelData.id ? Theme.accent : (ma.containsMouse ? Theme.chipHover : Theme.chip)
            topLeftRadius: index === 0 ? Theme.corner(height) : 2; bottomLeftRadius: index === 0 ? Theme.corner(height) : 2
            topRightRadius: index === seg.options.length - 1 ? Theme.corner(height) : 2; bottomRightRadius: index === seg.options.length - 1 ? Theme.corner(height) : 2
            border.width: 0
            Label { id: sl; anchors.centerIn: parent; text: modelData.label; color: seg.current === modelData.id ? Theme.accentText : Theme.text; font.weight: Font.Medium; elide: Text.ElideNone }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: seg.picked(modelData.id) } }
    }
}
