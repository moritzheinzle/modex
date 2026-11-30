pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

// The island state machine. One place decides what each output's island shows.
// Priority: user-opened (launcher, ai, settings) > confirm > drop > notification/answer > osd
//           > media (hover) > hub (hover) > activity > idle.
// Transient events (osd, notification, answer) wait their turn and the island returns to the previous state.
// Only the focused output (or the output the user opened something on) reacts to events.
Singleton {
    id: root

    property string userState: ""        // "" | "launcher" | "ai"   (settings lives in Ui.openId)
    property string userScreen: ""
    property string aiPrefill: ""

    property var osdItem: null           // { kind, icon, text, sub, value, ms, screen }
    property bool answerShow: false
    property string dragScreen: ""
    property bool dropHold: false
    property string dropScreen: ""
    property bool mediaOpen: false
    property string mediaScreen: ""
    property string hoverScreen: ""      // output whose island the pointer is over
    readonly property bool paused: hoverScreen !== ""

    // continuous phases, animated only while something shows them
    property real rimPhase: 0
    property real orbTime: 0
    readonly property bool rimActive: AiService.busy || userState === "ai"
    readonly property bool orbActive: AiService.busy || userState === "ai" || answerShow || AiService.attention

    readonly property string focusScreen: {
        const f = Niri.focusedOutput;
        for (const s of Quickshell.screens) if (s.name === f) return f;
        return Quickshell.screens.length ? Quickshell.screens[0].name : "";
    }
    readonly property string evScreen: userState !== "" && userScreen !== "" ? userScreen : focusScreen
    readonly property int restH: Settings.barStyle === "islands" ? Theme.islandH : Theme.bar
    readonly property bool attached: Settings.barStyle !== "islands"   // flat top, hangs from the screen edge

    readonly property bool hasActivity: (Media.has && Media.playing) || Focus.running || AiService.busy
        || (Sys.hasBattery && Sys.charging && Sys.batteryPct < 100) || Shelf.items.length > 0

    function stateFor(s) {
        if (userState !== "" && s === userScreen) return userState;
        if (Ui.openId === "settings" && Ui.openScreen === s && Ui.pinned) return "settings";
        const ev = s === evScreen && userState === "";
        if (ev && AiService.attention) return "confirm";
        if ((dragScreen === s) || (dropHold && dropScreen === s)) return "drop";
        if (ev) {
            if (Notifs.toast !== null && Settings.eventOn("notifications")) return "notification";
            if (answerShow) return "answer";
            if (osdItem !== null && osdItem.screen === s) return "osd";
        }
        if (mediaOpen && mediaScreen === s && Media.has) return "media";
        if (Ui.openId === "hub" && Ui.openScreen === s) return "hub";
        return hasActivity ? "activity" : "idle";
    }
    // identifies the surface a keyboard grab belongs to
    readonly property string ownerKey: userState + "|" + userScreen + "|" + Ui.openId + "|" + Ui.openScreen + "|"
        + stateFor(Ui.openScreen !== "" ? Ui.openScreen : (userScreen !== "" ? userScreen : focusScreen))
    function exclusive(s) {
        const st = stateFor(s);
        return st === "ai" || st === "launcher" || (Ui.kbd && st === "hub");
    }
    readonly property bool kbdHeld: userState === "ai" || userState === "launcher" || Ui.kbd
    function describe() {
        const s = evScreen;
        return stateFor(s) + "|" + s + "|" + (kbdHeld ? "1" : "0");
    }

    // ---- events
    function osd(kind, icon, text, value, ms, sub) {
        if (kind !== "custom" && !Settings.eventOn(kind)) return;
        osdItem = { kind: kind, icon: icon || "", text: text || "", sub: sub || "", value: value === undefined ? -1 : value, ms: ms || 0, screen: focusScreen };
        osdTimer.restart(); osdStale.restart();
    }
    function answerReady() { if (userState !== "ai" && Settings.eventOn("notifications")) { answerShow = true; answerTimer.restart(); } }
    function dragEnter(s) { dragScreen = s; }
    function dragLeave(s) { if (dragScreen === s) dragScreen = ""; }
    function dropped(s) { dragScreen = ""; dropHold = true; dropScreen = s; dropTimer.restart(); }
    function mediaIn(s) { mediaTimer.stop(); mediaOpen = true; mediaScreen = s; }
    function mediaOut() { mediaTimer.restart(); }
    function copy(text) { copyProc.command = ["wl-copy", "--", text]; copyProc.running = true; }

    // ---- user actions
    function closeUser() { userState = ""; }
    function reset() {
        userState = ""; answerShow = false; dropHold = false; dragScreen = ""; mediaOpen = false;
        osdItem = null; Notifs.clearToasts();
    }
    function openLauncher(s) { Ui.closePanels(); answerShow = false; dropHold = false; userState = "launcher"; userScreen = s; }
    function openAi(s, text, submit) {
        Ui.closePanels(); answerShow = false; dropHold = false;
        userState = "ai"; userScreen = s;
        aiPrefill = submit ? "" : (text || "");
        if (submit && text) AiService.ask(text);
    }
    function toggleLauncher(s) { if (userState === "launcher") { userState = ""; return false; } openLauncher(s); return true; }
    function toggleAi(s) { if (userState === "ai") { userState = ""; return false; } openAi(s, "", false); return true; }

    Timer { id: osdTimer; interval: root.osdItem && root.osdItem.ms > 0 ? root.osdItem.ms : 1400
        running: root.osdItem !== null && root.stateFor(root.osdItem.screen) === "osd" && !root.paused
        onTriggered: root.osdItem = null }
    Timer { id: osdStale; interval: 7000; running: root.osdItem !== null && root.stateFor(root.osdItem.screen) !== "osd"
        onTriggered: root.osdItem = null }
    Timer { id: answerTimer; interval: 9000; running: root.answerShow && root.stateFor(root.evScreen) === "answer" && !root.paused
        onTriggered: root.answerShow = false }
    Timer { id: dropTimer; interval: 6000; running: root.dropHold && root.dragScreen === "" && !root.paused
        onTriggered: root.dropHold = false }
    Timer { id: mediaTimer; interval: 250; onTriggered: if (root.hoverScreen !== root.mediaScreen) root.mediaOpen = false }
    Process { id: copyProc }

    NumberAnimation { target: root; property: "rimPhase"; from: 0; to: 6.2831853; duration: 4200; loops: Animation.Infinite
        running: root.rimActive && Theme.motion }
    NumberAnimation { target: root; property: "orbTime"; from: 0; to: 3600; duration: 3600000; loops: Animation.Infinite
        running: root.orbActive && Theme.motion }
}
