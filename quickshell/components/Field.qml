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
    property bool grabTab: false         // Tab emits tabbed() instead of moving focus
    signal accepted(string text)
    signal ctrlAccepted(string text)     // Ctrl+Enter
    signal tabbed()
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
        Keys.onPressed: e => {
            if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) { f.ctrlAccepted(text); e.accepted = true; }
            else if (e.key === Qt.Key_Tab && f.grabTab) { f.tabbed(); e.accepted = true; }
        }
        onAccepted: { f.accepted(text); if (f.releaseOnAccept) { Ui.release(); focus = false; } }
        Text { visible: input.text === "" ; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: f.placeholder
            color: Theme.muted; font: input.font; textFormat: Text.PlainText; elide: Text.ElideRight }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; propagateComposedEvents: true; cursorShape: Qt.IBeamCursor
        onPressed: m => { f.focusEntry(); m.accepted = false; } }
}
