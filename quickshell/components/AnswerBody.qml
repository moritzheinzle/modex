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
    // progress line while the assistant works (before and between streamed text)
    Label { visible: AiService.busy && AiService.status !== ""; Layout.fillWidth: true; text: AiService.status; color: Theme.muted; font.pixelSize: Theme.fsSmall; maximumLineCount: 1 }
    // the answer area grows smoothly while text streams in and follows the end; it never jumps
    Flickable { id: fl; visible: AiService.response !== ""; Layout.fillWidth: true; Layout.preferredHeight: smooth; clip: true; boundsBehavior: Flickable.StopAtBounds
        contentHeight: rt.implicitHeight
        property real smooth: Math.min(b.textMaxH, rt.implicitHeight)
        Behavior on smooth { enabled: Theme.motion && AiService.busy; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        onContentHeightChanged: if (AiService.busy && contentHeight > height) contentY = contentHeight - height
        Label { id: rt; width: parent.width; text: AiService.response; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.fs + 2; lineHeight: 1.12 } }
    RowLayout { visible: AiService.error !== ""; Layout.fillWidth: true; spacing: Theme.sp(8)
        Label { Layout.fillWidth: true; text: AiService.error; color: Theme.bad; wrapMode: Text.Wrap; elide: Text.ElideNone }
        Btn { visible: !AiService.busy && AiService.lastPrompt !== ""; Layout.preferredWidth: rl.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); onClicked: AiService.retry()
            Label { id: rl; anchors.centerIn: parent; text: "Retry"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } } }
    // stop while it works; copy when there is an answer
    RowLayout { visible: AiService.busy || AiService.response !== ""; Layout.fillWidth: true; spacing: Theme.sp(8)
        Item { Layout.fillWidth: true }
        Btn { visible: AiService.busy; Layout.preferredWidth: sl.implicitWidth + Theme.s4 + Theme.sp(16); Layout.preferredHeight: Theme.sp(26); onClicked: AiService.cancel()
            Row { anchors.centerIn: parent; spacing: Theme.s1
                Glyph { text: "\uf04d"; font.pixelSize: Theme.sp(9); color: Theme.bad; anchors.verticalCenter: parent.verticalCenter }
                Label { id: sl; text: "Stop"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter } } }
        Btn { visible: !AiService.busy && AiService.response !== ""; Layout.preferredWidth: cl.implicitWidth + Theme.s4 + Theme.sp(16); Layout.preferredHeight: Theme.sp(26); onClicked: Island.copy(AiService.response)
            Row { anchors.centerIn: parent; spacing: Theme.s1
                Glyph { text: "\uf0c5"; font.pixelSize: Theme.sp(10); color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                Label { id: cl; text: "Copy"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter } } } }
    ConfirmCard { visible: AiService.attention; Layout.fillWidth: true }
    Label { visible: AiService.runOutput !== ""; Layout.fillWidth: true; text: AiService.runOutput; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.fsSmall; maximumLineCount: 8 }
}
