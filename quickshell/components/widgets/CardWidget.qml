import QtQuick
import "../../core"
import "../../services"
import ".."

// Generic structured card: title, label/value pairs on two columns, footer.
WidgetBase {
    id: w
    kind: "card"
    property var wd: ({})
    readonly property var rows: wd.items || []
    implicitHeight: col.implicitHeight
    Column { id: col; width: parent.width - Theme.sp(28); spacing: Theme.sp(4)
        Label { width: parent.width; text: wd.title || "Details"; font.weight: Font.Medium; font.pixelSize: Theme.sp(16) }
        Label { width: parent.width; visible: (wd.subtitle || "") !== ""; text: wd.subtitle || ""; color: Theme.muted; font.pixelSize: w.fsLabel }
        Item { width: 1; height: Theme.sp(8) }
        Repeater { model: w.rows
            Item { required property var modelData; width: col.width; height: Theme.sp(32)
                Label { width: parent.width * 0.4; anchors.verticalCenter: parent.verticalCenter; text: modelData.label; color: Theme.muted; font.pixelSize: w.fsLabel + 1 }
                Label { x: parent.width * 0.42; width: parent.width * 0.58; anchors.verticalCenter: parent.verticalCenter; text: modelData.value; font.weight: Font.Medium; font.pixelSize: w.fsBody } } }
        Label { width: parent.width; visible: w.rows.length === 0 && (wd.title || "") === "" && (wd.subtitle || "") === ""; text: "Nothing to show"; color: Theme.muted }
        Label { width: parent.width; visible: (wd.footer || "") !== ""; topPadding: Theme.sp(8); text: wd.footer || ""; color: Theme.muted; font.pixelSize: w.fsMicro }
    }
}
