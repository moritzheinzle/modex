import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import ".."

// Generic structured card: title, optional rows, footer. Also the fallback for wd without any rows.
WidgetBase {
    id: w
    kind: "card"
    property var wd: ({})
    readonly property var rows: wd.items || []
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    Column { id: col; x: Theme.s4; y: Theme.s3; width: parent.width - Theme.s4 * 2; spacing: Theme.s2
        Row { spacing: Theme.s2; width: parent.width - Theme.sp(28)
            Rectangle { visible: (wd.icon || "") !== ""; width: Theme.sp(34); height: width; radius: Theme.s2; color: Theme.chipHover
                Label { anchors.centerIn: parent; text: wd.icon || ""; font.pixelSize: Theme.fsL; elide: Text.ElideNone } }
            Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width - (Theme.sp(34) + Theme.s2) * ((wd.icon || "") !== "" ? 1 : 0)
                Label { width: parent.width; text: wd.title || "Details"; font.weight: Font.DemiBold; font.pixelSize: Theme.fsBig }
                Label { width: parent.width; visible: (wd.subtitle || "") !== ""; text: wd.subtitle || ""; color: Theme.muted; font.pixelSize: Theme.fsSmall } } }
        Repeater { model: w.rows
            Item { required property var modelData; width: col.width; height: Theme.sp(24)
                Rectangle { anchors.fill: parent; radius: Theme.s2; color: Theme.chipHover; opacity: 0.5 }
                Label { x: Theme.s2; width: parent.width * 0.42; anchors.verticalCenter: parent.verticalCenter; text: modelData.label; color: Theme.muted; font.pixelSize: Theme.fsSmall }
                Label { anchors.right: parent.right; anchors.rightMargin: Theme.s2; width: parent.width * 0.52; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: modelData.value; font.weight: Font.DemiBold } } }
        Label { width: parent.width; visible: w.rows.length === 0 && (wd.title || "") === "" && (wd.subtitle || "") === ""; text: "Nothing to show"; color: Theme.muted }
        Label { width: parent.width; visible: (wd.footer || "") !== ""; text: wd.footer || ""; color: Theme.muted; font.pixelSize: Theme.fsXs }
    }
}
