pragma Singleton
import QtQuick
import Quickshell
import "../services"
import "."

// Registry of the per-output fields and the user level actions (what the IPC commands and the keys do).
Singleton {
    id: root
    readonly property bool noHover: Quickshell.env("MODEX_TEST_NOHOVER") === "1"   // tests: the real pointer must not interfere
    property var fields: []
    property var swapMap: ({})
    property var rec: null
    function tick(k) {
        swapMap[k] = (swapMap[k] || 0) + 1; swaps++;
        if (rec) { if (!rec[k]) rec[k] = []; rec[k].push(Date.now()); }
    }
    function recStart() { rec = ({}); return "recording"; }
    // frame times of the busiest surface: median, p95 and frames slower than twice the refresh interval
    function recStop() {
        const r = rec; rec = null; let best = null;
        for (const k in r) if (!best || r[k].length > r[best].length) best = k;
        if (!best || r[best].length < 4) return "frames=" + (best ? r[best].length : 0);
        const t = r[best], d = [];
        for (let i = 1; i < t.length; i++) d.push(t[i] - t[i - 1]);
        const a = d.slice().sort((x, y) => x - y), q = f => a[Math.min(a.length - 1, Math.floor(a.length * f))];
        const refresh = q(0.1);
        return best + " frames=" + t.length + " median=" + q(0.5) + "ms p95=" + q(0.95) + "ms max=" + a[a.length - 1] + "ms refresh~" + refresh + "ms over2x=" + a.filter(x => x > 2 * refresh).length;
    }
    property int swaps: 0                 // frames presented by any surface (test: zero at rest)
    function register(f) { fields = fields.concat([f]); }
    function unregister(f) { fields = fields.filter(x => x !== f); }
    readonly property string focusName: {
        for (const f of fields) if (f.name === Niri.focusedOutput) return f.name;
        return fields.length ? fields[0].name : "";
    }
    function focusField() { for (const f of fields) if (f.name === focusName) return f; return fields.length ? fields[0] : null; }
    function fieldOf(n) { for (const f of fields) if (f.name === n) return f; return null; }
    readonly property bool kbdHeld: { for (const f of fields) if (f.kbdSlot >= 0) return true; return false; }

    function dismiss() { AiInput.closed(); for (const f of fields) f.dismiss(); }
    // input that is not typed (voice, selection, screen region) uses the assistant panel; leaving it discards the input
    property bool switching: false
    Connections { target: AiInput
        function onShow() {
            const f = root.focusField(); if (!f || root.fields.some(o => o.userKind === "ai")) return;
            root.switching = true;
            for (const o of root.fields) if (o !== f) o.dismiss();
            f.openUser("ai", "", false);
            root.switching = false;
        }
        function onGone() { root.switching = true; for (const f of root.fields) f.dismiss(); root.switching = false; } }
    function toggleUser(kind, prompt, submit) {
        const f = focusField(); if (!f) return "no output";
        if (f.userKind === kind && prompt === "") { f.dismiss(); return kind + "=closed"; }
        for (const o of fields) if (o !== f) o.dismiss();
        f.openUser(kind, prompt || "", submit === true);
        return kind + "=open";
    }
    function toggleEdge(purpose) {
        const f = focusField(); if (!f) return "no output";
        const names = Cfg.edgeNames;
        let e = names.findIndex(n => Cfg.edges[n] === purpose);
        if (e < 0) {
            const defEdges = { workspaces: 3, sound: 1, system: 1, time: 0, media: 0, themes: 0, apps: 2, clipboard: 2, notes: 2 };
            e = Object.prototype.hasOwnProperty.call(defEdges, purpose) ? defEdges[purpose] : 2;
        }
        if (f.sEdge.want && f.sEdge.kind === purpose && f.pinned) { f.dismiss(); return purpose + "=closed"; }
        f.dismiss();
        f.pinEdge(e, purpose);
        return purpose + "=open";
    }
    function setEditing(on) { for (const f of fields) f.editing = on; }
    function describe() {
        const f = focusField(); if (!f) return "none||0";
        const st = f.userKind !== "" ? f.userKind : (AiService.attention ? "confirm" : f.sNoteWant ? "notification" : f.sEdge.want ? f.sEdge.kind : "idle");
        return st + "|" + f.name + "|" + (kbdHeld ? "1" : "0");
    }
}
