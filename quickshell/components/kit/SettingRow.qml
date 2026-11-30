import QtQuick
import QtQuick.Layouts
import "../../core"
import ".."
// One setting: label, plain description, the control on the right (below on narrow widths) and a reset button.
Item {
    id: r
    property string label: ""
    property string desc: ""
    property bool resettable: false
    property bool stacked: false           // control under the text (sliders, long segmented controls)
    default property alias control: slot.data
    signal reset()
    Layout.fillWidth: true
    implicitHeight: Math.max(txt.implicitHeight, stacked ? 0 : slot.childrenRect.height) + (stacked ? slot.childrenRect.height + Theme.s2 : 0)
    ColumnLayout { id: txt; width: r.stacked ? r.width : r.width - slot.childrenRect.width - Theme.s3; spacing: 1
        RowLayout { Layout.fillWidth: true; spacing: Theme.s2
            Label { text: r.label; font.weight: Font.Medium; elide: Text.ElideNone; Layout.fillWidth: true; wrapMode: Text.Wrap }
            Label { visible: r.resettable; text: "Reset"; color: Theme.accent; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone
                MouseArea { anchors.fill: parent; anchors.margins: -Theme.s1; cursorShape: Qt.PointingHandCursor; onClicked: r.reset() } } }
        Label { visible: r.desc !== ""; Layout.fillWidth: true; text: r.desc; color: Theme.muted; font.pixelSize: Theme.fsSmall; wrapMode: Text.Wrap; elide: Text.ElideNone } }
    Item { id: slot; x: r.stacked ? 0 : r.width - childrenRect.width; y: r.stacked ? txt.implicitHeight + Theme.s2 : (r.implicitHeight - childrenRect.height) / 2; width: childrenRect.width; height: childrenRect.height }
}
