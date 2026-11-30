import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "widgets"
import "."

// Everything the assistant returned for the current turn: tool pills, widgets, text, errors, the
// confirmation card and command output. All text is plain; nothing is interpreted.
ColumnLayout {
    id: b
    property real widgetsMaxH: Theme.sp(360)
    property real textMaxH: Theme.sp(240)
    spacing: Theme.sp(10)
    Flow { Layout.fillWidth: true; spacing: Theme.sp(6); visible: AiService.tools.length > 0
        Repeater { model: AiService.tools
            Rectangle { required property var modelData; height: Theme.sp(22); width: tl.implicitWidth + 16; radius: height / 2; color: Theme.chip
                Label { id: tl; anchors.centerIn: parent; text: modelData.icon + " " + modelData.label; font.pixelSize: Theme.fsSmall } } } }
    WidgetStack { Layout.fillWidth: true; visible: AiService.widgets.length > 0; maxH: b.widgetsMaxH }
    Flickable { visible: AiService.response !== ""; Layout.fillWidth: true; Layout.preferredHeight: Math.min(b.textMaxH, rt.implicitHeight); contentHeight: rt.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Label { id: rt; width: parent.width; text: AiService.response; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.fs + 2; lineHeight: 1.12 } }
    Label { visible: AiService.error !== ""; Layout.fillWidth: true; text: AiService.error; color: Theme.bad; wrapMode: Text.Wrap; elide: Text.ElideNone }
    ConfirmCard { visible: AiService.attention; Layout.fillWidth: true }
    Label { visible: AiService.runOutput !== ""; Layout.fillWidth: true; text: AiService.runOutput; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.fsSmall; maximumLineCount: 8 }
}
