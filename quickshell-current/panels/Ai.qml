import QtQuick
import Quickshell
import "../core"
import "../services"
import "../ui"

// Mod+Space: the line gathers at the bottom centre into one field. Typing searches apps, windows, settings and sums;
// Enter opens a clear match, otherwise asks; Tab or Ctrl+Enter always ask; a leading ? always asks.
// The answer (text, widgets, the confirm card) rises out of the field.
Item {
    id: p
    property var field; property var slot; property int idx
    property string view: "search"
    property string note: ""
    readonly property string raw: fld.text.trim()
    readonly property bool prefixAsk: raw.charAt(0) === "?"
    readonly property string query: prefixAsk ? raw.substring(1).trim() : raw
    property int cur: 0
    property bool navigated: false
    readonly property int rowH: 36

    function calc(src) {
        const s = src.replace(/×/g, "*").replace(/÷/g, "/");
        if (!/^[0-9+\-*\/%^().\s]+$/.test(s) || !/[0-9]/.test(s) || !/[+\-*\/%^(]/.test(s.trim().replace(/^-/, ""))) return null;
        let i = 0;
        const ws = () => { while (s[i] === " ") i++; };
        function num() { ws(); const m = /^(\d+\.?\d*|\.\d+)/.exec(s.substring(i)); if (!m) return NaN; i += m[0].length; return parseFloat(m[0]); }
        function prim() { ws(); if (s[i] === "(") { i++; const v = expr(); ws(); if (s[i] !== ")") return NaN; i++; return v; } return num(); }
        function unary() { ws(); if (s[i] === "-") { i++; return -unary(); } if (s[i] === "+") { i++; return unary(); } return prim(); }
        function pow() { const b = unary(); ws(); if (s[i] === "^") { i++; return Math.pow(b, pow()); } return b; }
        function term() { let v = pow(); for (;;) { ws(); const o = s[i]; if (o === "*") { i++; v *= pow(); } else if (o === "/") { i++; v /= pow(); } else if (o === "%") { i++; v %= pow(); } else return v; } }
        function expr() { let v = term(); for (;;) { ws(); const o = s[i]; if (o === "+") { i++; v += term(); } else if (o === "-") { i++; v -= term(); } else return v; } }
        const r = expr(); ws();
        if (i !== s.length || !isFinite(r)) return null;
        return String(+r.toPrecision(12));
    }
    function score(name, q) { const n = name.toLowerCase(); if (n === q) return 100; if (n.startsWith(q)) return 80; const i = n.indexOf(q); if (i >= 0) return i === 0 || n[i - 1] === " " ? 60 : 40; return -1; }
    readonly property var results: {
        if (view !== "search") return [];
        const q = query.toLowerCase(), out = [];
        const cv = q !== "" && !prefixAsk ? calc(query) : null;
        if (cv !== null) out.push({ kind: "calc", name: "= " + cv, sub: "Enter copies it", value: cv, icon: "grid", s: 1000 });
        if (!prefixAsk) {
            for (const c of Cfg.match(query)) out.push({ kind: "cfg", name: c.words, sub: c.hint, icon: "settings", s: 90 });
            const add = (list, kind) => { for (const e of list) { const s = q === "" ? 1 : score(e.name, q); if (s >= 0) out.push(Object.assign({}, e, { kind: kind, s: s })); } };
            add(DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ name: e.name, sub: e.genericName || "App", entry: e, icon: "grid" })), "app");
            if (q !== "") add(Niri.windows.map(w => ({ name: w.title || w.app_id || "Window", sub: "Window", win: w, icon: "file" })), "win");
            if (q !== "" && "settings".indexOf(q) === 0) out.push({ kind: "open-settings", name: "Open settings", sub: "Settings", icon: "settings", s: 85 });
        }
        const sorted = out.filter(o => o.kind !== "calc").sort((a, b) => b.s - a.s).slice(0, q === "" ? 5 : 40);
        const res = out.filter(o => o.kind === "calc").concat(sorted).slice(0, 6);
        if (q !== "") res.push({ kind: "ai", name: "Ask: " + query, sub: "Tab", icon: "send", s: 0 });
        return res;
    }
    readonly property var best: { const r = results.find(x => x.kind !== "ai"); return r || null; }
    readonly property bool clearMatch: !prefixAsk && best !== null && query !== "" && (best.kind === "calc" || (best.s >= 80 && query.split(/\s+/).length <= 3))
    function ask(t) { t = (t || "").trim(); if (t === "") return; view = "answer"; AiService.ask(t); fld.text = ""; }
    function choose(r) {
        if (!r) return;
        if (r.kind === "ai") { ask(query); return; }
        if (r.kind === "cfg") { const o = Cfg.run(query); p.note = o.text; if (!o.ok) { fld.text = r.name + " "; return; } fld.text = ""; return; }
        if (r.kind === "open-settings") { Cur.toggleUser("settings", ""); return; }
        Cur.dismiss();
        if (r.kind === "app") r.entry.execute();
        else if (r.kind === "win") Niri.focusWindow(r.win.id);
        else if (r.kind === "calc") Pocket.copyText(r.value);
    }
    function enter() {
        if (view === "answer") { ask(fld.text); return; }
        if (navigated || raw === "") { choose(results[cur]); return; }
        const o = Cfg.run(raw); if (o.ok) { p.note = o.text; fld.text = ""; return; }
        if (clearMatch) choose(best); else ask(query);
    }
    function wantH() {
        if (view === "answer") return 12 + 46 + 10 + Math.min(slot ? slot.depthMax - 80 : 400, ans.implicitHeight) + 12;
        return 12 + 46 + 12 + (results.length > 0 ? results.length * rowH + 8 : 0) + (note !== "" ? 24 : 0);
    }
    Binding { target: p.slot; property: "depthWant"; value: p.wantH(); when: p.slot !== null && p.slot.want }
    onResultsChanged: { cur = 0; navigated = false; }
    Component.onCompleted: {
        AiService.refreshQuota();
        if (AiService.pendingPrompt !== "") { const t = AiService.pendingPrompt, sub = AiService.pendingSubmit; AiService.pendingPrompt = ""; AiService.pendingSubmit = false; if (sub) { Qt.callLater(() => p.ask(t)); } else fld.text = t; }
        view = AiService.busy || AiService.response !== "" ? "answer" : "search";
        fld.focusEntry();
    }
    Connections { target: AiService; function onBusyChanged() { if (AiService.busy) p.view = "answer"; } }

    // ---- bottom up: the field sits on the line, the rest rises out of it
    CField { id: fld; field: p.field; idx: p.idx; grabOnShow: true; big: true
        x: 14; width: parent.width - 28; y: parent.height - height - 12
        placeholder: p.view === "answer" ? "Ask a follow-up" : "Search, or ask anything  (? to ask)"
        onAccepted: p.enter()
        onEscaped: Cur.dismiss()
        onTabbed: p.ask(p.view === "answer" ? fld.text : p.query)
        input.Keys.onDownPressed: { p.cur = Math.min(p.results.length - 1, p.cur + 1); p.navigated = true; }
        input.Keys.onUpPressed: { p.cur = Math.max(0, p.cur - 1); p.navigated = true; }
        input.Keys.onPressed: e => { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && (e.modifiers & Qt.ControlModifier)) { p.ask(p.view === "answer" ? fld.text : p.query); e.accepted = true; } }
    }
    CText { x: 28; y: fld.y - 26; visible: p.note !== "" && p.view === "search"; text: p.note; px: 12; color: Pal.accent }
    Column { visible: p.view === "search"; x: 10; width: parent.width - 20; y: fld.y - 8 - height - (p.note !== "" ? 24 : 0)
        Repeater { model: p.results
            Row1 { required property var modelData; required property int index; width: parent.width; height: p.rowH; icon: modelData.icon; label: modelData.name; sub: modelData.sub; active: index === p.cur
                onClicked: p.choose(modelData) } } }
    Answer { id: ans; visible: p.view === "answer"; x: 14; width: parent.width - 28; y: fld.y - 10 - height; maxH: Math.max(60, (p.slot ? p.slot.depthMax : 400) - 90); field: p.field }
}
