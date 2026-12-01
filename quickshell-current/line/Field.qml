import QtQuick
import Quickshell
import "../core"
import "../services"

// Everything alive about one output: the springs and the uniform values of its line, the hover intent, the panel slots and
// the events (notification wave, gauges, flow light). Windows only read from here.
Item {
    id: f
    required property var scr
    readonly property string name: scr.name
    readonly property real ow: scr.width
    readonly property real oh: scr.height
    readonly property real bt: Cfg.thickness
    readonly property real rr: 20
    readonly property real k: Cfg.motion ? Cfg.fluidity : 0
    readonly property real strip: 40                  // thickness of an edge strip window
    readonly property real hot: 6                     // hot zone depth
    readonly property real corner: 40                 // corners belong to the windows, never to the line
    readonly property real spr: 4.0 / Math.max(0.4, k)
    readonly property real dmp: 0.40 + 0.12 * (k - 1)

    // ---- geometry of the contour (matches the shader)
    readonly property real lt: ow - 2 * bt - 2 * rr
    readonly property real lr: oh - 2 * bt - 2 * rr
    readonly property real ar: Math.PI * rr / 2
    readonly property real pp: 2 * lt + 2 * lr + 4 * ar
    function sOf(edge, x) {
        switch (edge) {
        case 0: return x - bt - rr;
        case 1: return lt + ar + (x - bt - rr);
        case 2: return lt + 2 * ar + lr + (ow - bt - rr - x);
        default: return 2 * lt + lr + 3 * ar + (oh - bt - rr - x);
        }
    }
    function length(edge) { return edge === 0 || edge === 2 ? ow : oh; }
    readonly property vector4d geom: Qt.vector4d(ow, oh, bt, rr)

    // ---- swell (pointer) with inertia
    property real swS: 0
    property real swA: 0
    property real swTargetA: 0
    Behavior on swS { enabled: f.swFollow && Cfg.motion; SpringAnimation { spring: f.spr * 1.1; damping: f.dmp * 1.1; modulus: f.pp; epsilon: 0.1 } }
    Behavior on swA { enabled: Cfg.motion; SpringAnimation { spring: f.spr * 1.3; damping: f.dmp * 1.2; epsilon: 0.02 } }
    property bool swFollow: false
    property int swEdge: 0
    readonly property vector4d swellV: Qt.vector4d(swS, Math.max(0, swA), 58, swEdge)

    // ---- wave (events)
    property real waveS: 0
    property real waveA: 0
    Behavior on waveA { enabled: Cfg.motion; SpringAnimation { spring: f.spr * 1.4; damping: f.dmp * 1.2; epsilon: 0.02 } }
    readonly property vector4d waveV: Qt.vector4d(waveS, Math.max(0, waveA), 46, 0)
    property var waveDone: null
    NumberAnimation { id: wanim; target: f; property: "waveS"; easing.type: Easing.Linear
        onFinished: { f.waveA = 0; const d = f.waveDone; f.waveDone = null; if (d) d(); } }
    // a wave of the given amplitude travels clockwise at constant speed from arc position `from` to `to` (to may exceed pp)
    function sendWave(from, to, amp, done) {
        if (!Cfg.motion) { if (done) done(); return; }
        waveDone = done; waveS = from; waveA = amp;
        wanim.from = from; wanim.to = to; wanim.duration = Math.max(200, Math.abs(to - from) / 1.5);   // 1500 px/s
        wanim.restart();
        // the amplitude fades out over the last stretch, where the panel it opens takes over
        fadeT.interval = Math.max(60, wanim.duration - 260); fadeT.restart();
    }
    Timer { id: fadeT; onTriggered: f.waveA = f.waveA * 0.4 }

    // ---- gauges: fills on the line
    property var gv: [0, 0, 0, 0]            // fraction per gauge: volume (right), brightness (left), battery (bottom), timer (top)
    property real gf0: 0; property real gf1: 0; property real gf2: 0; property real gf3: 0
    property real ga0: 0; property real ga1: 0; property real ga2: 0; property real ga3: 0
    Behavior on gf0 { enabled: Cfg.motion; SpringAnimation { spring: 3; damping: 0.5; epsilon: 0.002 } }
    Behavior on gf1 { enabled: Cfg.motion; SpringAnimation { spring: 3; damping: 0.5; epsilon: 0.002 } }
    Behavior on gf2 { enabled: Cfg.motion; SpringAnimation { spring: 3; damping: 0.5; epsilon: 0.002 } }
    Behavior on gf3 { enabled: Cfg.motion; SpringAnimation { spring: 3; damping: 0.5; epsilon: 0.002 } }
    Behavior on ga0 { enabled: Cfg.motion; NumberAnimation { duration: 260 } }
    Behavior on ga1 { enabled: Cfg.motion; NumberAnimation { duration: 260 } }
    Behavior on ga2 { enabled: Cfg.motion; NumberAnimation { duration: 260 } }
    Behavior on ga3 { enabled: Cfg.motion; NumberAnimation { duration: 260 } }
    readonly property real gx0: sOf(1, oh - bt - rr)        // right edge, filled from the bottom up
    readonly property real gx1: sOf(1, bt + rr)
    readonly property vector4d gV0: Qt.vector4d(sOf(1, oh - bt - rr), sOf(1, bt + rr), gf0, ga0)
    readonly property vector4d gV1: Qt.vector4d(sOf(3, oh - bt - rr), sOf(3, bt + rr), gf1, ga1)
    readonly property vector4d gV2: Qt.vector4d(sOf(2, bt + rr), sOf(2, ow - bt - rr), gf2, ga2)
    readonly property vector4d gV3: Qt.vector4d(sOf(0, bt + rr), sOf(0, ow - bt - rr), gf3, ga3)
    function showGauge(kind, v) {
        const on = (c) => { c.restart(); };
        if (kind === "volume") { gf0 = v; ga0 = 1; gh0.restart(); }
        else if (kind === "brightness") { gf1 = v; ga1 = 1; gh1.restart(); }
        else if (kind === "battery") { gf2 = v; ga2 = 1; gh2.restart(); }
    }
    Timer { id: gh0; interval: 1600; onTriggered: f.ga0 = 0 }
    Timer { id: gh1; interval: 1600; onTriggered: f.ga1 = 0 }
    Timer { id: gh2; interval: 2400; onTriggered: f.ga2 = 0 }
    // the timer fill is shown for as long as a timer runs
    readonly property bool timerRunning: AiService.runningTimers.length > 0
    readonly property real timerFrac: {
        const l = AiService.runningTimers; if (l.length === 0) return 0;
        const t = l[0]; return Math.max(0, Math.min(1, (t.endsAt - AiService.nowSec) / Math.max(1, t.durationSec)));
    }
    onTimerRunningChanged: ga3 = timerRunning ? 1 : 0
    onTimerFracChanged: gf3 = timerFrac

    // ---- AI flow light
    property real flowA: 0
    property real flowPh: 0
    Behavior on flowA { enabled: Cfg.motion; NumberAnimation { duration: 500 } }
    NumberAnimation { target: f; property: "flowPh"; from: 0; to: 1; duration: 2600; loops: Animation.Infinite; running: f.flowA > 0.01 && Cfg.motion }
    readonly property bool thinking: AiService.busy && userKind === "ai"
    onThinkingChanged: flowA = thinking ? 1 : 0

    // ---- panels
    property alias sEdge: sEdge
    property alias sUser: sUser
    property alias sNote: sNote
    property alias sDrop: sDrop
    readonly property bool sNoteWant: sNote.want
    property bool pinned: false
    readonly property var slots: [sEdge, sUser, sNote, sDrop]
    Slot { id: sEdge; role: 0; k: f.k; animate: Cfg.motion }
    Slot { id: sUser; role: 1; k: f.k; animate: Cfg.motion }
    Slot { id: sNote; role: 2; k: f.k; animate: Cfg.motion; floating: true }
    Slot { id: sDrop; role: 3; k: f.k; animate: Cfg.motion }
    readonly property bool anyMoving: sEdge.moving || sUser.moving || sNote.moving || sDrop.moving
    // neighbouring bumps on one edge pull towards each other
    function eff(a) {
        let p = a.centre;
        if (a.dep < 1) return p;
        for (const b of slots) {
            if (b === a || b.edge !== a.edge || b.dep < 1) continue;
            const dm = b.centre - a.centre;
            p += dm * 0.10 * Math.exp(-Math.pow(dm / 300, 2)) * Math.min(a.o, b.o, 1);
        }
        return p;
    }
    function pv(a) { return Qt.vector4d(eff(a), a.hw, Math.max(0, a.dep), Math.max(0, Math.min(1, a.detach))); }
    readonly property vector4d pV0: pv(sEdge)
    readonly property vector4d pV1: pv(sUser)
    readonly property vector4d pV2: pv(sNote)
    readonly property vector4d pV3: pv(sDrop)
    function ef(a) { return a.edge + (a.floating ? 10 : 0); }
    readonly property vector4d edgesV: Qt.vector4d(ef(sEdge), ef(sUser), ef(sNote), ef(sDrop))
    function ov(a) { return a.depthWant > 1 ? Math.max(0, Math.min(1.2, a.dep / a.depthWant)) : 0; }
    readonly property vector4d openV: Qt.vector4d(ov(sEdge), ov(sUser), ov(sNote), ov(sDrop))
    // the meniscus radius where the liquid meets the edge: 18..28 px, from the Fluidity setting
    readonly property real meniscus: 18 + 10 * Math.max(0, Math.min(1, (Cfg.fluidity - 0.5) / 1.1))
    function cutOf(a) { return a.live ? Qt.vector4d(a.rect.x, a.rect.y, a.rect.x + a.rect.width, a.rect.y + a.rect.height) : Qt.vector4d(0, 0, 0, 0); }
    readonly property vector4d cutV0: cutOf(sEdge)
    readonly property vector4d cutV1: cutOf(sUser)
    readonly property vector4d cutV2: cutOf(sNote)
    readonly property vector4d cutV3: cutOf(sDrop)
    property real vis: 1
    readonly property vector4d fxV: Qt.vector4d(flowA, flowPh, meniscus, vis)

    // rectangle (screen px) of a surface that holds a bump, with room for shoulders, pulls and the shadow
    function rectFor(edge, centre, len, depth) {
        const mx = 120, d = depth + bt + 34;
        let r;
        if (edge === 0) r = Qt.rect(centre - len / 2 - mx, 0, len + 2 * mx, d);
        else if (edge === 2) r = Qt.rect(centre - len / 2 - mx, oh - d, len + 2 * mx, d);
        else if (edge === 3) r = Qt.rect(0, centre - len / 2 - mx, d, len + 2 * mx);
        else r = Qt.rect(ow - d, centre - len / 2 - mx, d, len + 2 * mx);
        const x0 = Math.max(0, r.x), y0 = Math.max(0, r.y), x1 = Math.min(ow, r.x + r.width), y1 = Math.min(oh, r.y + r.height);
        return Qt.rect(Math.round(x0), Math.round(y0), Math.round(x1 - x0), Math.round(y1 - y0));
    }
    // open a slot: the surface is sized first, the strips step aside, and only then does the bump rise
    function openSlot(sl, kind, edge, centre, len, depth, depthMax) {
        sl.kind = kind; sl.edge = edge;
        const m = 120;
        const lo = (edge === 0 || edge === 2 ? 0 : 0) + m, hi = length(edge) - m;
        sl.centre = Math.max(len / 2 + 40, Math.min(length(edge) - len / 2 - 40, centre));
        sl.len = len; sl.depthMax = depthMax || depth; sl.depthWant = depth;
        sl.rect = rectFor(edge, sl.centre, len, sl.depthMax);
        sl.settle.stop(); sl.phase = 0; sl.mapped = true;
        sl.pendingOpen = true;
        sl.rise.restart();
    }
    function closeSlot(sl) { sl.rise.stop(); sl.pendingOpen = false; sl.phase = 0; sl.want = false; if (sl.live && !sl.shown) sl.settle.restart(); }

    // ---- hover intent
    property int hoverEdge: -1
    property real hoverX: 0
    property bool overPanel: false
    property int dragging: 0
    property int kbdSlot: -1                 // index in slots that holds the keyboard, -1 none
    property string userKind: ""             // "" | ai | settings
    property bool editing: false
    function shared(e) {
        const g = scr;
        for (const o of Quickshell.screens) {
            if (o.name === g.name) continue;
            if (e === 0 && Math.abs(o.y + o.height - g.y) < 2 && o.x < g.x + g.width && o.x + o.width > g.x) return true;
            if (e === 2 && Math.abs(o.y - (g.y + g.height)) < 2 && o.x < g.x + g.width && o.x + o.width > g.x) return true;
            if (e === 3 && Math.abs(o.x + o.width - g.x) < 2 && o.y < g.y + g.height && o.y + o.height > g.y) return true;
            if (e === 1 && Math.abs(o.x - (g.x + g.width)) < 2 && o.y < g.y + g.height && o.y + o.height > g.y) return true;
        }
        return false;
    }
    function purposeOf(e) { return Cfg.edges[Cfg.edgeNames[e]]; }
    function hotMove(e, x, depth, forced) {
        if (Cur.noHover && forced !== true) return;
        hoverEdge = e; hoverX = x;
        closeT.stop();
        // swell follows the pointer on the edge (on a shared border only after half the dwell)
        swEdge = e;
        swTargetA = Cfg.swell * (0.5 + 0.5 * (1 - Math.min(1, depth / hot)));
        if (!swFollow) { swFollow = false; swS = sOf(e, x); }
        swS = sOf(e, x); swFollow = true; swA = swTargetA;
        if (purposeOf(e) === "none" || userKind !== "" || dragging > 0 || kbdSlot >= 0) return;
        if (sEdge.want && sEdge.edge === e) return;
        if (sEdge.dep > 1 && sEdge.edge !== e && pinned) return;
        intentT.edgePending = e;
        intentT.interval = shared(e) ? Math.max(120, Cfg.delay) : Cfg.delay;
        if (!intentT.running) intentT.restart();
    }
    function hotLeave(e, forced) {
        if (Cur.noHover && forced !== true) return;
        if (hoverEdge === e) hoverEdge = -1;
        swA = 0; swFollow = false;
        intentT.stop();
        if (sEdge.want && !pinned) closeT.restart();
    }
    Timer { id: intentT; property int edgePending: -1
        onTriggered: {
            const e = edgePending, p = f.purposeOf(e);
            if (f.hoverEdge !== e || p === "none") return;
            f.openEdge(e, p, f.hoverX);
        } }
    Timer { id: closeT; interval: Cfg.closeDelay
        onTriggered: { if (f.overPanel || f.hoverEdge >= 0 || f.dragging > 0 || f.kbdSlot === 0 || f.pinned) return; f.closeSlot(sEdge); } }
    property bool noteHover: false
    function panelHover(on, idx) {
        if (idx === 2) { noteHover = on; return; }
        if (idx !== 0) return;
        overPanel = on; if (on) closeT.stop(); else if (sEdge.want && !pinned) closeT.restart();
    }
    function pinEdge(e, purpose) { pinned = true; const z = sizeOf(purpose, e); openSlot(sEdge, purpose, e, length(e) / 2, z.len, z.dep); }
    // ---- user panels: assistant (also the launcher) and settings
    function openUser(kind, prompt, submit) {
        closeSlot(sEdge); pinned = false; kbdSlot = -1;
        userKind = kind;
        if (kind === "ai") {
            AiService.pendingPrompt = prompt; AiService.pendingSubmit = submit === true;
            const len = Math.min(ow - 80, 720);
            sendWave(sOf(2, ow * 0.8), sOf(2, ow / 2), 6, null);
            openSlot(sUser, "ai", 2, ow / 2, len, 74, Math.min(oh - 160, 660));
            kbdT.restart();
        } else {
            const len = Math.min(oh - 100, 620);
            openSlot(sUser, "settings", 1, oh / 2, len, Math.min(ow - 120, 500), Math.min(ow - 120, 500));
        }
    }
    Timer { id: kbdT; interval: 260; onTriggered: if (f.userKind === "ai") f.kbdSlot = 1 }
    function grab(idx) { kbdSlot = idx; }
    function release() { kbdSlot = -1; }
    onUserKindChanged: kbdSlot = -1
    // sizes of the edge panels (length along the edge, depth)
    function sizeOf(purpose, e) {
        const along = e === 0 || e === 2 ? ow : oh;
        switch (purpose) {
        case "workspaces": return { len: Math.min(along - 120, 360), dep: 270 };
        case "sound": return { len: Math.min(along - 120, 470), dep: 330 };
        case "time": return { len: Math.min(along - 120, 620), dep: 400 };
        case "apps": return { len: Math.min(along - 120, 620), dep: 150 };
        }
        return { len: 300, dep: 150 };
    }
    function openEdge(e, purpose, x) {
        if (sEdge.want && sEdge.edge === e && sEdge.kind === purpose) return;
        const z = sizeOf(purpose, e);
        if (sEdge.want || sEdge.dep > 1) { closeSlot(sEdge); reopen.args = [e, purpose, x]; reopen.restart(); return; }
        openSlot(sEdge, purpose, e, x, z.len, z.dep);
    }
    Timer { id: reopen; property var args: []; interval: 180; onTriggered: if (!sEdge.want && sEdge.dep < 2) f.openEdge(args[0], args[1], args[2]); else restart() }
    function dismiss() {
        userKind = ""; kbdSlot = -1; editing = false; pinned = false;
        closeSlot(sUser); closeSlot(sEdge); closeSlot(sDrop);
    }
    // ---- events on this output
    readonly property bool isFocus: name === Cur.focusName
    property bool notePending: false
    readonly property real noteLen: Math.min(ow - 120, 400)
    readonly property real noteCentre: ow - noteLen / 2 - 90
    function startNote() {
        if (!isFocus || Notifs.head === null || sNote.want || notePending) return;
        notePending = true;
        sendWave(sOf(3, oh * 0.62), sOf(0, noteCentre) + pp, 8, () => {
            f.notePending = false;
            if (Notifs.head !== null) f.openSlot(sNote, "note", 0, f.noteCentre, f.noteLen, 112);
        });
    }
    Connections { target: Notifs; function onHeadChanged() { if (Notifs.head !== null) f.startNote(); } }
    Connections { target: Bus
        function onGauge(kind, v) { if (f.isFocus) f.showGauge(kind, v); }
        function onNotification(item) { f.startNote(); } }
    Timer { id: noteT; interval: Notifs.head ? (Notifs.head.urgent ? 9000 : Notifs.head.secs * 1000) : 5000
        running: sNote.want && !f.noteHover && Notifs.head !== null && f.isFocus
        onTriggered: { Notifs.next(); if (Notifs.head === null) f.closeSlot(f.sNote); } }
    Connections { target: Notifs; function onQueueChanged() { if (Notifs.queue.length === 0 && f.sNote.want) f.closeSlot(f.sNote); } }
    // a timer that rings floats in like a notification
    property int ringN: 0
    Connections { target: AiService; function onRingingChanged() { if (AiService.ringing.length > f.ringN && f.isFocus) { const t = AiService.ringing[AiService.ringing.length - 1]; Notifs.push("Timer", t.label !== "" ? t.label : "Timer", "Time is up"); } f.ringN = AiService.ringing.length; } }
    // test only: freeze a slot in a given pose (o = openness, det = detached) for pictures
    function pose(e, kind, centre, o, det, len, dep) {
        const sl = kind === "note" ? sNote : sEdge;
        pinned = true;
        if (kind === "note") userKind = ""; 
        openSlot(sl, kind, e, centre, len, dep);
        poseT.sl = sl; poseT.o = o; poseT.det = det; poseT.restart();
    }
    Timer { id: poseT; property var sl: null; property real o: 1; property real det: 0; interval: 500
        onTriggered: { sl.animate = false; sl.dep = sl.depthWant * o; sl.hw = sl.len / 2 * Math.min(1, 0.35 + o); sl.detach = det; } }
    function bead(e, x) { swEdge = e; swFollow = false; swS = sOf(e, x); swA = Cfg.swell; }
    function openDrop() { if (userKind !== "" || sDrop.want) return; openSlot(sDrop, "drop", 2, ow * 0.5, 460, 130); dropT.restart(); }
    Timer { id: dropT; interval: 6000; onTriggered: if (!f.noteHover && f.dropHold) { f.dropHold = false; f.closeSlot(f.sDrop); } else if (f.sDrop.want) restart() }
    property bool dropHold: true
    Component.onCompleted: Cur.register(f)
    Component.onDestruction: Cur.unregister(f)
}
