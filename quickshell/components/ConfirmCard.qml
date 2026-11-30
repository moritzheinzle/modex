import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "."

// Confirmation for an assistant command. The exact command is shown in full as plain text and only
// runs on an explicit click.
Rectangle {
    id: c
    // Run arms 700 ms after the command appears, so a click meant for something else can never run it
    property bool armed: false
    property string cmd: AiService.confirmCmd
    onCmdChanged: { armed = false; if (cmd !== "") arm.restart(); }
    Component.onCompleted: if (cmd !== "") arm.restart()
    Timer { id: arm; interval: 700; onTriggered: c.armed = true }
    implicitHeight: cc.implicitHeight + Theme.sp(20)
    radius: Theme.radius * 0.7
    color: Theme.chip; border.width: 1; border.color: Theme.warn
    ColumnLayout { id: cc; x: Theme.sp(12); y: Theme.sp(10); width: parent.width - Theme.sp(24); spacing: Theme.sp(6)
        Title { text: "Run this command?"; color: Theme.warn }
        Label { Layout.fillWidth: true; visible: AiService.confirmReason !== ""; text: AiService.confirmReason; color: Theme.muted; wrapMode: Text.Wrap; elide: Text.ElideNone }
        Rectangle { Layout.fillWidth: true; implicitHeight: cmd.implicitHeight + 12; radius: 6; color: Theme.surfaceAlt
            TextEdit { id: cmd; x: 6; y: 6; width: parent.width - 12; readOnly: true; selectByMouse: true; text: AiService.confirmCmd
                textFormat: TextEdit.PlainText; wrapMode: TextEdit.WrapAnywhere; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Theme.fs } }
        RowLayout { Layout.fillWidth: true; spacing: Theme.sp(8)
            Btn { active: c.armed; opacity: c.armed ? 1 : 0.4; implicitWidth: Theme.sp(70); implicitHeight: Theme.sp(28); onClicked: if (c.armed) AiService.runConfirmed()
                Label { anchors.centerIn: parent; text: c.armed ? "Run" : "Wait"; color: c.armed ? Theme.accentText : Theme.text; font.weight: Font.DemiBold } }
            Chip { implicitWidth: Theme.sp(70); implicitHeight: Theme.sp(28); onClicked: AiService.declineConfirm()
                Label { anchors.centerIn: parent; text: "Cancel" } } }
    }
}
