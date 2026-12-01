pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../services"

// The island state machine. One place decides what each output's island shows.
// Priority: user-opened (launcher, ai, settings) > confirm > drop > timer (finished) > calendar > notification/answer > osd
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

    // ---- hover split: the resting pill separates into one sub-island per current activity (see island/SplitContent.qml)
    property string splitScreen: ""      // output whose pill is split by hover (set after 60 ms of intent; cleared 250 ms after leaving)
    property bool splitPinned: false     // a click on the group keeps it open until dismissed
    property string splitPending: ""
    property real testSep: -1            // test only: hold the split at this point of its morph
    property var testActs: []            // test only: force activities on ("music", "timer", "focus", "ai", "charging", "files")
    readonly property var activitiesRaw: {
        const t = testActs, has = k => t.indexOf(k) >= 0, on = k => Settings.splitKinds.indexOf(k) >= 0;
        const o = [];
        if (on("music") && ((Media.has && Media.playing) || has("music"))) o.push({ id: "music", kind: "music", w: 290 });
        if (on("timer")) {
            for (const tm of AiService.runningTimers.slice(0, 3)) o.push({ id: "timer:" + tm.id, kind: "timer", tid: tm.id, w: 150 });
            if (has("timer") && AiService.runningTimers.length === 0) o.push({ id: "timer:demo", kind: "timer", tid: "", w: 150 });
        }
        if (on("focus") && (Focus.running || has("focus"))) o.push({ id: "focus", kind: "focus", w: 150 });
        if (on("ai") && (AiService.busy || answerShow || has("ai"))) o.push({ id: "ai", kind: "ai", w: 170 });
        if (on("charging") && ((Sys.hasBattery && Sys.charging && Sys.batteryPct < 100) || has("charging"))) o.push({ id: "charging", kind: "charging", w: 140 });
        if (on("files") && (Shelf.items.length > 0 || has("files"))) o.push({ id: "files", kind: "files", w: 160 });
        return o;
    }
    readonly property string activitiesKey: activitiesRaw.map(a => a.id).join("|")
    property var activities: []          // only replaced when the set changes (the raw list is re-evaluated every second by the timers)
    onActivitiesKeyChanged: activities = activitiesRaw
    Component.onCompleted: activities = activitiesRaw
    // order of the drops: the clock in the middle, the activities alternate right, left (most important nearest); more than 4
    // become 3 plus "+N", so there are never more than 5 drops
    function splitOrder(acts) {
        if (acts.length === 0) return [];
        let list = acts.slice();
        if (list.length > 4) list = list.slice(0, 3).concat([{ id: "more", kind: "more", w: 140, n: list.length - 3 }]);
        const left = [], right = [];
        list.forEach((a, i) => { if (i % 2 === 0) right.push(a); else left.push(a); });
        return left.reverse().concat([{ id: "clock", kind: "clock", w: 170 }], right);
    }
    // Pure: widths in, rectangles out (relative to the group box). The clock is exactly in the middle of the box: the first row
    // takes the drops nearest to it while a clock-centred row still fits, the others go to further rows, each centred.
    function splitLayout(order0, maxW, gap, H, k) {
        const order = order0.map(a => Object.assign({}, a, { w: Math.round(a.w * (k || 1)) }));
        const n = order.length;
        if (n === 0) return { cw: 0, ch: 0, items: [] };
        const ci = Math.max(0, order.findIndex(a => a.kind === "clock")), clk = order[ci];
        const near = [];
        for (let d = 1; d < n; d++) { if (ci + d < n) near.push(ci + d); if (ci - d >= 0) near.push(ci - d); }
        const first = [clk], rest = [];
        let lext = 0, rext = 0;
        for (const i of near) {
            const a = order[i], onLeft = i < ci, l = lext + (onLeft ? a.w + gap : 0), r = rext + (onLeft ? 0 : a.w + gap);
            if (rest.length === 0 && 2 * Math.max(l, r) + clk.w <= maxW) { lext = l; rext = r; if (onLeft) first.unshift(a); else first.push(a); }
            else rest.push(a);
        }
        const tot = r => r.reduce((s, a) => s + a.w, 0) + (r.length - 1) * gap;
        const rows = [];
        for (const a of rest) { const row = rows[rows.length - 1]; if (row && tot(row.concat([a])) <= maxW) row.push(a); else rows.push([a]); }
        const cw = Math.max.apply(null, [2 * Math.max(lext, rext) + clk.w].concat(rows.map(tot)));
        const items = [];
        const place = (row, x, y) => row.forEach(a => { items.push({ a: a, x: x, y: y, w: a.w, h: H }); x += a.w + gap; });
        place(first, (cw - clk.w) / 2 - lext, 0);
        rows.forEach((r, ri) => place(r, (cw - tot(r)) / 2, (ri + 1) * (H + gap)));
        return { cw: cw, ch: (rows.length + 1) * H + rows.length * gap, items: items };
    }

    // The calendar in the centre island: shown by resting on the clock (hover), kept by a click or IPC (pinned).
    function openCalendar(s, pin) {
        if (pin) Ui.pin("calendar", s, 0, "centre"); else Ui.hover("calendar", s, 0, "centre");
        splitClose();
    }

    readonly property bool hasActivity: (Media.has && Media.playing) || Focus.running || AiService.busy || AiService.runningTimers.length > 0
        || (Sys.hasBattery && Sys.charging && Sys.batteryPct < 100) || Shelf.items.length > 0

    function stateFor(s) {
        if (userState !== "" && s === userScreen) return userState;
        if (Ui.openId === "settings" && Ui.openScreen === s && Ui.pinned) return "settings";
        const ev = s === evScreen && userState === "";
        if (ev && AiService.attention) return "confirm";
        if ((dragScreen === s) || (dropHold && dropScreen === s)) return "drop";
        if (ev && AiService.ringing.length > 0) return "timer";
        if (userState === "" && Ui.openId === "calendar" && Ui.openSide === "centre" && Ui.openScreen === s) return "calendar";
        if (ev) {
            if (Notifs.toast !== null && Settings.eventOn("notifications")) return "notification";
            if (answerShow) return "answer";
            if (osdItem !== null && osdItem.screen === s) return "osd";
        }
        if (splitScreen === s && userState === "" && Settings.splitOn && activities.length > 0) return "split";
        if (mediaOpen && mediaScreen === s && Media.has) return "media";
        if (ev && Suggest.show) return "suggest";
        return hasActivity ? "activity" : "idle";
    }
    // identifies the surface a keyboard grab belongs to
    readonly property string ownerKey: userState + "|" + userScreen + "|" + Ui.openId + "|" + Ui.openScreen + "|"
        + stateFor(Ui.openScreen !== "" ? Ui.openScreen : (userScreen !== "" ? userScreen : focusScreen))
    function exclusive(s) {
        const st = stateFor(s);
        return st === "ai" || st === "launcher" || (Ui.kbd && Ui.openScreen === s && Ui.openId !== "" && (Ui.openSide !== "centre" || st === "calendar"));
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
        // the split group: every activity count, every scale, every width; the group is centred and never overlaps the sides
        const kinds = ["music", "timer", "focus", "ai", "files", "charging"];
        for (const W of [1280, 1440, 1920]) for (const k of [0.85, 1, 1.3]) for (let na = 0; na <= 6; na++) for (const conn of [false, true]) {
            const sc = x => Math.round(x * k), gap = conn ? 0 : sc(8);
            const acts = kinds.slice(0, na).map((q, i) => ({ id: q, kind: q, w: [290, 150, 150, 170, 160, 140][i] }));
            const order = splitOrder(acts);
            const Ls = [sc(260), sc(200), sc(150), sc(100), sc(60)], Rs = [sc(190), sc(170), sc(120), sc(100), sc(40)];
            const maxW = W - 2 * ((conn ? 0 : sc(12)) + gap + Math.max(Ls[4], Rs[4]));
            const sl = splitLayout(order, maxW, sc(8), sc(96), k);
            const r = layoutFor({ W: W, m: conn ? 0 : sc(12), gap: gap, connected: conn, L: Ls, R: Rs, C: sl.cw, cmin: sc(100), expand: "", ew: 0, lockL: -1, lockR: -1 });
            n++;
            const off = (r.cw - sl.cw) / 2;
            const xs = sl.items.map(it => r.cx + off + it.x), xe = sl.items.map((it, i) => xs[i] + it.w);
            const clk = sl.items.find(it => it.a.kind === "clock");
            const overlap = sl.items.some((p, i) => sl.items.some((q, j) => j > i && p.y === q.y && p.x < q.x + q.w - 0.5 && q.x < p.x + p.w - 0.5));
            const bad = order.length > 0 && (order.length > 5 || sl.items.length !== order.length || !clk || clk.y !== 0 || overlap
                || Math.abs(r.cx + r.cw / 2 - W / 2) > 1 || Math.min.apply(null, xs) < r.lx + r.lw - 0.5 || Math.max.apply(null, xe) > r.rx + 0.5
                || Math.abs(r.cx + off + clk.x + clk.w / 2 - W / 2) > 1.5);
            if (bad) return "split violation " + JSON.stringify({ W: W, k: k, na: na, conn: conn, cw: sl.cw, r: r });
        }
        return "ok " + n;
    }

    // ---- events
    signal gauged(string kind, real value)       // for the edge lights, whether or not the island shows the event
    function osd(kind, icon, text, value, ms, sub) {
        gauged(kind, value === undefined ? -1 : value);
        if (kind !== "custom" && !Settings.eventOn(kind)) return;
        // an open status panel with the slider for it already shows the change
        if ((kind === "volume" || kind === "brightness") && Ui.openId !== "" && Ui.openSide === "right"
            && (Ui.openId === "volume" || Ui.openId === "brightness" || ["v-sound", "main", "display"].indexOf(ccPage) >= 0)) return;
        const it = { kind: kind, icon: icon || "", text: text || "", sub: sub || "", value: value === undefined ? -1 : value, ms: ms || 0, screen: focusScreen };
        // one visual per change: what the user did with their hands shows in the island; what happened by itself flows out
        // of the status island (or into the island too where there is no status island)
        if (sidesShown && dropKinds.indexOf(kind) >= 0) { notice = it; if (!noticeHeld) noticeTimer.restart(); return; }
        osdItem = it;
        osdTimer.restart(); osdStale.restart();
    }
    readonly property var dropKinds: ["network", "bluetooth", "power", "theme", "focus"]
    property var notice: null            // the drop under the status island
    property bool noticeHeld: false      // the pointer is on it
    onNoticeHeldChanged: { if (noticeHeld) noticeTimer.stop(); else if (notice !== null) noticeTimer.restart(); }
    Timer { id: noticeTimer; interval: 2800; onTriggered: root.notice = null }
    function answerReady() { if (userState === "" && Settings.eventOn("notifications")) { answerShow = true; answerTimer.restart(); } }
    function dragEnter(s) { dragScreen = s; }
    function dragLeave(s) { if (dragScreen === s) dragScreen = ""; }
    function dropped(s) { dragScreen = ""; dropHold = true; dropScreen = s; dropTimer.restart(); }
    function mediaIn(s) { mediaTimer.stop(); mediaOpen = true; mediaScreen = s; }
    // pointer over the pill or one of the drops of output s: split after 60 ms, flow back 250 ms after leaving
    function splitHover(s, on) {
        if (on) { splitOutT.stop(); if (splitScreen !== s) { splitPending = s; splitInT.restart(); } }
        else { if (splitPending === s) { splitPending = ""; splitInT.stop(); } if (splitScreen === s && !splitPinned) splitOutT.restart(); }
    }
    function splitClose() { splitInT.stop(); splitOutT.stop(); splitPending = ""; splitPinned = false; splitScreen = ""; }
    Timer { id: splitInT; interval: 60; onTriggered: { if (root.splitPending !== "") { root.splitPinned = false; root.splitScreen = root.splitPending; } root.splitPending = ""; } }
    Timer { id: splitOutT; interval: 250; onTriggered: if (!root.splitPinned) root.splitScreen = "" }
    function mediaOut() { mediaTimer.restart(); }
    function copy(text) { copyProc.command = ["wl-copy", "--", text]; copyProc.running = true; }

    // ---- user actions
    function closeUser() { userState = ""; }
    // input that is not typed (voice, selection, screen region) always uses the assistant island; leaving it discards the input
    property bool switching: false
    onUserStateChanged: {
        if (userState !== "") splitClose();
        if (userState !== "ai" && !switching) AiInput.closed();
    }
    Connections { target: AiInput
        function onShow() {
            if (root.userState === "ai") return;
            root.switching = true;
            Ui.closePanels(); root.answerShow = false; root.dropHold = false; root.aiPrefill = "";
            root.userScreen = root.focusScreen; root.userState = "ai";
            root.switching = false;
        }
        function onGone() { root.switching = true; root.userState = ""; root.switching = false; } }
    function reset() {
        AiInput.closed(); splitClose();
        userState = ""; answerShow = false; dropHold = false; dragScreen = ""; mediaOpen = false;
        osdItem = null; notice = null; Notifs.clearToasts(); Suggest.dismiss();
    }
    property bool spotAssistant: false   // the merged panel was opened as the assistant, not as search
    function openLauncher(s) { spotAssistant = false; Ui.closePanels(); answerShow = false; dropHold = false; spotView = Settings.spotlightMerge && AiService.busy ? "answer" : "search"; userState = "launcher"; userScreen = s; }
    function openAi(s, text, submit) {
        Ui.closePanels(); answerShow = false; dropHold = false;
        if (Settings.spotlightMerge) {           // one centre state for search and assistant
            spotAssistant = true;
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
    function toggleAi(s) { if (userState === "ai") { userState = ""; return false; } if (Settings.spotlightMerge) { const was = userState === "launcher"; if (was) userState = ""; else openAi(s, "", false); return !was; } if (userState === "ai") { userState = ""; return false; } openAi(s, "", false); return true; }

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
