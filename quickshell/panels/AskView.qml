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
        Pulse { running: AiService.busy }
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
    // Confirmation: full exact command, explicit click required.
    Rectangle { visible: AiService.attention; width: parent.width; height: cc.implicitHeight + Theme.sp(20); radius: Theme.radius * 0.6
        color: Theme.chip; border.width: 1; border.color: Theme.warn
        ColumnLayout { id: cc; x: Theme.sp(10); y: Theme.sp(10); width: parent.width - Theme.sp(20); spacing: Theme.sp(6)
            Title { text: "Run this command?"; color: Theme.warn }
            Label { Layout.fillWidth: true; visible: AiService.confirmReason !== ""; text: AiService.confirmReason; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone }
            Rectangle { Layout.fillWidth: true; implicitHeight: cmd.implicitHeight + 12; radius: 6; color: Theme.surfaceAlt
                TextEdit { id: cmd; x: 6; y: 6; width: parent.width - 12; readOnly: true; selectByMouse: true; text: AiService.confirmCmd
                    textFormat: TextEdit.PlainText; wrapMode: TextEdit.WrapAnywhere; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Theme.fs } }
            RowLayout { Layout.fillWidth: true; spacing: Theme.sp(8)
                Chip { active: true; implicitWidth: Theme.sp(64); implicitHeight: Theme.sp(26); onClicked: AiService.runConfirmed()
                    Label { anchors.centerIn: parent; text: "Run"; color: Theme.accentText; font.weight: Font.DemiBold } }
                Chip { implicitWidth: Theme.sp(64); implicitHeight: Theme.sp(26); onClicked: AiService.declineConfirm()
                    Label { anchors.centerIn: parent; text: "Cancel" } } }
        } }
    Label { visible: AiService.runOutput !== ""; width: parent.width; text: AiService.runOutput; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.fsSmall; maximumLineCount: 8 }
    Label { visible: AiService.minuteLeft >= 0; width: parent.width; color: Theme.muted; font.pixelSize: Theme.fsSmall
        text: AiService.minuteLeft + " left this minute, " + AiService.dayLeft + " today" + (AiService.model !== "" ? "  ·  " + AiService.model : "") }
}
