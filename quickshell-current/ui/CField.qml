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
    function releaseEntry() { input.focus = false; if (f.field && f.field.kbdSlot === f.idx) f.field.release(); }
    onVisibleChanged: if (!visible) releaseEntry()
    Component.onDestruction: releaseEntry()
    Connections {
        target: f.field
        function onKbdSlotChanged() {
            if (!f.field) return;
            if (f.grabOnShow && f.field.kbdSlot === f.idx) Qt.callLater(() => f.input.forceActiveFocus());
            else if (f.field.kbdSlot !== f.idx && f.input.activeFocus) f.input.focus = false;
        }
    }
    Rectangle { anchors.fill: parent; radius: height / 2; color: Pal.chip; border.width: 1; border.color: input.activeFocus ? Pal.accent : Pal.hair }
    TextInput {
        id: input
        x: f.big ? 20 : 14; width: Math.max(20, parent.width - x - 14); height: parent.height
        verticalAlignment: TextInput.AlignVCenter
        color: Pal.text; selectionColor: Pal.accent; selectedTextColor: Pal.accentText
        font.family: "Inter"; font.pixelSize: f.big ? 18 : 13
        clip: true; selectByMouse: true
        Keys.onEscapePressed: e => { f.releaseEntry(); e.accepted = true; f.escaped(); }
        Keys.onTabPressed: e => { f.tabbed(); e.accepted = true; }
        onAccepted: { f.accepted(text); if (f.releaseOnAccept) f.releaseEntry(); }
        onTextChanged: f.edited(text)
        onActiveFocusChanged: if (!activeFocus && f.field && f.field.kbdSlot === f.idx && !f.grabOnShow) f.field.release()
        Text { visible: input.text === "" && !input.preeditText; x: 0; width: parent.width; height: parent.height; verticalAlignment: Text.AlignVCenter
            text: f.placeholder; color: Pal.muted; font: input.font; textFormat: Text.PlainText; elide: Text.ElideRight }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; cursorShape: Qt.IBeamCursor; onPressed: m => { f.focusEntry(); m.accepted = false; } }
}
