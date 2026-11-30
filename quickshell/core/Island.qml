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
    readonly property bool islandLike: layout === "islands" || layout === "island-only" || layout === "dock"
    readonly property int restH: islandLike ? Theme.islandH : Theme.bar
    readonly property bool attached: !islandLike                    // flat top, hangs from the screen edge
    readonly property bool sidesShown: layout !== "island-only" && layout !== "dock"
    readonly property int topY: islandLike ? Theme.islandTop : 0
    readonly property int topReserve: topY + restH + Theme.sp(Settings.topGap)

    readonly property bool hasActivity: (Media.has && Media.playing) || Focus.running || AiService.busy || AiService.runningTimers.length > 0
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

    property string settingsPage: "looks"
    // the two-column control center needs a wide output; narrower ones always use one column
    function twoCol(scr) { return Settings.ccExpanded && scr !== undefined && scr !== null && scr.width >= 1100; }
    property bool ccEditing: false       // control center tile edit mode
    property string ccPage: ""           // control center detail page ("" = overview)
    function pageFor(mod) { return ({ network: "wifi", bluetooth: "bt", volume: "sound", battery: "power", brightness: "display", notifications: "focus" })[mod] || ""; }
    property var bdStates: ({})
    function setBackdropState(name, t) { const m = Object.assign({}, bdStates); m[name] = t; bdStates = m; }
    property var layouts: ({})
    function setLayoutText(name, t) { const m = Object.assign({}, layouts); m[name] = t; layouts = m; }

    // ---- reactive layout --------------------------------------------------------------------------
    // Pure: plain numbers in, plain numbers out (also exercised by the test-only layoutCheck IPC).
    // p: { W, m (outer margin), gap, connected, L:[width per level 0..4], R:[...], C (wanted centre width), cmin,
    //      expand: "left"|"right"|"", ew (wanted width of the expanded side), lockL, lockR (levels, -1 = free) }
    // Sides compact level by level (title shortens, title hides, labels hide, single pill) when the centre grows;
    // the centre yields (down to cmin) when a side expands; the expanded island always wins.
    function layoutFor(p) {
        const g = p.gap, avail = p.W - 2 * p.m, top = 4;
        let ll = p.lockL >= 0 ? p.lockL : 0, rl = p.lockR >= 0 ? p.lockR : 0;
        const lwAt = () => p.L[Math.min(ll, p.L.length - 1)], rwAt = () => p.R[Math.min(rl, p.R.length - 1)];
        let lw = lwAt(), rw = rwAt(), cw = Math.max(p.cmin, p.C);
        if (p.expand === "left") lw = Math.max(lw, p.ew);
        if (p.expand === "right") rw = Math.max(rw, p.ew);
        const total = () => lw + cw + rw + (lw > 0 ? g : 0) + (rw > 0 ? g : 0);
        const sideExp = p.expand === "left" || p.expand === "right";
        for (let guard = 40; total() > avail + 0.01 && guard > 0; guard--) {
            const canL = p.lockL < 0 && ll < top && lw > 0 && p.expand !== "left";
            const canR = p.lockR < 0 && rl < top && rw > 0 && p.expand !== "right";
            if (sideExp) {
                if (cw > p.cmin) cw = Math.max(p.cmin, cw - (total() - avail));
                else if (canL) { ll++; lw = lwAt(); }
                else if (canR) { rl++; rw = rwAt(); }
                else break;
            } else {
                if (canL && (!canR || lw >= rw)) { ll++; lw = lwAt(); }
                else if (canR) { rl++; rw = rwAt(); }
                else if (cw > p.cmin) cw = Math.max(p.cmin, cw - (total() - avail));
                else break;
            }
        }
        let over = total() - avail;
        if (over > 0.01) {                       // last resort: never leave the output
            const takeC = Math.min(over, cw); cw -= takeC; over -= takeC;
            const fixL = p.expand === "left", fixR = p.expand === "right";
            const sl = fixL ? 0 : lw, sr = fixR ? 0 : rw, st = sl + sr;
            if (over > 0.01 && st > 0) { const t = Math.min(over, st); lw -= t * sl / st; rw -= t * sr / st; over -= t; }
            if (over > 0.01) { if (fixL) lw = Math.max(0, lw - over); else if (fixR) rw = Math.max(0, rw - over); }
        }
        const lx = p.m;
        let rx = p.W - p.m - rw;
        const minx = lx + lw + (lw > 0 ? g : 0), maxx = rx - (rw > 0 ? g : 0) - cw;
        let cx = Math.max(minx, Math.min(maxx, Math.round(p.W / 2 - cw / 2)));
        if (maxx < minx) cx = minx;
        if (p.connected) {                       // one bar: sides stretch up to the centre bulge
            lw = Math.max(0, cx - lx); rx = cx + cw; rw = Math.max(0, p.W - p.m - rx);
        }
        return { lx: lx, lw: lw, ll: ll, cx: cx, cw: cw, rx: rx, rw: rw, rl: rl };
    }
    // test-only: "ok N" or the first violated invariant across output widths and scales
    function layoutCheck() {
        let n = 0;
        for (const W of [1280, 1440, 1920]) for (const k of [0.85, 1, 1.3]) for (const conn of [false, true]) for (const exp of ["", "left", "right"])
        for (const C of [100, 150, 330, 460, 560, 640]) for (const lk of [-1, 0, 2]) {
            const sc = x => Math.round(x * k), gap = conn ? 0 : 8;
            const p = { W: W, m: conn ? 0 : sc(12), gap: gap, connected: conn, L: [sc(330), sc(260), sc(170), sc(120), sc(80)], R: [sc(300), sc(240), sc(190), sc(110), sc(70)],
                        C: sc(C), cmin: sc(100), expand: exp, ew: sc(420), lockL: exp === "left" ? lk : -1, lockR: exp === "right" ? lk : -1 };
            const r = layoutFor(p); n++;
            const e = 0.5, cEnd = r.cx + r.cw;
            const bad = r.lx < p.m - e || r.rx + r.rw > W - p.m + e || r.cx < r.lx + r.lw + (r.lw > 0 ? gap : 0) - e || cEnd + (r.rw > 0 ? gap : 0) > r.rx + e
                || r.cw < 0 || r.lw < 0 || r.rw < 0 || r.cw < Math.min(p.C, p.cmin) - e;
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
    Timer { id: mediaTimer; interval: 250; onTriggered: if (root.hoverScreen !== root.mediaScreen) root.mediaOpen = false }
    Process { id: copyProc }

    NumberAnimation { target: root; property: "rimPhase"; from: 0; to: 6.2831853; duration: 4200; loops: Animation.Infinite
        running: root.rimActive && Theme.motion }
    NumberAnimation { target: root; property: "orbTime"; from: 0; to: 3600; duration: 3600000; loops: Animation.Infinite
        running: root.orbActive && Theme.motion }
}
