import QtQuick
import "../../core"
import "../../services"
import ".."

// A checklist or plain list: title and rows with a done mark. Plain text only.
WidgetBase {
    id: w
    kind: "list"
    pinnable: false
    property var wd: ({})
    readonly property var rows: wd.items || []
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    Column { id: col; x: Theme.s4; y: Theme.s3; width: parent.width - Theme.s4 * 2; spacing: Theme.s1
        Label { width: parent.width; visible: (wd.title || "") !== ""; text: wd.title || ""; font.weight: Font.DemiBold; font.pixelSize: Theme.fsBig }
        Repeater { model: w.rows
            Row { required property var modelData; width: col.width; spacing: Theme.s2
                Glyph { text: modelData.done ? "\uf058" : "\uf111"; font.pixelSize: Theme.sp(modelData.done ? 14 : 8); color: modelData.done ? Theme.good : Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                Column { width: parent.width - Theme.sp(28); anchors.verticalCenter: parent.verticalCenter
                    Label { width: parent.width; text: modelData.text; wrapMode: Text.Wrap; elide: Text.ElideNone; opacity: modelData.done ? 0.6 : 1; font.strikeout: modelData.done }
                    Label { width: parent.width; visible: modelData.sub !== ""; text: modelData.sub; color: Theme.muted; font.pixelSize: Theme.fsSmall; wrapMode: Text.Wrap; elide: Text.ElideNone } } } }
        Label { width: parent.width; visible: w.rows.length === 0; text: "Nothing to show"; color: Theme.muted }
    }
}
