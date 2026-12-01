import QtQuick
import "../core"
import "."

// Text entry. It takes the keyboard only when clicked (or when asked by the assistant panel) and gives it back on Esc,
// Enter (when releaseOnAccept), losing focus, or when the panel closes.
Item {
    id: f
    property var field: null
    property int idx: 0
    property string placeholder: ""
    property bool grabOnShow: false
    property bool releaseOnAccept: false
    property alias text: input.text
    property alias input: input
    property bool big: false
    signal accepted(string text)
    signal edited(string text)
    signal escaped()
    signal tabbed()
    implicitHeight: big ? 46 : 34
    function focusEntry() { if (field) field.grab(idx); input.forceActiveFocus(); }
    Rectangle { anchors.fill: parent; radius: height / 2; color: Pal.chip; border.width: input.activeFocus ? 1 : 0; border.color: Pal.accent }
    TextInput {
        id: input
        x: f.big ? 20 : 14; width: parent.width - x - 14; height: parent.height
        verticalAlignment: TextInput.AlignVCenter
        color: Pal.text; selectionColor: Pal.accent; selectedTextColor: Pal.accentText
        font.family: "Inter"; font.pixelSize: f.big ? 18 : 13
        clip: true; selectByMouse: true
        Keys.onEscapePressed: f.escaped()
        Keys.onTabPressed: f.tabbed()
        onAccepted: { f.accepted(text); if (f.releaseOnAccept) { if (f.field) f.field.release(); focus = false; } }
        onTextChanged: f.edited(text)
        onActiveFocusChanged: if (!activeFocus && f.field && f.field.kbdSlot === f.idx && !f.grabOnShow) f.field.release()
        Text { visible: input.text === "" && !input.preeditText; x: 0; width: parent.width; height: parent.height; verticalAlignment: Text.AlignVCenter
            text: f.placeholder; color: Pal.muted; font: input.font; textFormat: Text.PlainText; elide: Text.ElideRight }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; cursorShape: Qt.IBeamCursor; onPressed: m => { f.focusEntry(); m.accepted = false; } }
}
