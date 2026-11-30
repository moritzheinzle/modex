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
        AiOrb { visible: AiService.busy; implicitWidth: Theme.sp(22); implicitHeight: Theme.sp(22); amp: 1 }
        Label { Layout.fillWidth: true; text: AiService.busy ? (AiService.prompt) : AiService.prompt; color: Theme.muted; font.pixelSize: Theme.fsSmall }
        Chip { visible: AiService.busy; implicitWidth: Theme.sp(56); implicitHeight: Theme.sp(22); onClicked: AiService.cancel()
            Label { anchors.centerIn: parent; text: "Cancel"; font.pixelSize: Theme.fsSmall } } }
    Flow { width: parent.width; spacing: 6; visible: AiService.tools.length > 0
        Repeater { model: AiService.tools
            Rectangle { height: Theme.sp(20); width: tl.implicitWidth + 14; radius: height / 2; color: Theme.chip
                Label { id: tl; anchors.centerIn: parent; text: modelData.icon + " " + modelData.label; font.pixelSize: Theme.fsSmall } } } }
    Flickable { visible: AiService.response !== ""; width: parent.width; height: Math.min(v.maxResponse, rt.implicitHeight); contentHeight: rt.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Label { id: rt; width: parent.width; text: AiService.response; wrapMode: Text.Wrap; elide: Text.ElideNone } }
    Label { visible: AiService.error !== ""; width: parent.width; text: AiService.error; color: Theme.bad; wrapMode: Text.Wrap; elide: Text.ElideNone }
    ConfirmCard { visible: AiService.attention; width: parent.width }
    Label { visible: AiService.runOutput !== ""; width: parent.width; text: AiService.runOutput; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.fsSmall; maximumLineCount: 8 }
    Label { visible: AiService.minuteLeft >= 0; width: parent.width; color: Theme.muted; font.pixelSize: Theme.fsSmall
        text: AiService.minuteLeft + " left this minute, " + AiService.dayLeft + " today" + (AiService.model !== "" ? "  ·  " + AiService.model : "") }
}
