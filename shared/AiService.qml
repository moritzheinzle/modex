pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../host"

// Shared by both shells (see shared/qmldir); the shell parts come from its host/Host.qml.
// The only AI process owner. argv lists only; nothing runs without a click.
// Everything that comes from the model or a widget event is untrusted: types are checked, lengths and
// counts are clamped, unknown kinds are ignored and nothing is ever loaded from a URL in it.
Singleton {
    id: root
    property bool busy: false
    property string prompt: ""
    property string response: ""
    property string error: ""
    property string model: ""
    property string tier: ""            // "Local" | "Fast" | "Balanced"
    property bool agentMode: false      // false = compact normal UI, true = expanded multi-turn Agent UI
    function toggleAgentMode() { agentMode = !agentMode; }
    function setAgentMode(on) { agentMode = on === true; }
    property var tools: []            // {icon,label}
    property string confirmCmd: ""
    property string confirmReason: ""
    property bool confirmTool: false      // the confirmation is an action the backend performs itself
    property string confirmId: ""        // set when the backend wants the command result back (--continue <id>)
    property string status: ""           // short progress line while busy (status events)
    property string lastPrompt: ""
    property int minuteLeft: -1
    property int dayLeft: -1
    property string runOutput: ""
    property var remembered: []        // what this turn saved to memory: {note, mark, text, state: "" | "undoing" | "undone" | "kept"}
    property var widgets: []          // validated widgets of the current answer, max 6: {key, kind, data}
    property var history: []          // this session only, in memory: {prompt, response, widgets, tools, model, error}
    property var lastByKind: ({})     // last validated data per widget kind (hub pin, control center weather tile)
    property real weatherAt: 0          // when the shown weather arrived (ms), for "is it still fresh"
    property var timers: []           // validated timers {id,label,durationSec,startedAt,endsAt,status}
    property bool pendingSubmit: false
    property string pendingPrompt: ""    // text the field starts with
    property bool nextFresh: false    // the next question starts a new chat (--new)
    property bool copyable: false     // the answer is a rewritten or translated text: show a Copy button
    property string inputFile: ""     // a recording or shot handed to the running turn
    property real nowSec: Date.now() / 1000
    readonly property bool attention: confirmCmd !== ""
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"

    readonly property var env: ({ MODEX_CONFIG_DIR: Host.configDir, MODEX_STATE_DIR: Host.stateDir })
    readonly property string script: Host.aiDir + "/modex_ai.py"

    // ---- validation helpers
    function str(x, n) { return typeof x === "string" ? x.replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, "").slice(0, n) : ""; }
    function num(x, lo, hi, d) { return (typeof x === "number" && isFinite(x)) ? Math.min(hi, Math.max(lo, x)) : d; }
    readonly property var icons: ["clear", "partly-cloudy", "cloudy", "fog", "rain", "snow", "thunderstorm"]
    readonly property var ops: ["evaluate", "integral", "definite_integral", "derivative", "limit", "solve", "simplify", "factor", "expand"]
    function icon(x) { return icons.indexOf(x) >= 0 ? x : "cloudy"; }
    // files the assistant lists open only when the path is absolute, inside $HOME, free of ".." and of control characters, and still exists when clicked
    function okPath(p) {
        if (typeof p !== "string" || p.length > 600 || p.charAt(0) !== "/" || /[\u0000-\u001f\u007f]/.test(p)) return false;
        if (p.split("/").some(x => x === "..")) return false;
        return Host.home !== "" && p.indexOf(Host.home + "/") === 0;
    }
    function baseName(p) { return p.slice(p.lastIndexOf("/") + 1); }
    function openFile(p) {
        if (!okPath(p) || test) return;
        opener.command = ["sh", "-c", "[ -e \"$1\" ] && exec xdg-open \"$1\"", "sh", p];
        opener.running = true;
    }
    Process { id: opener }
    // web pages the answer rests on: plain https without a user name, opened in the browser only when clicked
    function okUrl(u) { return typeof u === "string" && u.length <= 600 && /^https:\/\/[^\s\u0000-\u001f\u007f\/?#@\\]+([\/?#][^\s\u0000-\u001f\u007f]*)?$/.test(u); }
    function openUrl(u) {
        if (!okUrl(u) || test) return;
        browser.command = ["xdg-open", u];
        browser.running = true;
    }
    Process { id: browser }
    function timerOf(t) {
        if (!t || typeof t !== "object") return null;
        const ends = num(t.endsAt, 0, 4102444800, 0);
        if (ends <= 0) return null;
        const dur = num(t.durationSec, 1, 7 * 86400, Math.max(1, ends - num(t.startedAt, 0, 4102444800, ends - 60)));
        const st = ["running", "done", "cancelled", "paused"].indexOf(t.status) >= 0 ? t.status : "running";
        return { id: str(t.id, 48) || ("t-" + ends), label: str(t.label, 40), durationSec: dur, startedAt: ends - dur, endsAt: ends, status: st };
    }
    // returns a clean { kind, data } or null (unknown kind, not an object)
    function sanitize(kind, d) {
        if (typeof kind !== "string" || !d || typeof d !== "object" || Array.isArray(d)) return null;
        switch (kind) {
        case "weather": {
            const f = Array.isArray(d.forecast) ? d.forecast.slice(0, 7).filter(x => x && typeof x === "object").map(x => ({
                date: str(x.date, 10), highC: num(x.highC, -90, 70, 0), lowC: num(x.lowC, -90, 70, 0), condition: str(x.condition, 40), icon: icon(x.icon), rainPct: num(x.rainPct, 0, 100, 0) })) : [];
            return { kind: kind, data: { location: str(d.location, 60), tempC: num(d.tempC, -90, 70, 0), feelsLikeC: num(d.feelsLikeC, -90, 70, num(d.tempC, -90, 70, 0)),
                humidityPct: num(d.humidityPct, 0, 100, 0), windKmh: num(d.windKmh, 0, 500, 0), condition: str(d.condition, 40), icon: icon(d.icon),
                highC: num(d.highC, -90, 70, num(d.tempC, -90, 70, 0)), lowC: num(d.lowC, -90, 70, num(d.tempC, -90, 70, 0)), assumed: d.assumed === true, forecast: f } };
        }
        case "timer": {
            if (d.status === "list" || Array.isArray(d.timers)) {
                const l = (Array.isArray(d.timers) ? d.timers : []).slice(0, 8).map(timerOf).filter(x => x !== null);
                return { kind: kind, data: { status: "list", timers: l } };
            }
            const t = timerOf(d);
            return t ? { kind: kind, data: { status: "one", timers: [t] } } : null;
        }
        case "list": {
            const items = Array.isArray(d.items) ? d.items.slice(0, 30).filter(x => x && typeof x === "object").map(x => ({ text: str(x.text, 160), sub: str(x.sub, 120), done: x.done === true })) : [];
            return { kind: kind, data: { title: str(d.title, 80), icon: str(d.icon, 8), footer: str(d.footer, 80), items: items } };
        }
        case "files": {
            const raw = Array.isArray(d.files) ? d.files : (Array.isArray(d.items) ? d.items : []);
            const items = raw.slice(0, 30).filter(x => x && typeof x === "object" && okPath(x.path)).map(x => ({
                name: str(x.name, 120) || baseName(x.path), path: x.path, dir: str(x.dir, 240), kind: str(x.kind, 16) }));
            return { kind: kind, data: { query: str(d.query, 80), count: num(d.count, 0, 10000, items.length), truncated: d.truncated === true, items: items } };
        }
        case "sources": {
            const items = (Array.isArray(d.items) ? d.items : []).slice(0, 8).filter(x => x && typeof x === "object" && okUrl(x.url)).map(x => ({
                title: str(x.title, 120), url: x.url, host: str(x.url.split(/[\/?#]/)[2], 80) }));
            return items.length > 0 ? { kind: kind, data: { items: items } } : null;
        }
        case "math": {
            const num_ = d.numeric === null || d.numeric === undefined ? "" : str(String(d.numeric), 60);
            return { kind: kind, data: { operation: ops.indexOf(d.operation) >= 0 ? d.operation : "evaluate", input: str(d.input, 200), result: str(String(d.result === undefined ? "" : d.result), 200),
                numeric: num_, latex: str(d.latex, 300) } };
        }
        case "system": {
            const hasBat = typeof d.batteryPct === "number" && isFinite(d.batteryPct);
            return { kind: kind, data: { load1: num(d.load1, 0, 10000, 0), cpuCount: Math.round(num(d.cpuCount, 1, 4096, 1)), uptimeSec: num(d.uptimeSec, 0, 1e9, 0),
                ramUsedGb: num(d.ramUsedGb, 0, 1e5, 0), ramTotalGb: num(d.ramTotalGb, 0, 1e5, 0), ramPct: num(d.ramPct, 0, 100, 0),
                diskUsedGb: num(d.diskUsedGb, 0, 1e7, 0), diskTotalGb: num(d.diskTotalGb, 0, 1e7, 0), diskPct: num(d.diskPct, 0, 100, 0),
                hasBattery: hasBat, batteryPct: hasBat ? num(d.batteryPct, 0, 100, 0) : 0, batteryStatus: str(d.batteryStatus, 24) } };
        }
        case "card": {
            const items = Array.isArray(d.items) ? d.items.slice(0, 12).filter(x => x && typeof x === "object").map(x => ({ label: str(x.label, 80), value: str(String(x.value === undefined ? "" : x.value), 200) })) : [];
            return { kind: kind, data: { title: str(d.title, 120), subtitle: str(d.subtitle, 160), icon: str(d.icon, 8), items: items, footer: str(d.footer, 160) } };
        }
        case "feed": {
            const prov = str(d.provider, 32);
            const raw = (d.data && typeof d.data === "object") ? d.data : ({});
            let rows = [];
            if (Array.isArray(raw.departures)) rows = raw.departures.slice(0, 6).map(x => ({ label: str(x.line, 12) + " " + str(x.destination, 48), value: str(x.time, 12) + (typeof x.delayMin === "number" && x.delayMin > 0 ? " (+" + Math.round(x.delayMin) + "m)" : "") }));
            else if (Array.isArray(raw.items)) rows = raw.items.slice(0, 6).map(x => ({ label: str(x.source, 24), value: str(x.title, 96) }));
            else if (Array.isArray(raw.notifications)) rows = raw.notifications.slice(0, 6).map(x => ({ label: str(x.repo, 36), value: str(x.title, 80) }));
            else if (Array.isArray(raw.recent)) rows = raw.recent.slice(0, 6).map(x => ({ label: str(x.from, 32), value: str(x.subject, 80) }));
            else if (Array.isArray(raw.events)) rows = raw.events.slice(0, 6).map(x => ({ label: str(x.start, 16), value: str(x.title, 80) }));
            else if (Array.isArray(raw.crypto)) rows = raw.crypto.slice(0, 6).map(x => ({ label: str(x.id, 20).toUpperCase(), value: String(num(x.price, 0, 1e9, 0)) + " " + str(x.currency, 8) }));
            return { kind: kind, data: { provider: prov, summary: str(d.summary, 200), updatedAt: num(d.updatedAt, 0, 4102444800, 0), items: rows } };
        }
        case "spotify": {
            const tracks = Array.isArray(d.tracks) ? d.tracks.slice(0, 6).map(t => ({ name: str(t.name, 80), artist: str(t.artist, 64), uri: str(t.uri, 80) })) : [];
            const playlists = Array.isArray(d.playlists) ? d.playlists.slice(0, 6).map(p => ({ name: str(p.name, 80), tracks: Math.round(num(p.tracks, 0, 100000, 0)), uri: str(p.uri, 80) })) : [];
            return { kind: kind, data: { action: str(d.action, 24), playing: d.playing === true, title: str(d.title, 100), artist: str(d.artist, 100), album: str(d.album, 100), device: str(d.device, 48), source: str(d.source, 16), tracks: tracks, playlists: playlists } };
        }
        }
        return null;
    }
    function addWidget(kind, data) {
        const w = sanitize(kind, data);
        if (!w) return false;
        const key = w.kind === "timer" && w.data.timers.length === 1 ? "timer:" + w.data.timers[0].id : (w.kind === "timer" ? "timer:list" : w.kind);
        w.key = key;
        const a = widgets.filter(x => x.key !== key);
        a.push(w);
        widgets = a.slice(-6);
        const m = Object.assign({}, lastByKind); m[w.kind] = w.data; lastByKind = m;
        if (w.kind === "weather") weatherAt = Date.now();
        if (w.kind === "timer") {
            const known = {}; for (const t of timers) known[t.id] = t;
            for (const t of w.data.timers) known[t.id] = t;
            if (w.data.status === "list") for (const id in known) if (!w.data.timers.some(t => t.id === id) && known[id].status === "running") delete known[id];
            timers = Object.keys(known).map(k => known[k]).sort((a, b) => a.endsAt - b.endsAt).slice(0, 12);
        }
        return true;
    }
    readonly property var runningTimers: timers.filter(t => t.status === "running" && t.endsAt > nowSec - 1)
    function timerLeft(t) { return Math.max(0, Math.ceil(t.endsAt - nowSec)); }
    function fmtLeft(s) { const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), x = s % 60; return (h > 0 ? h + ":" + (m < 10 ? "0" : "") + m : m) + ":" + (x < 10 ? "0" : "") + x; }
    // Finished timers that are ringing: the centre island expands for each until it is dismissed. A timer only rings when it was
    // seen running and its end passed while the shell was up (a stale timer from an old answer never rings).
    property var ringing: []             // [{id,label,durationSec}]
    property var dismissed: ({})
    function dismissTimer(id) {
        ringing = ringing.filter(t => t.id !== id);
        const m = Object.assign({}, dismissed); m[id] = true; dismissed = m;
    }
    function checkRing() {
        const add = [];
        for (const t of timers) {
            if (t.status !== "running" || t.endsAt > nowSec || t.endsAt < nowSec - 5) continue;
            if (dismissed[t.id] || ringing.some(r => r.id === t.id)) continue;
            add.push({ id: t.id, label: t.label, durationSec: t.durationSec });
        }
        if (add.length > 0) ringing = ringing.concat(add);
    }
    // one-second tick, only while a timer runs (or just ended); the remaining time always comes from the end date, so it cannot drift
    Timer { interval: 1000; repeat: true; running: root.timers.some(t => t.status === "running" && t.endsAt > root.nowSec - 2.5); triggeredOnStart: true
        onTriggered: { root.nowSec = Date.now() / 1000; root.checkRing(); } }
    function removeTimer(id) { ringing = ringing.filter(t => t.id !== id); timers = timers.filter(t => t.id !== id); widgets = widgets.filter(w => w.key !== "timer:" + id); }

    function handle(line) {
        let e; try { e = JSON.parse(line); } catch (x) { return; }
        if (!e || typeof e !== "object") return;
        switch (e.type) {
        case "route": model = str(e.model, 60); tier = str(e.tier, 20); break;
        case "tool": tools = tools.concat([{ icon: str(e.icon, 4), label: str(e.label, 60) }]).slice(-12); break;
        case "widget": addWidget(e.kind, e.data); break;
        case "confirm": confirmTool = e.kind === "tool"; confirmCmd = String(e.command || "").slice(0, 4000); confirmReason = str(e.reason, 300); confirmId = typeof e.id === "string" ? str(e.id, 64).replace(/[^A-Za-z0-9_.-]/g, "") : ""; break;
        case "remembered": {
            const m = str(e.mark, 8), n = str(e.note, 120);
            if (n !== "" && /^[0-9a-f]{8}$/.test(m)) remembered = remembered.concat([{ note: n, mark: m, text: str(e.text, 200), state: "" }]).slice(-4);
            break;
        }
        case "memory_forget": setRemembered(str(e.mark, 8), e.ok === true ? "undone" : "kept"); break;
        case "status": status = str(e.text, 120); break;
        case "transcript": { const t = str(e.text, 2000); if (t !== "") { prompt = t; lastPrompt = t; status = ""; } break; }
        case "delta": if (typeof e.text === "string") { pendingDelta += str(e.text, 2000); if (!deltaTimer.running) deltaTimer.start(); } break;
        case "response": pendingDelta = ""; response = str(e.text, 8000); status = ""; Host.answerReady(); break;
        case "error": error = str(e.text, 600); break;
        case "quota": minuteLeft = num(e.minuteLeft, 0, 1e6, -1); dayLeft = num(e.dayLeft, 0, 1e7, -1); break;
        }
    }
    function setRemembered(mark, state) { remembered = remembered.map(r => r.mark === mark ? Object.assign({}, r, { state: state }) : r); }
    function undoRemember(i) {
        const r = remembered[i];
        if (!r || r.state !== "" || undoProc.running) return;
        setRemembered(r.mark, "undoing");
        if (test) { handle(JSON.stringify({ type: "memory_forget", mark: r.mark, ok: true })); return; }
        const n = r.note.charAt(0) === "-" ? " " + r.note : r.note;
        undoProc.command = base().concat(["--memory-forget", n, r.mark]);
        undoProc.running = true;
    }
    Process { id: undoProc; environment: root.env; stdout: SplitParser { onRead: l => root.handle(l) }
        onExited: root.remembered = root.remembered.map(r => r.state === "undoing" ? Object.assign({}, r, { state: "kept" }) : r) }
    // streamed text is gathered and shown at most ten times a second, so the answer grows smoothly instead of jumping
    property string pendingDelta: ""
    function flushDelta() { if (pendingDelta !== "") { response = (response + pendingDelta).slice(0, 8000); pendingDelta = ""; } }
    Timer { id: deltaTimer; interval: 100; repeat: true; running: false; onTriggered: { root.flushDelta(); if (!root.busy && root.pendingDelta === "") stop(); } }
    function pushHistory() {
        if (prompt === "" || (response === "" && widgets.length === 0 && error === "")) return;
        history = history.concat([{ prompt: prompt, response: response, widgets: widgets, tools: tools, model: model, error: error }]).slice(-20);
    }
    function restore(i) {
        const h = history[i]; if (!h || busy) return;
        prompt = h.prompt; lastPrompt = ""; copyable = false; response = h.response; widgets = h.widgets; tools = h.tools; model = h.model; error = h.error; confirmCmd = ""; remembered = [];
    }
    function newChat() { cancel(); copyable = false; lastPrompt = ""; prompt = ""; response = ""; error = ""; status = ""; pendingDelta = ""; model = ""; tier = ""; tools = []; widgets = []; confirmCmd = ""; confirmReason = ""; confirmId = ""; runOutput = ""; remembered = []; nextFresh = true; }
    // how the assistant is started: the venv python when it exists (fast), else uv
    property bool hasVenv: false
    Process { running: !root.test; command: ["test", "-x", Host.aiDir + "/.venv/bin/python"]; onExited: code => root.hasVenv = code === 0 }
    function base() { return hasVenv ? [Host.aiDir + "/.venv/bin/python", script] : [Host.uvPath, "run", "--project", Host.aiDir, script]; }
    // runs in its own session; the first line it prints is the group id, so cancel can end the whole child tree
    function wrap(argv) { return ["setsid", "sh", "-c", "echo \"$$\"; exec \"$@\"", "sh"].concat(argv); }
    property int pgid: 0
    function killTree() {
        if (pgid > 1) { reaper.command = ["kill", "-TERM", "--", "-" + pgid]; reaper.running = true; }
        pgid = 0;
    }
    Process { id: reaper }
    Component.onDestruction: killTree()
    // clears the last answer and shows `label` as the question
    function begin(label, again, noHistory) {
        if (!noHistory) pushHistory();
        const fresh = nextFresh; nextFresh = false;
        prompt = label.slice(0, 2000); lastPrompt = again ? prompt : ""; response = ""; error = ""; tools = []; confirmCmd = ""; confirmId = ""; runOutput = ""; model = ""; widgets = []; status = ""; pendingDelta = ""; copyable = false; remembered = [];
        busy = true;
        return fresh ? ["--new"] : [];
    }
    function ask(text, noHistory) {
        const t = text.trim();
        if (t === "" || busy) return;
        const flags = begin(t, true, noHistory);
        if (test) { fake.start(t); return; }
        const arg = t.charAt(0) === "-" ? " " + t : t;
        proc.command = wrap(base().concat(flags, [arg]));
        proc.running = true;
    }
    // a finished recording (see AiInput): the question appears with the transcript event
    function askVoice(path) {
        if (busy) { AiInput.drop(path); return; }
        const flags = begin("Voice message", false);
        if (test) { fakeVoice.restart(); return; }
        inputFile = path;
        proc.command = wrap(base().concat(flags, ["--voice", path]));
        proc.running = true;
    }
    readonly property var selectionLabels: ({ explain: "Explain the selected text", translate: "Translate the selected text", rewrite: "Rewrite the selected text", summarize: "Summarize the selected text" })
    // the selected text goes over stdin, never on the command line
    function askSelection(text, action, question) {
        if (busy) return;
        const q = question.trim();
        const flags = begin(action === "ask" ? q : (selectionLabels[action] || action), false);
        copyable = action === "rewrite" || action === "translate";
        if (test) { fake.start(action === "ask" ? q : action); return; }
        const arg = q.charAt(0) === "-" ? " " + q : q;
        cont.payload = text;
        cont.command = wrap(base().concat(flags, ["--selection", action], action === "ask" ? [arg] : []));
        cont.stdinEnabled = true;
        cont.running = true;
    }
    function askImage(path, question) {
        if (busy) { AiInput.drop(path); return; }
        const q = question.trim();
        const flags = begin(q, false);
        if (test) { fake.start(q); return; }
        inputFile = path;
        const arg = q.charAt(0) === "-" ? " " + q : q;
        proc.command = wrap(base().concat(flags, ["--image", path, arg]));
        proc.running = true;
    }
    Timer { id: fakeVoice; interval: 500; onTriggered: { root.testEvent({ type: "transcript", text: "What is the weather like today?" }); fake.start("weather"); } }
    function retry() { if (lastPrompt !== "" && !busy) ask(lastPrompt, true); }
    function cancel() { killTree(); if (proc.running) proc.running = false; if (cont.running) cont.running = false; fake.stop(); fakeVoice.stop(); flushDelta(); busy = false; status = "";
        if (inputFile !== "") { AiInput.drop(inputFile); inputFile = ""; } }
    function refreshQuota() { if (test) { minuteLeft = 9; dayLeft = 190; return; } warm(); if (!busy && !qproc.running) qproc.running = true; }
    // the AI field opened: load the local model (the backend does nothing when it is off), at most once a minute
    property real warmedAt: 0
    function warm() { const now = Date.now(); if (test || warmProc.running || now - warmedAt < 60000) return; warmedAt = now; warmProc.running = true; }
    function runConfirmed() {
        if (confirmCmd === "") return;
        if (test) { runOutput = "(test mode: not run)"; confirmCmd = ""; confirmId = ""; return; }
        if (confirmTool) {
            const id = confirmId;
            confirmCmd = ""; confirmId = ""; runOutput = "";
            if (id !== "") sendContinue(id, { approved: true });
            return;
        }
        runner.cmdId = confirmId; runner.flags = 0; runner.out = ""; runner.err = ""; runner.code = -1;
        runner.command = ["sh", "-c", confirmCmd];
        runOutput = "";
        confirmCmd = ""; confirmId = "";
        runner.running = true;
    }
    function declineConfirm() {
        const id = confirmId;
        confirmCmd = ""; confirmId = ""; runOutput = "Cancelled";
        if (id !== "") sendContinue(id, { declined: true });
    }
    // gives the finished (or declined) command back to the assistant so it can finish its answer
    function sendContinue(id, obj) {
        if (test || busy) return;
        cont.payload = JSON.stringify(obj);
        cont.command = wrap(base().concat(["--continue", id]));
        busy = true; status = "";
        cont.stdinEnabled = true;
        cont.running = true;
    }

    // ---- test mode (MODEX_TEST=1): never spawns the assistant; canned events exercise the whole path
    function testEvent(obj) { handle(JSON.stringify(obj)); }
    function testSet(kind) {
        const now = Math.floor(Date.now() / 1000);
        const d = {
            weather: { location: "Berlin, DE", tempC: 12.4, feelsLikeC: 10.8, humidityPct: 68, windKmh: 14.2, condition: "Partly cloudy", icon: "partly-cloudy", highC: 15, lowC: 7.1,
                forecast: [{ date: "2026-12-01", highC: 15, lowC: 7, condition: "Cloudy", icon: "cloudy", rainPct: 20 }, { date: "2026-12-02", highC: 9, lowC: 4, condition: "Rain", icon: "rain", rainPct: 80 },
                           { date: "2026-12-03", highC: 3, lowC: -2, condition: "Snow", icon: "snow", rainPct: 60 }, { date: "2026-12-04", highC: 11, lowC: 5, condition: "Clear", icon: "clear", rainPct: 0 }] },
            timer: { id: "t-test-1", label: "Pasta", durationSec: 300, startedAt: now - 60, endsAt: now + 240, status: "running" },
            math: { operation: "definite_integral", input: "integrate x^2 from 0 to 1", result: "1/3", numeric: "0.3333333333", latex: "\\int_{0}^{1} x^{2}\\,dx = \\frac{1}{3}" },
            system: { load1: 0.84, cpuCount: 16, uptimeSec: 14230, ramUsedGb: 8.4, ramTotalGb: 32, ramPct: 26, diskUsedGb: 142.3, diskTotalGb: 930, diskPct: 15, batteryPct: 82, batteryStatus: "Discharging" },
            files: { query: "report", count: 2, truncated: false, files: [
                { name: "Report 2026.pdf", path: Host.home + "/Documents/Report 2026.pdf", dir: Host.home + "/Documents" },
                { name: "report-draft.odt", path: Host.home + "/Downloads/report-draft.odt", dir: Host.home + "/Downloads" }] },
            list: { title: "To-do", icon: "☑", footer: "1 open", items: [{ id: 1, text: "buy milk", done: false }, { id: 2, text: "call mom", done: true }] },
            sources: { items: [{ title: "kernel.org", url: "https://www.kernel.org/" }, { title: "Arch Linux news", url: "https://archlinux.org/news/" }] },
            card: { title: "USD to EUR", subtitle: "Approximate conversion", icon: "⇄", items: [{ label: "100 USD", value: "94.20 EUR" }, { label: "1 USD", value: "0.942 EUR" }], footer: "Updated today" }
        };
        return d[kind];
    }
    QtObject { id: fake
        property string q: ""
        function start(t) { q = t.toLowerCase(); fakeTimer.restart(); }
        function stop() { fakeTimer.stop(); }
    }
    Timer { id: fakeTimer; interval: 400
        onTriggered: {
            const q = fake.q;
            root.testEvent({ type: "route", model: "local-fastpath", tier: "Fast" });
            let any = false;
            for (const k of ["weather", "timer", "math", "system", "card", "files", "list", "sources"]) if (q.indexOf(k) >= 0) { root.testEvent({ type: "widget", kind: k, data: root.testSet(k) }); any = true; }
            if (q.indexOf("evil") >= 0) root.testEvent({ type: "widget", kind: "weather", data: { location: "<b>x</b>".repeat(100), tempC: "hot", icon: "lava", forecast: "no" } });
            if (q.indexOf("unknown") >= 0) root.testEvent({ type: "widget", kind: "hologram", data: { a: 1 } });
            if (q.indexOf("confirm") >= 0) root.testEvent({ type: "confirm", command: "rm -rf ~/test", reason: "test" });
            else if (q === "rewrite") root.testEvent({ type: "response", text: "The mitochondria are the powerhouse of the cell. They turn nutrients into energy the cell can use, and they have their own DNA." });
            else root.testEvent({ type: "response", text: any ? "Here you go." : "This is a canned test answer to: " + root.prompt });
            root.busy = false;
        } }

    Process {
        id: proc
        environment: root.env
        stdout: SplitParser { onRead: l => root.line(l) }
        onExited: (code, st) => root.finished(code)
    }
    Process {
        id: cont
        property string payload: ""
        environment: root.env
        stdinEnabled: true
        stdout: SplitParser { onRead: l => root.line(l) }
        onStarted: { write(payload + "\n"); stdinEnabled = false; }
        onExited: (code, st) => root.finished(code)
    }
    // a line from a child: its group id first, then events
    function line(l) { if (/^[0-9]{1,9}$/.test(l)) { pgid = parseInt(l); return; } handle(l); }
    function finished(code) {
        flushDelta();
        if (busy && code !== 0 && response === "" && error === "") error = "The assistant stopped unexpectedly (exit " + code + ").";
        busy = false; status = ""; pgid = 0;
        if (inputFile !== "") { AiInput.drop(inputFile); inputFile = ""; }
    }
    Process {
        id: warmProc
        command: root.base().concat(["--warm"])
        environment: root.env
    }
    Process {
        id: qproc
        command: root.base().concat(["--quota"])
        environment: root.env
        stdout: SplitParser { onRead: l => root.handle(l) }
    }
    Process {
        id: runner
        property string cmdId: ""
        property int flags: 0
        property string out: ""
        property string err: ""
        property int code: -1
        stdout: StdioCollector { onStreamFinished: { runner.out = text; runner.flags |= 1; runner.done(); } }
        stderr: StdioCollector { onStreamFinished: { runner.err = text; runner.flags |= 2; runner.done(); } }
        onExited: (c, st) => { runner.code = c; runner.flags |= 4; runner.done(); }
        function done() {
            if (flags !== 7) return;
            flags = 0;
            root.runOutput = (runner.out + runner.err).slice(-2000);
            if (cmdId !== "") root.sendContinue(cmdId, { exit_code: code, stdout: out.slice(-20000), stderr: err.slice(-20000) });
        }
    }
}
