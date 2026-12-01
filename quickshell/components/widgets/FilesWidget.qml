import QtQuick
import "../../core"
import "../../services"
import ".."

// Files the assistant found, as rows like results. A click opens one with xdg-open, only if AiService accepts the path (inside $HOME, absolute, existing).
WidgetBase {
    id: w
    kind: "files"
    pinnable: false
    property var wd: ({})
    readonly property var rows: wd.items || []
    implicitHeight: Math.max(col.implicitHeight, Theme.sp(40))
    Column { id: col; width: parent.width
        Repeater { model: w.rows
            Item { required property var modelData; width: col.width; height: Theme.sp(40)
                Rectangle { anchors.fill: parent; radius: Theme.sp(10); color: w.quiet; opacity: fm.containsMouse ? 1 : 0
                    Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 120 } } }
                Item { id: ib; x: Theme.sp(8); width: Theme.sp(24); height: parent.height
                    Icon { anchors.centerIn: parent; name: modelData.kind === "dir" || modelData.kind === "folder" ? "folder" : "file"; color: Theme.muted; size: Theme.sp(20); check: "box" } }
                Label { x: ib.x + ib.width + Theme.sp(8); width: parent.width - x - Theme.sp(8) - (fm.containsMouse ? Math.min(Theme.sp(220), parent.width * 0.45) : 0); anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name; font.pixelSize: w.fsBody }
                Label { anchors.right: parent.right; anchors.rightMargin: Theme.sp(8); width: Math.min(Theme.sp(210), parent.width * 0.42); anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight; text: modelData.path; color: Theme.muted; font.pixelSize: w.fsMicro; elide: Text.ElideMiddle; opacity: fm.containsMouse ? 1 : 0 }
                MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiService.openFile(modelData.path) } } }
        Label { width: parent.width; visible: w.rows.length === 0; text: "No files"; color: Theme.muted }
    }
}
