import QtQuick
import "../../core"
import "../../services"
import ".."

// The web pages an answer rests on. A click opens one in the browser, only if AiService accepts the address (plain https).
WidgetBase {
    id: w
    kind: "sources"
    pinnable: false
    property var wd: ({})
    readonly property var rows: wd.items || []
    implicitHeight: col.implicitHeight
    Column { id: col; width: parent.width
        Label { text: "Sources"; color: Theme.muted; font.pixelSize: w.fsLabel; bottomPadding: Theme.sp(4) }
        Repeater { model: w.rows
            Item { required property var modelData; width: col.width; height: Theme.sp(32)
                Rectangle { anchors.fill: parent; radius: Theme.sp(10); color: w.quiet; opacity: sm.containsMouse ? 1 : 0
                    Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 120 } } }
                Label { x: Theme.sp(8); width: parent.width * 0.6 - x; anchors.verticalCenter: parent.verticalCenter
                    text: modelData.title || modelData.host; font.pixelSize: w.fsBody }
                Label { anchors.right: parent.right; anchors.rightMargin: Theme.sp(8); width: parent.width * 0.36; anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight; text: modelData.host; color: Theme.muted; font.pixelSize: w.fsMicro; elide: Text.ElideMiddle }
                MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: AiService.openUrl(modelData.url) } } }
    }
}
