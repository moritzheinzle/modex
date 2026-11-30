import QtQuick
import QtQuick.Layouts
import "../../core"
import ".."
// Card with a title, a short description and rows inside.
Rectangle {
    id: s
    property string title: ""
    property string desc: ""
    default property alias rows: body.data
    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + Theme.s4 * 2
    radius: Theme.corner(Theme.tile) * 0.6
    color: Theme.chip
    ColumnLayout { id: col; x: Theme.s4; y: Theme.s4; width: parent.width - Theme.s4 * 2; spacing: Theme.s3
        ColumnLayout { visible: s.title !== ""; spacing: 2; Layout.fillWidth: true
            Label { text: s.title; font.weight: Font.DemiBold; font.pixelSize: Theme.fs + 2; elide: Text.ElideNone }
            Label { visible: s.desc !== ""; Layout.fillWidth: true; text: s.desc; color: Theme.muted; font.pixelSize: Theme.fsSmall; wrapMode: Text.Wrap; elide: Text.ElideNone } }
        ColumnLayout { id: body; Layout.fillWidth: true; spacing: Theme.s3 }
    }
}
