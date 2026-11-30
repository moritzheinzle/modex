import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"

// Siri-like assistant. `answerOnly` is the short, non-exclusive "answer ready" view.
Item {
    id: c
    property string scrName: ""
    property bool answerOnly: false
    function takePrefill() { if (Island.aiPrefill !== "" && !answerOnly && visible) { field.text = Island.aiPrefill; field.input.cursorPosition = field.text.length; Island.aiPrefill = ""; } }
    Connections { target: Island; function onAiPrefillChanged() { Qt.callLater(c.takePrefill); } }
    implicitWidth: Theme.sp(540 * Settings.islandScale)
    implicitHeight: Math.min(Theme.sp(720), col.implicitHeight + Theme.sp(32))
    onVisibleChanged: if (visible) { AiService.refreshQuota(); if (!answerOnly) field.focusEntry(); takePrefill(); }

    ColumnLayout {
        id: col
        x: Theme.sp(16); y: Theme.sp(16); width: parent.width - Theme.sp(32); spacing: Theme.sp(10)
        RowLayout { Layout.fillWidth: true; spacing: Theme.sp(12)
            AiOrb { Layout.preferredWidth: Theme.sp(50); Layout.preferredHeight: Theme.sp(50); amp: AiService.busy ? 1 : (c.answerOnly ? 0.25 : 0.1) }
            Field { id: field; visible: !c.answerOnly; Layout.fillWidth: true; big: true; placeholder: AiService.busy ? "Thinking" : "Ask, open an app, change a setting"
                onAccepted: t => { if (t.trim() !== "") { AiService.ask(t); text = ""; } } }
            Label { visible: c.answerOnly; Layout.fillWidth: true; text: AiService.prompt; color: Theme.muted; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
        }
        Label { visible: !c.answerOnly && AiService.prompt !== "" && (AiService.busy || AiService.response !== ""); Layout.fillWidth: true; Layout.leftMargin: Theme.sp(4)
            text: AiService.prompt; color: Theme.muted; font.pixelSize: Theme.fsSmall; maximumLineCount: 1; elide: Text.ElideRight }
        AnswerBody { Layout.fillWidth: true }
        RowLayout { Layout.fillWidth: true; visible: !c.answerOnly || AiService.minuteLeft >= 0
            Label { Layout.fillWidth: true; visible: AiService.minuteLeft >= 0; color: Theme.muted; font.pixelSize: Theme.fsSmall
                text: AiService.minuteLeft + " left this minute, " + AiService.dayLeft + " today" + (AiService.model !== "" ? "  ·  " + AiService.model : "") }
            Item { Layout.fillWidth: true; visible: AiService.minuteLeft < 0 }
            Btn { visible: AiService.busy; Layout.preferredWidth: Theme.sp(70); Layout.preferredHeight: Theme.sp(26); onClicked: AiService.cancel()
                Label { anchors.centerIn: parent; text: "Cancel"; font.pixelSize: Theme.fsSmall } } }
        NotifBadge { Layout.fillWidth: true; visible: Notifs.toast !== null && !c.answerOnly }
    }
    MouseArea { visible: c.answerOnly; anchors.fill: parent; z: -1; onClicked: Island.answerShow = false }
}
