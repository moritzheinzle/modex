import QtQuick
import "../core"
// Text entry. Takes the keyboard only after a click; Esc and Enter release it.
Rectangle {
    id: f
    property alias text: input.text
    property string placeholder: ""
    property bool releaseOnAccept: false
    signal accepted(string text)
    implicitHeight: Theme.sp(32)
    radius: Theme.radius * 0.7
    color: Theme.chip
    border.width: input.activeFocus ? 1 : 0
    border.color: Theme.accent
    function focusEntry() { Ui.kbd = true; input.forceActiveFocus(); }
    TextInput {
        id: input
        anchors.fill: parent; anchors.leftMargin: Theme.pad; anchors.rightMargin: Theme.pad
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentText
        font.family: Theme.font; font.pixelSize: Theme.fs + 1
        clip: true
        selectByMouse: true
        Keys.onEscapePressed: Ui.dismiss()
        onAccepted: { f.accepted(text); if (f.releaseOnAccept) { Ui.kbd = false; focus = false; } }
        Text { visible: input.text === "" ; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: f.placeholder
            color: Theme.muted; font: input.font; textFormat: Text.PlainText; elide: Text.ElideRight }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; propagateComposedEvents: true; cursorShape: Qt.IBeamCursor
        onPressed: m => { f.focusEntry(); m.accepted = false; } }
}
