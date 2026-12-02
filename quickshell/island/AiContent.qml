import QtQuick
import "../core"
import "../services"
import "../components"

// The assistant on its own island (plain launcher mode, or the short "answer ready" view). Same look as the spotlight: the question as large
// plain text, the thread under it, the answer flowing below. `answerOnly` is the short, non-exclusive "answer ready" view.
Item {
    id: c
    property string scrName: ""
    property bool answerOnly: false
    readonly property int padX: Theme.sp(24)
    readonly property int padY: Theme.sp(20)
    function takePrefill() { if (Island.aiPrefill !== "" && !answerOnly && visible) { field.text = Island.aiPrefill; field.input.cursorPosition = field.text.length; Island.aiPrefill = ""; } }
    Connections { target: Island; function onAiPrefillChanged() { Qt.callLater(c.takePrefill); } }
    implicitWidth: Theme.sp((!answerOnly && AiService.agentMode ? 680 : 560) * Settings.islandScale)
    implicitHeight: !answerOnly && AiService.agentMode ? Theme.sp(660) : Math.min(Theme.sp(720), col.implicitHeight + 2 * padY)
    Shortcut { sequences: ["Ctrl+Shift+A"]; enabled: c.visible && !c.answerOnly; onActivated: AiService.toggleAgentMode() }
    readonly property bool typing: field.text !== ""
    readonly property bool asking: !answerOnly && (AiInput.recording || AiInput.attach !== null || AiInput.notice !== "")
    readonly property bool hasPair: !asking && AiService.prompt !== ""
    property bool typingNow: false
    readonly property real rimAmtWant: AiService.busy ? 1 : (AiInput.recording ? 0.5 + 0.5 * AiInput.level : (typingNow ? 0.8 : (hasPair ? 0.42 : 0.55)))
    readonly property real rimSpeedWant: AiService.busy ? 1.6 : (typingNow || AiInput.recording ? 0.5 : 0)
    Timer { id: calm; interval: 1400; onTriggered: c.typingNow = false }
    property real appear: 0
    opacity: appear
    SequentialAnimation { id: appearAnim
        PauseAnimation { duration: Theme.motion ? 80 : 0 }
        NumberAnimation { target: c; property: "appear"; to: 1; duration: Theme.motion ? 180 : 0; easing.type: Easing.OutCubic } }
    onVisibleChanged: if (visible) { appear = 0; appearAnim.restart(); AiService.refreshQuota(); if (!answerOnly) { if (AiService.agentMode) agentView.focusInput(); else field.focusEntry(); } takePrefill(); }
    Component.onCompleted: appearAnim.start()
    property bool showActs: false

    AgentView {
        id: agentView
        anchors.fill: parent
        visible: !c.answerOnly && AiService.agentMode
        onCloseAgent: { AiService.setAgentMode(false); field.focusEntry(); }
    }

    Column {
        id: col
        visible: c.answerOnly || !AiService.agentMode
        x: c.padX; y: c.padY; width: parent.width - 2 * c.padX
        Item { width: parent.width; height: !c.answerOnly && !(c.hasPair && !c.typing) ? Theme.sp(32) : Math.max(Theme.sp(32), qtxt.implicitHeight)
            readonly property real rightBtnsW: (agentBtn.visible ? agentBtn.width + Theme.sp(8) : 0) + (shotBtn.visible ? shotBtn.width + Theme.sp(8) : 0)
            Field { id: field; visible: !c.answerOnly; width: parent.width - parent.rightBtnsW; plain: true; big: true; caretHidden: AiInput.recording || (c.hasPair && !c.typing)
                placeholder: AiInput.recording ? "Listening" : (AiInput.attach !== null ? (AiInput.attach.kind === "image" ? "Ask about the picture" : "Ask about the selection") : (c.hasPair ? "" : "Ask or search"))
                input.readOnly: AiInput.recording
                onTextChanged: if (text !== "") { c.typingNow = true; calm.restart(); th.pluck(field.caretX); }
                onAccepted: t => {
                    if (AiInput.recording) AiInput.stopVoice();
                    else if (AiService.busy) return;
                    else if (AiInput.attach !== null) { const had = AiInput.attach.kind === "image" || t.trim() !== ""; AiInput.ask(t); if (had) text = ""; }
                    else if (t.trim() !== "") { AiInput.notice = ""; AiService.ask(t); text = ""; } }
                onTabbed: c.showActs = !c.showActs
                grabTab: true }
            Btn { id: agentBtn; visible: !c.answerOnly && !c.asking; anchors.right: shotBtn.visible ? shotBtn.left : parent.right; anchors.rightMargin: shotBtn.visible ? Theme.sp(6) : 0; y: Theme.sp(3)
                width: agLbl.implicitWidth + Theme.sp(18); height: Theme.sp(26); radius: height / 2
                onClicked: { AiService.setAgentMode(true); agentView.focusInput(); }
                Text { id: agLbl; anchors.centerIn: parent; text: "Agent"; color: Theme.accent; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.DemiBold; textFormat: Text.PlainText } }
            ScreenButton { id: shotBtn; visible: !c.answerOnly && !c.typing && !c.asking && !AiService.busy; anchors.right: parent.right; y: Theme.sp(2) }
            Text { id: qtxt; visible: c.answerOnly || (c.hasPair && !c.typing); width: parent.width - parent.rightBtnsW; text: AiService.prompt
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(20); font.weight: Font.Medium; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                textFormat: Text.PlainText; renderType: Text.NativeRendering }
        }
        Item { width: parent.width; height: Theme.sp(24); visible: !c.asking && (c.hasPair || c.typing)
            AiThread { id: th; y: (Theme.sp(24) - height) / 2; amp: Theme.sp(8); maxLen: c.answerOnly ? c.width - 2 * c.padX : Theme.sp(180)
                readyLen: c.answerOnly ? c.width - 2 * c.padX : Theme.sp(48)
                state: AiService.attention ? "confirm" : (AiService.busy ? "thinking" : (AiService.error !== "" ? "error" : "ready"))
                stream: Math.min(1, AiService.response.length / 220) }
            Text { x: Theme.sp(192); anchors.verticalCenter: parent.verticalCenter; visible: AiService.busy && AiService.status !== ""; width: parent.width - x - (tierPill.visible ? tierPill.width + Theme.sp(8) : 0)
                text: AiService.status; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11); textFormat: Text.PlainText; elide: Text.ElideRight }
            Rectangle { id: tierPill; visible: AiService.tier !== ""; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: tierTxt.implicitWidth + Theme.sp(14); height: Theme.sp(18); radius: height / 2
                color: Theme.alpha(AiService.tier === "Local" ? Theme.ok : (AiService.tier === "Balanced" ? Theme.accent : Theme.text), 0.14)
                Text { id: tierTxt; anchors.centerIn: parent
                    text: AiService.tier === "Balanced" ? "Deep" : AiService.tier
                    color: AiService.tier === "Local" ? Theme.ok : (AiService.tier === "Balanced" ? Theme.accent : Theme.muted)
                    font.family: Theme.font; font.pixelSize: Theme.sp(10); font.weight: Font.DemiBold; textFormat: Text.PlainText } }
        }
        // Quick-action agent chips & live feed pulse when idle
        Column { width: parent.width; spacing: Theme.sp(8); visible: !c.answerOnly && !c.asking && !c.hasPair && !c.typing
            Item { width: parent.width; height: Theme.sp(6) }
            Flow { width: parent.width; spacing: Theme.sp(6)
                Repeater {
                    model: [
                        { label: "Weather", prompt: "weather" },
                        { label: "Transit", prompt: "check my transit departures feed" },
                        { label: "Spotify", prompt: "spotify status" },
                        { label: "News", prompt: "summarize my news feed" },
                        { label: "Updates", prompt: "check my arch_pulse feed" },
                        { label: "Memory", prompt: "what do you remember about me" }
                    ]
                    Btn { required property var modelData
                        width: qcl.implicitWidth + Theme.sp(20); height: Theme.sp(26); radius: height / 2
                        onClicked: AiService.ask(modelData.prompt)
                        Text { id: qcl; anchors.centerIn: parent; text: parent.modelData.label
                            color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(11); font.weight: Font.Medium; textFormat: Text.PlainText } }
                }
            }
            Text { visible: Feeds.glanceLine !== ""; width: parent.width; text: Feeds.glanceLine; color: Theme.muted
                font.family: Theme.font; font.pixelSize: Theme.sp(11); elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering }
        }
        Item { width: parent.width; height: card.tall + Theme.sp(14); visible: c.asking
            AskCard { id: card; y: Theme.sp(14); width: parent.width } }
        Item { width: parent.width; height: body.implicitHeight + Theme.sp(12); visible: !c.asking
            AnswerBody { id: body; y: Theme.sp(12); width: parent.width; showActs: c.showActs; maxH: Theme.sp(520)
                onNewChat: { AiService.newChat(); field.text = ""; field.focusEntry(); } } }
        NotifBadge { width: parent.width; visible: Notifs.toast !== null && !c.answerOnly }
    }
    MouseArea { visible: c.answerOnly; anchors.fill: parent; z: -1; onClicked: Island.answerShow = false }
}
