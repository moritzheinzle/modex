import QtQuick
import "../core"
import "."

// A segmented choice: plain labels, the chosen one in a filled pill. options: [{ id, label }]
Item {
    id: seg
    property var options: []
    property string current: ""
    signal picked(string id)
    implicitWidth: 200; implicitHeight: 34; height: 34
    Row {
        width: parent.width; height: parent.height; spacing: 4
        Repeater {
            model: seg.options
            Item {
                id: opt; required property var modelData
                readonly property bool active: seg.current === opt.modelData.id
                width: (seg.width - Math.max(0, seg.options.length - 1) * 4) / Math.max(1, seg.options.length)
                height: parent.height
                Rectangle { anchors.fill: parent; radius: height / 2; color: opt.active ? Pal.accent : (ma.containsMouse ? Pal.chipHover : Pal.chip)
                    Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 140 } } }
                CText { anchors.centerIn: parent; width: parent.width - 12; maxW: parent.width - 12; hAlign: Text.AlignHCenter; text: opt.modelData.label; px: 12; bold: opt.active
                    color: opt.active ? Pal.accentText : Pal.text }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: seg.picked(opt.modelData.id) }
            }
        }
    }
}
