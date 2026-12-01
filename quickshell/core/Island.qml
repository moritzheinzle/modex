pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

// The island state machine. One place decides what each output's island shows.
// Priority: user-opened (launcher, ai, settings) > confirm > drop > timer (finished) > notification/answer > osd
//           > media (hover on the art) > activity > idle.
// The hub lives in the LEFT island now (Ui.openId "hub", side "left"); the centre never opens it.
// Transient events (osd, notification, answer) wait their turn and the island returns to the previous state.
// Only the focused output (or the output the user opened something on) reacts to events.
Singleton {
    id: root

    property string userState: ""        // "" | "launcher" | "ai"   (settings lives in Ui.openId)
    property string userScreen: ""
    property string aiPrefill: ""
    signal spotEnter()                    // test only: press Enter in the spotlight field
    property string spotModeText: ""      // test only: what Enter would do
    property string spotPrefill: ""       // text the spotlight field starts with
    property string spotView: "search"   // spotlight: search | answer (merged mode)

    property var osdItem: null           // { kind, icon, text, sub, value, ms, screen }
    property bool answerShow: false
    property string dragScreen: ""
    property bool dropHold: false
    property string dropScreen: ""
    property bool mediaOpen: false
    property string mediaScreen: ""
    property string hoverScreen: ""      // output whose island the pointer is over
    property int hoverWs: -1             // workspace id whose dot the pointer is on (the left panel highlights it)
    property bool panelFresh: false      // a side panel is opening from rest: its rows stagger in (RiseIn), once
    readonly property bool paused: hoverScreen !== ""

    // continuous phases, animated only while something shows them
    property real rimPhase: 0
    property real orbTime: 0
    readonly property bool rimActive: AiService.busy || userState === "ai" || (userState === "launcher" && spotView === "answer")
    readonly property bool orbActive: AiService.busy || userState === "ai" || userState === "launcher" || (answerShow && stateFor(evScreen) === "answer") || AiService.attention

    readonly property string focusScreen: {
        const f = Niri.focusedOutput;
        for (const s of Quickshell.screens) if (s.name === f) return f;
        return Quickshell.screens.length ? Quickshell.screens[0].name : "";
    }
    readonly property string evScreen: userState !== "" && userScreen !== "" ? userScreen : focusScreen
    readonly property string layout: Settings.layout
    readonly property bool frame: layout === "frame"
    readonly property int frameW: Theme.sp(8)
    readonly property bool islandLike: layout === "islands" || layout === "island-only" || layout === "dock"
    readonly property int restH: islandLike ? Theme.islandH : Theme.bar
    readonly property bool attached: !islandLike                    // flat top, hangs from the screen edge
    readonly property bool sidesShown: layout !== "island-only" && layout !== "dock"
    readonly property int topY: islandLike ? Theme.islandTop : 0
    readonly property int topReserve: frame ? Theme.bar : (topY + restH + Theme.sp(Settings.topGap))

    readonly property bool hasActivity: (Media.has && Media.playing) || Focus.running || AiService.busy || AiService.runningTimers.length > 0
        || (Sys.hasBattery && Sys.charging && Sys.batteryPct < 100) || Shelf.items.length > 0

    function stateFor(s) {
        if (userState !== "" && s === userScreen) return userState;
        if (Ui.openId === "settings" && Ui.openScreen === s && Ui.pinned) return "settings";
        const ev = s === evScreen && userState === "";
        if (ev && AiService.attention) return "confirm";
        if ((dragScreen === s) || (dropHold && dropScreen === s)) return "drop";
        if (ev && AiService.ringing.length > 0) return "timer";
        if (ev) {
            if (Notifs.toast !== null && Settings.eventOn("notifications")) return "notification";
            if (answerShow) return "answer";
            if (osdItem !== null && osdItem.screen === s) return "osd";
        }
        if (mediaOpen && mediaScreen === s && Media.has) return "media";
        return hasActivity ? "activity" : "idle";
    }
    // identifies the surface a keyboard grab belongs to
    readonly property string ownerKey: userState + "|" + userScreen + "|" + Ui.openId + "|" + Ui.openScreen + "|"
        + stateFor(Ui.openScreen !== "" ? Ui.openScreen : (userScreen !== "" ? userScreen : focusScreen))
    function exclusive(s) {
        const st = stateFor(s);
        return st === "ai" || st === "launcher" || (Ui.kbd && Ui.openScreen === s && Ui.openId !== "" && Ui.openSide !== "centre");
    }
    readonly property bool kbdHeld: userState === "ai" || userState === "launcher" || Ui.kbd
    function describe() {
        const s = evScreen;
        return stateFor(s) + "|" + s + "|" + (kbdHeld ? "1" : "0");
    }

    property string settingsPage: "looks"
    // the two-column control center needs a wide output; narrower ones always use one column
    // (a side panel never grows past its half of the bar, so two columns need a really wide output)
    function twoCol(scr) { return Settings.ccExpanded && scr !== undefined && scr !== null && scr.width >= 1900; }
    property bool ccEditing: false       // control center tile edit mode
    // Control center page chosen by a click or IPC ("main" | wifi | bt | sound | display | focus | power). It belongs to the
    // icon that was open when it was chosen: moving to another icon drops it, so hover always shows that icon's own view.
    property string ccPageSet: ""
    property string ccPageFor: ""
    readonly property string ccPage: ccPageFor === Ui.openId ? ccPageSet : ""
    function setCcPage(p) { ccPageSet = p === "" ? "" : p; ccPageFor = Ui.openId; }
    // pages that a hover alone opens (the icons without a focused view of their own)
    readonly property var hoverPages: ({ bluetooth: "bt", brightness: "display", focus: "focus" })
    function mediaPeek(s) { mediaScreen = s; mediaOpen = true; mediaPeekTimer.restart(); }
    property var bdStates: ({})
    function setBackdropState(name, t) { const m = Object.assign({}, bdStates); m[name] = t; bdStates = m; }
    property var layouts: ({})
    function setLayoutText(name, t) { const m = Object.assign({}, layouts); m[name] = t; layouts = m; }
    // live merge spans per output for FrameEdges (key: "l" | "c" | "r" | "b" -> Qt.vector4d(x0, x1, amt, extra))
    property var frameSpans: ({})
    function setFrameSpan(name, key, x0, x1, amt, extra) {
        const cur = frameSpans[name] || ({});
        const v = Qt.vector4d(x0, x1, amt, extra);
        const prev = cur[key];
        if (prev && Math.abs(prev.x - v.x) < 0.25 && Math.abs(prev.y - v.y) < 0.25 && Math.abs(prev.z - v.z) < 0.005 && Math.abs(prev.w - v.w) < 0.25) return;
        const nextScr = Object.assign({}, cur);
        nextScr[key] = v;
        const m = Object.assign({}, frameSpans);
        m[name] = nextScr;
        frameSpans = m;
    }
    function frameSpan(name, key) {
        const s = frameSpans[name];
        return (s && s[key]) ? s[key] : Qt.vector4d(0, 0, 0, 0);
    }

    // ---- reactive layout --------------------------------------------------------------------------
    // Pure: plain numbers in, plain numbers out (also exercised by the test-only layoutCheck IPC).
    // p: { W, m (outer margin), gap, connected, L:[width per level 0..4], R:[...], C (wanted centre width), cmin,
    //      expand: "left"|"right"|"", ew (wanted width of the expanded side), lockL, lockR (levels, -1 = free) }
    // The centre island is ALWAYS centred: its midpoint is exactly W/2 in every state (its width keeps the parity of W).
    // Sides adapt to what is left of each half: avail = (W - cw) / 2 - m - gap. A resting side takes the first compaction
    // level (labels, fewer modules, one pill) that fits. An expanded side keeps its resting top row (locked level) and its
    // panel grows downwards; its width is limited to its own half, so it can never push the centre or touch it.
    function layoutFor(p) {
        const g = p.gap, W = p.W, m = p.m;
        const last = a => a.length ? a[a.length - 1] : 0;
        const sideMin = Math.max(last(p.L), last(p.R));
        const reserve = sideMin > 0 ? m + g + sideMin : m;
        let cw = Math.round(Math.min(Math.max(p.cmin, p.C), Math.max(0, W - 2 * reserve)));
        cw -= (W - cw) % 2;                                // same parity as W: cx is an integer and the midpoint is exactly W/2
        const cx = (W - cw) / 2;
        const avail = Math.max(0, cx - m - (p.connected ? 0 : g));
        const pick = (arr, lock) => {
            if (lock >= 0) return Math.min(lock, arr.length - 1);
            for (let l = 0; l < arr.length; l++) if (arr[l] <= avail + 0.01) return l;
            return Math.max(0, arr.length - 1);
        };
        const ll = pick(p.L, p.lockL), rl = pick(p.R, p.lockR);
        let lw = Math.min(p.L[ll] || 0, avail), rw = Math.min(p.R[rl] || 0, avail);
        if (p.expand === "left") lw = Math.min(Math.max(lw, p.ew), avail);
        if (p.expand === "right") rw = Math.min(Math.max(rw, p.ew), avail);
        const lx = m;
        let rx = W - m - rw;
        if (p.connected) {                       // one bar: sides stretch up to the centre bulge
            lw = Math.max(0, cx - lx); rx = cx + cw; rw = Math.max(0, W - m - rx);
        }
        return { lx: lx, lw: lw, ll: ll, cx: cx, cw: cw, rx: rx, rw: rw, rl: rl, avail: avail };
    }
    // test-only: "ok N" or the first violated invariant across output widths and scales
    function layoutCheck() {
        let n = 0;
        for (const W of [1280, 1440, 1920]) for (const k of [0.85, 1, 1.3]) for (const conn of [false, true]) for (const exp of ["", "left", "right"])
        for (const C of [100, 150, 330, 460, 560, 640]) for (const lk of [-1, 0, 2]) {
            const sc = x => Math.round(x * k), gap = conn ? 0 : sc(8);
            const p = { W: W, m: conn ? 0 : sc(12), gap: gap, connected: conn, L: [sc(260), sc(200), sc(150), sc(100), sc(60)], R: [sc(190), sc(170), sc(120), sc(100), sc(40)],
                        C: sc(C), cmin: sc(100), expand: exp, ew: sc(420), lockL: exp === "left" ? lk : -1, lockR: exp === "right" ? lk : -1 };
            const r = layoutFor(p); n++;
            const e = 0.5, cEnd = r.cx + r.cw;
            const bad = Math.abs(r.cx + r.cw / 2 - W / 2) > 1 || r.lx < p.m - e || r.rx + r.rw > W - p.m + e
                || r.cx < r.lx + r.lw + (r.lw > 0 ? gap : 0) - e || cEnd + (r.rw > 0 ? gap : 0) > r.rx + e
                || r.cw < 0 || r.lw < 0 || r.rw < 0 || r.cw < Math.min(p.C, p.cmin) - 1.5
                || (exp === "left" && r.lw > r.avail + e) || (exp === "right" && r.rw > r.avail + e);
            if (bad) return "violation " + JSON.stringify({ W: W, k: k, conn: conn, exp: exp, C: C, lk: lk, r: r });
        }
        return "ok " + n;
    }

    // ---- events
    function osd(kind, icon, text, value, ms, sub) {
        if (kind !== "custom" && !Settings.eventOn(kind)) return;
        osdItem = { kind: kind, icon: icon || "", text: text || "", sub: sub || "", value: value === undefined ? -1 : value, ms: ms || 0, screen: focusScreen };
        osdTimer.restart(); osdStale.restart();
    }
    function answerReady() { if (userState === "" && Settings.eventOn("notifications")) { answerShow = true; answerTimer.restart(); } }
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
    function openLauncher(s) { Ui.closePanels(); answerShow = false; dropHold = false; spotView = Settings.spotlightMerge && AiService.busy ? "answer" : "search"; userState = "launcher"; userScreen = s; }
    function openAi(s, text, submit) {
        Ui.closePanels(); answerShow = false; dropHold = false;
        if (Settings.spotlightMerge) {           // one centre state for search and assistant
            userState = "launcher"; userScreen = s;
            if (submit && text) { spotView = "answer"; AiService.ask(text); aiPrefill = ""; }
            else { spotView = "search"; spotPrefill = text || ""; }
            return;
        }
        userState = "ai"; userScreen = s;
        aiPrefill = submit ? "" : (text || "");
        if (submit && text) AiService.ask(text);
    }
    function toggleLauncher(s) { if (userState === "launcher") { userState = ""; return false; } openLauncher(s); return true; }
    function toggleAi(s) { if (Settings.spotlightMerge) return toggleLauncher(s); if (userState === "ai") { userState = ""; return false; } openAi(s, "", false); return true; }

    Timer { id: osdTimer; interval: root.osdItem && root.osdItem.ms > 0 ? root.osdItem.ms : 1400
        running: root.osdItem !== null && root.stateFor(root.osdItem.screen) === "osd" && !root.paused
        onTriggered: root.osdItem = null }
    Timer { id: osdStale; interval: 7000; running: root.osdItem !== null && root.stateFor(root.osdItem.screen) !== "osd"
        onTriggered: root.osdItem = null }
    Timer { id: answerTimer; interval: 9000; running: root.answerShow && root.stateFor(root.evScreen) === "answer" && !root.paused
        onTriggered: root.answerShow = false }
    Timer { id: dropTimer; interval: 6000; running: root.dropHold && root.dragScreen === "" && !root.paused
        onTriggered: root.dropHold = false }
    Timer { id: mediaPeekTimer; interval: 4000; onTriggered: if (root.hoverScreen !== root.mediaScreen) root.mediaOpen = false }
    Timer { id: mediaTimer; interval: 250; onTriggered: if (root.hoverScreen !== root.mediaScreen) root.mediaOpen = false }
    Process { id: copyProc }

    NumberAnimation { target: root; property: "rimPhase"; from: 0; to: 6.2831853; duration: 4200; loops: Animation.Infinite
        running: root.rimActive && Theme.motion }
    NumberAnimation { target: root; property: "orbTime"; from: 0; to: 3600; duration: 3600000; loops: Animation.Infinite
        running: root.orbActive && Theme.motion }
}
