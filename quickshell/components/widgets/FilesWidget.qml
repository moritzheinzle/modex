import QtQuick
import "../../core"
import "../../services"
import ".."

// Files the assistant found. A click opens one with xdg-open, only if AiService accepts the path (inside $HOME, absolute, existing).
WidgetBase {
    id: w
    kind: "files"
    pinnable: false
    property var wd: ({})
    readonly property var rows: wd.items || []
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    Column { id: col; x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s1
        Repeater { model: w.rows
            Rectangle { required property var modelData; width: col.width; height: Theme.sp(40); radius: Theme.corner(height); color: fm.containsMouse ? Theme.chipHover : "transparent"
                Row { anchors.fill: parent; anchors.leftMargin: Theme.s2; spacing: Theme.s2
                    Icon { name: modelData.kind === "dir" || modelData.kind === "folder" ? "folder" : "file"; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter; size: Theme.sp(16) }
                    Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.sp(40)
                        Label { width: parent.width; text: modelData.name; font.weight: Font.Medium }
                        Label { width: parent.width; text: modelData.path; color: Theme.muted; font.pixelSize: Theme.fsXs; elide: Text.ElideMiddle } } }
                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiService.openFile(modelData.path) } } }
        Label { width: parent.width; visible: w.rows.length === 0; text: "No files"; color: Theme.muted }
    }
}
