import QtQuick
import "../core"
// Text entry. Takes the keyboard only after a click (or when its island state asks for it); Esc and
// Enter (when releaseOnAccept) release it.
Rectangle {
    id: f
    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property bool releaseOnAccept: false
    property bool big: false
    property bool secret: false          // masked entry (passwords)
    signal accepted(string text)
    implicitHeight: Theme.sp(big ? 46 : 32)
    radius: big ? height / 2 : Theme.radius * 0.7
    color: big ? Theme.chip : Theme.chip
    border.width: input.activeFocus ? 1 : 0
    border.color: Theme.accent
    function focusEntry() { Ui.grab(); input.forceActiveFocus(); }
    TextInput {
        id: input
        anchors.fill: parent; anchors.leftMargin: Theme.pad + (f.big ? Theme.sp(6) : 0); anchors.rightMargin: Theme.pad
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
        font.family: Theme.font; font.pixelSize: f.big ? Theme.sp(17) : Theme.fs + 1
        clip: true
        selectByMouse: true
        echoMode: f.secret ? TextInput.Password : TextInput.Normal
        passwordCharacter: "\u2022"
        Keys.onEscapePressed: Ui.dismiss()
        onAccepted: { f.accepted(text); if (f.releaseOnAccept) { Ui.release(); focus = false; } }
        Text { visible: input.text === "" ; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: f.placeholder
            color: Theme.muted; font: input.font; textFormat: Text.PlainText; elide: Text.ElideRight }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; propagateComposedEvents: true; cursorShape: Qt.IBeamCursor
        onPressed: m => { f.focusEntry(); m.accepted = false; } }
}
