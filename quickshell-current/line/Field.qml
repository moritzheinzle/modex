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
    readonly property real topBt: Cfg.topReserve
    readonly property real rr: 18
    readonly property bool clean: Cfg.mode === "clean"
    property real statusLeftW: 96
    property real statusCentreW: 88
    property real statusRightW: 132
    property real statusNotchH: 26
    readonly property real k: Cfg.motion ? Cfg.fluidity : 0
    readonly property real strip: Math.max(56, (Cfg.statusStyle === "notches" ? Math.max(topBt, bt + statusNotchH - 2) : topBt) + 42)
    readonly property real hot: 0
    readonly property real corner: 0
    readonly property real panelCorner: 40            // corner guard ONLY for triggering forced edge panels
    readonly property real spr: clean ? (6.4 / Math.max(0.55, k)) : (4.0 / Math.max(0.55, k))
    readonly property real dmp: clean ? 0.88 : Math.max(0.24, Math.min(0.55, 0.34 / Math.max(0.6, k)))
    readonly property real closeDmp: clean ? 0.90 : 0.48

    // ---- geometry of the contour (matches the shader)
    readonly property real lt: Math.max(0, ow - 2 * bt - 2 * rr)
    readonly property real lr: Math.max(0, oh - topBt - bt - 2 * rr)
    readonly property real ar: Math.PI * rr / 2
    readonly property real pp: Math.max(1, 2 * lt + 2 * lr + 4 * ar)
    function sOf(edge, x) {
        switch (edge) {
        case 0: return x - bt - rr;
        case 1: return lt + ar + (x - topBt - rr);
        case 2: return lt + 2 * ar + lr + (ow - bt - rr - x);
        default: return 2 * lt + lr + 3 * ar + (oh - bt - rr - x);
        }
    }
    function length(edge) { return edge === 0 || edge === 2 ? ow : oh; }
    readonly property vector4d geom: Qt.vector4d(ow, oh, bt, rr)

    // ---- moveable liquid drop (active in Liquid Drop mode only)
    property real swS: 0
    property real swTargetS: 0
    property real swA: 0
    property bool swFollow: false
    property int swEdge: 0
    Behavior on swS { enabled: f.swFollow && Cfg.motion; SpringAnimation { spring: f.spr * 1.3; damping: f.closeDmp * 0.9; modulus: f.pp; epsilon: 0.1 } }
    Behavior on swA { enabled: Cfg.motion; SpringAnimation { spring: f.spr * 1.4; damping: f.swA > 0 ? f.dmp * 1.15 : f.closeDmp; epsilon: 0.02 } }
    readonly property real swLag: {
        if (f.clean || f.swA <= 0.15) return 0;
        let d = f.swTargetS - f.swS;
        d -= f.pp * Math.floor(d / f.pp + 0.5);
        return Math.max(-140, Math.min(140, d));
    }
    readonly property vector4d swellV: f.clean ? Qt.vector4d(0, 0, 0, 0) : Qt.vector4d(swS, Math.max(0, swA), swLag, swEdge)
    function moveDrop(e, x) {
        if (clean || Cur.noHover) return;
        const targetS = sOf(e, x);
        let ds = targetS - swS;
        ds -= pp * Math.floor(ds / pp + 0.5);
        if (!swFollow || (swEdge !== e && Math.abs(ds) > 160)) { swFollow = false; swS = targetS; }
        swEdge = e; swTargetS = targetS; swS = targetS; swFollow = true;
        swA = Math.max(8, Cfg.swell * 1.35);
    }
    function leaveDrop(e) {
        if (swEdge === e) { swA = 0; swFollow = false; }
    }

    // ---- wave (events)
    property real waveS: 0
    property real waveA: 0
    Behavior on waveA { enabled: Cfg.motion; SpringAnimation { spring: f.spr * 1.4; damping: f.closeDmp; epsilon: 0.02 } }
    readonly property vector4d waveV: Qt.vector4d(waveS, Math.max(0, waveA), 46, 0)
    property var waveDone: null
    NumberAnimation { id: wanim; target: f; property: "waveS"; easing.type: Easing.Linear
        onFinished: { f.waveA = 0; const d = f.waveDone; f.waveDone = null; if (d) d(); } }
    // a wave of the given amplitude travels clockwise at constant speed from arc position `from` to `to` (to may exceed pp)
    function sendWave(from, to, amp, done) {
        if (waveDone) { const prev = waveDone; waveDone = null; prev(); }
        if (!Cfg.motion) { if (done) done(); return; }
        fadeT.stop();
        waveDone = done || null; waveS = from; waveA = amp;
        wanim.from = from; wanim.to = to; wanim.duration = Math.max(200, Math.abs(to - from) / 1.5);   // 1500 px/s
        wanim.restart();
        // the amplitude fades out over the last stretch, where the panel it opens takes over
        fadeT.interval = Math.max(60, wanim.duration - 260); fadeT.restart();
    }
    Timer { id: fadeT; onTriggered: f.waveA = f.waveA * 0.4 }

    // ---- gauges: fills on the line (volume right, brightness left, battery bottom, timer top)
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
    readonly property vector4d gV0: Qt.vector4d(sOf(1, oh - bt - rr), sOf(1, topBt + rr), gf0, ga0)
    readonly property vector4d gV1: Qt.vector4d(sOf(3, oh - bt - rr), sOf(3, topBt + rr), gf1, ga1)
    readonly property vector4d gV2: Qt.vector4d(sOf(2, bt + rr), sOf(2, ow - bt - rr), gf2, ga2)
    readonly property vector4d gV3: Qt.vector4d(sOf(0, bt + rr), sOf(0, ow - bt - rr), gf3, ga3)
    function showGauge(kind, v) {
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
    property alias sEdge: slotEdge
    property alias sUser: slotUser
    property alias sNote: slotNote
    property alias sDrop: slotDrop
    readonly property bool sNoteWant: slotNote.want
    property bool pinned: false
    readonly property var slots: [slotEdge, slotUser, slotNote, slotDrop]
    Slot { id: slotEdge; role: 0; k: f.k; spr: f.spr; dmp: f.dmp; closeDmp: f.closeDmp; animate: Cfg.motion }
    Slot { id: slotUser; role: 1; k: f.k; spr: f.spr; dmp: f.dmp; closeDmp: f.closeDmp; animate: Cfg.motion }
    Slot { id: slotNote; role: 2; k: f.k; spr: f.spr; dmp: f.dmp; closeDmp: f.closeDmp; animate: Cfg.motion; floating: false }
    Slot { id: slotDrop; role: 3; k: f.k; spr: f.spr; dmp: f.dmp; closeDmp: f.closeDmp; animate: Cfg.motion }
    readonly property bool anyMoving: slotEdge.moving || slotUser.moving || slotNote.moving || slotDrop.moving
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
    readonly property vector4d pV0: pv(slotEdge)
    readonly property vector4d pV1: pv(slotUser)
    readonly property vector4d pV2: pv(slotNote)
    readonly property vector4d pV3: pv(slotDrop)
    function ef(a) { return a.edge + (a.floating ? 10 : 0); }
    readonly property vector4d edgesV: Qt.vector4d(ef(slotEdge), ef(slotUser), ef(slotNote), ef(slotDrop))
    function ov(a) { return a.depthWant > 1 ? Math.max(0, Math.min(1.2, a.dep / a.depthWant)) : 0; }
    readonly property vector4d openV: Qt.vector4d(ov(slotEdge), ov(slotUser), ov(slotNote), ov(slotDrop))
    // the meniscus radius where the liquid meets the edge: 14 px in clean mode, 34 px in liquid mode
    readonly property real meniscus: clean ? 14 : 34
    function cutOf(a) { return a.live ? Qt.vector4d(a.rect.x, a.rect.y, a.rect.x + a.rect.width, a.rect.y + a.rect.height) : Qt.vector4d(0, 0, 0, 0); }
    readonly property vector4d cutV0: cutOf(slotEdge)
    readonly property vector4d cutV1: cutOf(slotUser)
    readonly property vector4d cutV2: cutOf(slotNote)
    readonly property vector4d cutV3: cutOf(slotDrop)
    property real vis: 1
    readonly property vector4d fxV: Qt.vector4d(flowA, flowPh, meniscus, vis)
    function notchSuppress(cx, hw) {
        if (Cfg.statusStyle !== "notches") return 0;
        let sup = 0;
        for (const sl of slots) {
            if (sl.edge !== 0 || sl.dep < 0.5) continue;
            const open = sl.depthWant > 1 ? Math.max(0, Math.min(1, sl.dep / sl.depthWant)) : 0;
            const panelHalf = Math.max(sl.hw, sl.len * 0.5 * Math.min(1, open * 1.4));
            const dist = Math.abs(cx - eff(sl));
            const reach = hw + panelHalf + meniscus + 20;
            if (dist < reach) {
                const prox = Math.min(1, (reach - dist) / Math.max(24, meniscus + 20));
                sup = Math.max(sup, Math.min(1, open * 1.6) * prox);
            }
        }
        return sup;
    }
    readonly property real statusEdgeM: Cfg.statusStyle === "bezel" ? 14 : 36
    readonly property vector4d topBarV: Qt.vector4d(topBt, Cfg.statusStyle === "notches" ? 1 : 0, statusNotchH, clean ? 0 : 1)
    readonly property vector4d nLV: Qt.vector4d(statusEdgeM + statusLeftW * 0.5, statusLeftW * 0.5, statusNotchH, notchSuppress(statusEdgeM + statusLeftW * 0.5, statusLeftW * 0.5))
    readonly property vector4d nCV: Qt.vector4d(ow * 0.5, statusCentreW * 0.5, statusNotchH, notchSuppress(ow * 0.5, statusCentreW * 0.5))
    readonly property vector4d nRV: Qt.vector4d(ow - statusEdgeM - statusRightW * 0.5, statusRightW * 0.5, statusNotchH, notchSuppress(ow - statusEdgeM - statusRightW * 0.5, statusRightW * 0.5))

    // rectangle (screen px) of a surface that holds a bump, with room for shoulders, pulls, overshoot and shadow
    function rectFor(edge, centre, len, depth, floating) {
        const mx = Math.max(160, Math.ceil(meniscus * 2.8 + len * 0.08 + 56));
        const baseB = edge === 0 ? Math.max(bt, topBt, Cfg.statusStyle === "notches" ? (bt + statusNotchH - 2) : 0) : bt;
        const d = Math.ceil(baseB + depth * 1.28 + (floating ? 12 : 0) + 34);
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
        const clampedLen = Math.min(len, Math.max(80, length(edge) - 80));
        sl.animate = Cfg.motion;
        sl.kind = kind; sl.edge = edge;
        sl.centre = Math.max(clampedLen / 2 + 40, Math.min(length(edge) - clampedLen / 2 - 40, centre));
        sl.len = clampedLen; sl.depthMax = depthMax || depth; sl.depthWant = depth;
        sl.rect = rectFor(edge, sl.centre, clampedLen, sl.depthMax, sl.floating);
        sl.settle.stop(); sl.phase = 0; sl.mapped = true;
        sl.pendingOpen = true;
        sl.rise.restart();
        if (!clean && Cfg.motion && kind !== "note" && kind !== "ai") {
            const cs = sOf(edge, sl.centre);
            sendWave(cs, cs + 340, 4.5, null);
        }
    }
    function closeSlot(sl) {
        sl.rise.stop(); sl.pendingOpen = false; sl.phase = 0; sl.want = false;
        if (kbdSlot === sl.role) kbdSlot = -1;
        if ((sl.live || sl.mapped) && !sl.shown) sl.settle.restart();
    }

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
    property string hoverSrc: ""
    function purposeOf(e, x) {
        const cfgP = Cfg.edges[Cfg.edgeNames[e]];
        if (cfgP === "none") return "none";
        if (e === 0) {
            if (x !== undefined) {
                if (x < 0.25 * ow) return "workspaces";
                if (x > 0.75 * ow) return "sound";
                return "time";
            }
            return cfgP || "time";
        }
        if (e === 2) {
            if (x !== undefined) {
                if (x < 0.25 * ow) return "notes";
                if (x > 0.75 * ow) return "clipboard";
                return "apps";
            }
            return cfgP || "apps";
        }
        if (e === 3) return "workspaces";
        if (e === 1) return "sound";
        return cfgP || "none";
    }
    function hotMove(e, x, depth, forced, src) {
        if (forced !== true) return;
        hoverEdge = e; hoverX = x;
        hoverSrc = src || ("e" + e);
        closeT.stop();
        swA = 0;
        const p = purposeOf(e, x);
        if (p === "none" || userKind !== "" || dragging > 0 || kbdSlot >= 0) return;
        if (slotEdge.want && slotEdge.edge === e && slotEdge.kind === p) return;
        if (slotEdge.dep > 1 && pinned) return;
        intentT.edgePending = e;
        intentT.forcedPending = true;
        intentT.interval = shared(e) ? Math.max(120, Cfg.delay) : Cfg.delay;
        if (!intentT.running) intentT.restart();
    }
    function hotLeave(e, forced, src) {
        if (Cur.noHover && forced !== true) return;
        if (src !== undefined && hoverSrc !== src) return;
        if (hoverEdge === e) hoverEdge = -1;
        if (hoverEdge < 0) {
            hoverSrc = "";
            swA = 0;
            intentT.stop();
            reopen.stop();
            if (slotEdge.want && !pinned) closeT.restart();
        }
    }
    Timer { id: intentT; property int edgePending: -1; property bool forcedPending: false
        onTriggered: {
            const e = edgePending, x = f.hoverX, p = f.purposeOf(e, x);
            if (f.hoverEdge !== e || p === "none") return;
            if (!forcedPending && (x < f.panelCorner || x > f.length(e) - f.panelCorner)) return;
            f.openEdge(e, p, x);
        } }
    Timer { id: closeT; interval: Cfg.closeDelay
        onTriggered: { if (f.overPanel || f.hoverEdge >= 0 || f.dragging > 0 || f.kbdSlot === 0 || f.pinned) return; f.closeSlot(f.sEdge); } }
    property bool noteHover: false
    property bool dropHover: false
    function panelHover(on, idx) {
        if (idx === 2) { noteHover = on; return; }
        if (idx === 3) { dropHover = on; return; }
        if (idx !== 0) return;
        overPanel = on; if (on) closeT.stop(); else if (sEdge.want && !pinned) closeT.restart();
    }
    function pinEdge(e, purpose) {
        reopen.stop(); intentT.stop(); closeT.stop();
        pinned = true;
        const z = sizeOf(purpose, e);
        openSlot(sEdge, purpose, e, length(e) / 2, z.len, z.dep);
    }
    // ---- user panels: assistant (also the launcher) and settings
    function openUser(kind, prompt, submit) {
        reopen.stop(); intentT.stop(); closeT.stop(); kbdT.stop();
        closeSlot(sEdge); pinned = false; kbdSlot = -1;
        userKind = kind;
        if (kind === "ai") {
            AiService.pendingPrompt = prompt; AiService.pendingSubmit = submit === true;
            const len = Math.min(ow - 80, 720);
            if (!clean) sendWave(sOf(2, ow * 0.8), sOf(2, ow / 2), 6, null);
            openSlot(slotUser, "ai", 2, ow / 2, len, 74, Math.min(oh - 160, 660));
            kbdT.restart();
        } else {
            const len = Math.min(oh - 100, 620);
            openSlot(slotUser, "settings", 1, oh / 2, len, Math.min(ow - 120, 500), Math.min(ow - 120, 500));
        }
    }
    Timer { id: kbdT; interval: 260; onTriggered: if (f.userKind === "ai") f.kbdSlot = 1 }
    function grab(idx) { kbdSlot = idx; }
    function release() { kbdSlot = -1; }
    property string lastKind: ""
    onUserKindChanged: { kbdSlot = -1; if (lastKind === "ai" && userKind !== "ai" && !Cur.switching) AiInput.closed(); lastKind = userKind; }
    // sizes of the edge panels (length along the edge, depth)
    function sizeOf(purpose, e) {
        const along = e === 0 || e === 2 ? ow : oh;
        switch (purpose) {
        case "workspaces": return { len: Math.min(along - 120, 360), dep: 270 };
        case "sound": return { len: Math.min(along - 120, 470), dep: 330 };
        case "time": return { len: Math.min(along - 120, 620), dep: 400 };
        case "apps": return { len: Math.min(along - 120, 620), dep: 150 };
        case "media": return { len: Math.min(along - 120, 420), dep: 170 };
        case "clipboard": return { len: Math.min(along - 120, 420), dep: 300 };
        case "system": return { len: Math.min(along - 120, 420), dep: 300 };
        case "notes": return { len: Math.min(along - 120, 420), dep: 300 };
        case "themes": return { len: Math.min(along - 120, 480), dep: 380 };
        }
        return { len: 300, dep: 150 };
    }
    function openEdge(e, purpose, x) {
        if (sEdge.want && sEdge.edge === e && sEdge.kind === purpose) return;
        const z = sizeOf(purpose, e);
        if (sEdge.want || sEdge.dep > 1) { closeSlot(sEdge); reopen.args = [e, purpose, x]; reopen.restart(); return; }
        openSlot(sEdge, purpose, e, x, z.len, z.dep);
    }
    Timer { id: reopen; property var args: []; interval: 180
        onTriggered: {
            if (args.length < 3 || f.hoverEdge !== args[0] || f.userKind !== "" || f.pinned || f.dragging > 0 || f.kbdSlot >= 0) return;
            const e = args[0], x = f.hoverX;
            if (x < f.panelCorner || x > f.length(e) - f.panelCorner) return;
            const p = f.purposeOf(e, x);
            if (p === "none") return;
            if (!f.sEdge.want && f.sEdge.dep < 2) f.openEdge(e, p, x);
            else restart();
        } }
    function dismiss() {
        reopen.stop(); intentT.stop(); closeT.stop(); kbdT.stop(); dropT.stop();
        userKind = ""; kbdSlot = -1; editing = false; pinned = false; dropHold = true;
        closeSlot(sUser); closeSlot(sEdge); closeSlot(sDrop);
    }
    // ---- events on this output
    readonly property bool isFocus: name === Cur.focusName
    property bool notePending: false
    readonly property real noteLen: Math.min(ow - 120, 400)
    readonly property real noteCentre: ow - noteLen / 2 - 90
    function startNote() {
        if (!isFocus || Notifs.head === null || slotNote.want || notePending) return;
        notePending = true;
        sendWave(sOf(3, oh * 0.62), sOf(0, noteCentre) + pp, clean ? 3.5 : 8, () => {
            f.notePending = false;
            if (Notifs.head !== null) f.openSlot(slotNote, "note", 0, f.noteCentre, f.noteLen, 112);
        });
    }
    Connections { target: Notifs; function onHeadChanged() { if (Notifs.head !== null) f.startNote(); } }
    Connections { target: Bus
        function onGauge(kind, v) { if (f.isFocus) f.showGauge(kind, v); }
        function onNotification(item) { f.startNote(); } }
    Timer { id: noteT; interval: Math.max(1000, Notifs.head ? (Notifs.head.urgent ? 9000 : Notifs.head.secs * 1000) : 5000)
        running: slotNote.want && !f.noteHover && Notifs.head !== null && f.isFocus
        onTriggered: { Notifs.next(); if (Notifs.head === null) f.closeSlot(f.sNote); } }
    Connections { target: Notifs; function onQueueChanged() { if (Notifs.queue.length === 0 && f.sNote.want) f.closeSlot(f.sNote); } }
    // a timer that rings floats in like a notification
    property int ringN: 0
    Connections { target: AiService; function onRingingChanged() { if (AiService.ringing.length > f.ringN && f.isFocus) { const t = AiService.ringing[AiService.ringing.length - 1]; Notifs.push("Timer", t.label !== "" ? t.label : "Timer", "Time is up"); } f.ringN = AiService.ringing.length; } }
    // test only: freeze a slot in a given pose (o = openness, det = detached) for pictures
    function pose(e, kind, centre, o, det, len, dep) {
        const sl = kind === "note" ? slotNote : slotEdge;
        pinned = true;
        if (kind === "note") userKind = "";
        openSlot(sl, kind, e, centre, len, dep);
        poseT.sl = sl; poseT.o = o; poseT.det = det; poseT.restart();
    }
    Timer { id: poseT; property var sl: null; property real o: 1; property real det: 0; interval: 500
        onTriggered: { sl.animate = false; sl.dep = sl.depthWant * o; sl.hw = sl.len / 2 * Math.min(1, 0.35 + o); sl.detach = det; } }
    function bead(e, x) { swS = sOf(e, x); swA = 0; }
    function openDrop() { if (userKind !== "" || sDrop.want) return; dropHold = true; openSlot(sDrop, "drop", 2, ow * 0.5, 460, 130); dropT.restart(); }
    Timer { id: dropT; interval: 6000; onTriggered: if (!f.dropHover && !f.noteHover && f.dropHold) { f.dropHold = false; f.closeSlot(f.sDrop); } else if (f.sDrop.want) restart() }
    property bool dropHold: true
    Component.onCompleted: {
        Cur.register(f);
        ga3 = timerRunning ? 1 : 0;
        gf3 = timerFrac;
    }
    Component.onDestruction: Cur.unregister(f)
}
