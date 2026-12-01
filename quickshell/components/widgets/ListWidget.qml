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
    implicitHeight: col.implicitHeight
    Column { id: col; width: parent.width; spacing: Theme.sp(4)
        Label { width: parent.width; visible: (wd.title || "") !== ""; text: wd.title || ""; font.weight: Font.Medium; font.pixelSize: Theme.sp(16); bottomPadding: Theme.sp(8) }
        Repeater { model: w.rows
            Item { required property var modelData; width: col.width; height: Math.max(Theme.sp(32), tx.implicitHeight + Theme.sp(8))
                Item { id: ib; width: Theme.sp(24); height: Theme.sp(32)
                    Icon { anchors.centerIn: parent; name: modelData.done ? "check-circle" : "circle"; size: Theme.sp(16); color: modelData.done ? Theme.good : Theme.muted; check: "box" } }
                Column { id: tx; x: ib.width + Theme.sp(8); width: parent.width - x; anchors.verticalCenter: parent.verticalCenter
                    Label { width: parent.width; text: modelData.text; font.pixelSize: w.fsBody; wrapMode: Text.Wrap; elide: Text.ElideNone; opacity: modelData.done ? 0.55 : 1; font.strikeout: modelData.done }
                    Label { width: parent.width; visible: modelData.sub !== ""; text: modelData.sub; color: Theme.muted; font.pixelSize: w.fsLabel; wrapMode: Text.Wrap; elide: Text.ElideNone } } } }
        Label { width: parent.width; visible: w.rows.length === 0; text: "Nothing to show"; color: Theme.muted }
        Label { width: parent.width; visible: (wd.footer || "") !== ""; topPadding: Theme.sp(8); text: wd.footer || ""; color: Theme.muted; font.pixelSize: w.fsMicro }
    }
}
