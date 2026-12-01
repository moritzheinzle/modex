import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    id: v
    spacing: Theme.sp(8)
    property int maxResponse: Theme.sp(150)
    Component.onCompleted: AiService.refreshQuota()
    Field { id: ask; width: parent.width; placeholder: "Ask, open an app, change a setting"; releaseOnAccept: true
        onAccepted: t => { if (t.trim() === "") return; AiService.ask(t); text = ""; if (Ui.openId !== "") Ui.pinned = true; } }
    RowLayout { width: parent.width; visible: AiService.busy || AiService.prompt !== ""
        AiThread { visible: AiService.busy; maxLen: Theme.sp(28); readyLen: Theme.sp(28); lenMin: Theme.sp(28); lenMax: Theme.sp(28); amp: Theme.sp(5); pluckOn: false; state: AiService.attention ? "confirm" : "thinking" }
        Label { Layout.fillWidth: true; text: AiService.busy ? (AiService.prompt) : AiService.prompt; color: Theme.muted; font.pixelSize: Theme.fsSmall }
        Chip { visible: AiService.busy; implicitWidth: Theme.sp(56); implicitHeight: Theme.sp(22); onClicked: AiService.cancel()
            Label { anchors.centerIn: parent; text: "Cancel"; font.pixelSize: Theme.fsSmall } } }
    AnswerBody { width: parent.width; maxH: Theme.sp(320) }
    Label { visible: AiService.minuteLeft >= 0; width: parent.width; color: Theme.muted; font.pixelSize: Theme.fsSmall
        text: AiService.minuteLeft + " left this minute, " + AiService.dayLeft + " today" + (AiService.model !== "" ? "  ·  " + AiService.model : "") }
}
