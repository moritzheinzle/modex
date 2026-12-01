import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Exists only while a user panel is open or the keyboard is held: a click anywhere else closes it and gives the keyboard back.
PanelWindow {
    required property var scr
    required property var field
    screen: scr
    visible: field.userKind !== "" || field.kbdSlot >= 0 || field.splitPinned
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "modex-catcher"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; onPressed: Cur.dismiss() }
}
