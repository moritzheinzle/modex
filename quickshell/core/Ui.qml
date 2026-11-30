pragma Singleton
import QtQuick
import Quickshell
import "../services"

// Shared transient UI state: which popout is open, pins, keyboard grab, toasts.
Singleton {
    id: root

    property string openId: ""        // "hub", "settings", module id ...
    property string openScreen: ""
    property real anchorX: 0
    property bool pinned: false
    property bool kbd: false          // a text entry asked for the keyboard
    property bool launcherOpen: false
    property string launcherScreen: ""
    property int calOffset: 0         // months shown by calendar (wheel on clock)

    property string toastIcon: ""
    property string toastText: ""
    property real toastValue: -1
    property string toastScreen: ""

    readonly property bool needsCatcher: pinned || kbd || launcherOpen

    function hover(id, screenName, x) {
        closeTimer.stop();
        if (openId !== id || openScreen !== screenName) calOffset = 0;
        // A keyboard grab belongs to one panel and must never follow the pointer to another.
        if (openId !== id || openScreen !== screenName) { pinned = false; kbd = false; }
        openId = id; openScreen = screenName;
        if (x !== undefined) anchorX = x;
    }
    function leave() { if (!pinned && !kbd) closeTimer.restart(); }
    function keep() { closeTimer.stop(); }
    function toggle(id, screenName, x) {
        if (pinned && openId === id && openScreen === screenName) { dismiss(); return; }
        hover(id, screenName, x);
        pinned = true;
    }
    function pin(id, screenName, x) { hover(id, screenName, x); pinned = true; }
    function dismiss() {
        closeTimer.stop();
        openId = ""; pinned = false; kbd = false; launcherOpen = false; calOffset = 0;
    }
    function isOpen(id, screenName) { return openId === id && openScreen === screenName; }
    function flash(icon, text, value, screenName) {
        if (!Settings.osd) return;
        toastIcon = icon; toastText = text; toastValue = value === undefined ? -1 : value;
        toastScreen = screenName || Niri.focusedOutput;
        toastTimer.restart();
    }

    Timer {
        id: closeTimer
        interval: 250
        onTriggered: if (!root.pinned && !root.kbd) { root.openId = ""; root.calOffset = 0; }
    }
    Timer { id: toastTimer; interval: 1400; onTriggered: { root.toastText = ""; root.toastIcon = ""; } }
}
