import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "."

// Confirmation for an assistant command, without a card: the question as text, the exact command in mono on a quiet fill, two text
// buttons. The command is shown in full as plain text and only runs on an explicit click, 700 ms after it appeared; there is no keyboard path.
Item {
    id: c
    property bool armed: false
    property string cmd: AiService.confirmCmd
    onCmdChanged: { armed = false; if (cmd !== "") arm.restart(); }
    Component.onCompleted: if (cmd !== "") arm.restart()
    Timer { id: arm; interval: 700; onTriggered: c.armed = true }
    implicitHeight: cc.implicitHeight
    ColumnLayout { id: cc; width: parent.width; spacing: Theme.sp(8)
        Label { text: AiService.confirmTool ? "Allow this?" : "Run this?"; font.pixelSize: Theme.sp(16); font.weight: Font.Medium; elide: Text.ElideNone }
        Label { Layout.fillWidth: true; visible: AiService.confirmReason !== ""; text: AiService.confirmReason; color: Theme.muted; font.pixelSize: Theme.sp(12); wrapMode: Text.Wrap; elide: Text.ElideNone }
        Rectangle { Layout.fillWidth: true; Layout.topMargin: Theme.sp(4); implicitHeight: cmd.implicitHeight + Theme.sp(24); radius: Theme.sp(10); color: Theme.alpha(Theme.text, 0.06)
            TextEdit { id: cmd; x: Theme.sp(12); y: Theme.sp(12); width: parent.width - Theme.sp(24); readOnly: true; selectByMouse: true; text: AiService.confirmCmd
                textFormat: TextEdit.PlainText; wrapMode: TextEdit.WrapAnywhere; color: Theme.text; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: Theme.sp(12) } }
        RowLayout { Layout.fillWidth: true; Layout.topMargin: Theme.sp(4); spacing: Theme.sp(8)
            Repeater { model: [{ run: true }, { run: false }]
                Item { required property var modelData
                    readonly property bool on: modelData.run ? c.armed : true
                    implicitWidth: bl.implicitWidth + Theme.sp(24); implicitHeight: Theme.sp(32)
                    Rectangle { anchors.fill: parent; radius: Theme.sp(10); color: Theme.alpha(Theme.text, 0.06); opacity: bm.containsMouse && parent.on ? 1 : 0
                        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 120 } } }
                    Label { id: bl; anchors.centerIn: parent; text: !modelData.run ? "Cancel" : (AiService.confirmTool ? "Allow" : "Run"); font.pixelSize: Theme.sp(14); font.weight: Font.Medium; elide: Text.ElideNone
                        color: modelData.run ? Theme.text : Theme.muted; opacity: parent.on ? 1 : 0.4 }
                    MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { if (modelData.run) { if (c.armed) AiService.runConfirmed(); } else AiService.declineConfirm(); } } } }
        }
    }
}
