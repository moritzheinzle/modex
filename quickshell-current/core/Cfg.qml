pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Settings of the Current shell, from ~/.config/modex/shell.json. The look (theme, material, shape, density, accent, scale)
// is the shared top-level one both shells use; what only Current has lives in its "current" object.
// Every key is validated, unknown keys (also the islands' own) are kept untouched, writes are atomic (temp + rename),
// the file carries a schema version, and every change can be undone.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string configDir: Quickshell.env("MODEX_CONFIG_DIR") || (home + "/.config/modex")
    readonly property string stateDir: Quickshell.env("MODEX_STATE_DIR") || (home + "/.local/state/modex")
    readonly property string modexDir: Quickshell.env("MODEX_ROOT") || (home + "/modex")
    readonly property string aiDir: Quickshell.env("MODEX_AI_DIR") || (modexDir + "/ai")
    readonly property string uvPath: home + "/.local/bin/uv"
    readonly property string themeScript: modexDir + "/scripts/modex-theme"
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"

    readonly property int schema: 1
    readonly property var panelFiles: ({ workspaces: "Workspaces.qml", sound: "Sound.qml", time: "Time.qml", apps: "Apps.qml", media: "Media.qml", clipboard: "Clipboard.qml", system: "System.qml", notes: "Notes.qml", themes: "ThemeQuick.qml", note: "Note.qml", ai: "Ai.qml", settings: "Settings.qml", drop: "Drop.qml", suggest: "Suggest.qml" })
    function panelFile(kind) { return panelFiles[kind] || "Empty.qml"; }
    readonly property var purposes: ["workspaces", "sound", "time", "apps", "none"]
    readonly property var purposeNames: ({ workspaces: "Workspaces", sound: "Sound and network", time: "Time and calendar", apps: "Apps and pocket", none: "Nothing" })
    readonly property var edgeNames: ["top", "right", "bottom", "left"]
    readonly property var themeIds: ["glass", "glass-light", "obsidian", "midnight", "paper", "sand", "wallpaper", "slate", "retro-blue", "retro-platinum"]
    readonly property var materials: ["liquid", "frosted", "solid", "black", "paper", "outline", "bevel", "platinum"]
    readonly property var shapes: ["pill", "round", "soft", "rectangle"]
    readonly property var densities: ["compact", "normal", "roomy"]
    readonly property var rests: ["hidden", "minimal", "line"]
    readonly property var defaults: ({ rest: "minimal", thickness: 3, fluidity: 1, swell: 14, delay: 40, closeDelay: 260, motion: true,
        mode: "liquid",
        edges: { top: "time", right: "sound", bottom: "apps", left: "workspaces" }, clock24: true, seconds: false, notifSeconds: 6, pinned: [], ai: { perMinute: 10, perDay: 200 } })

    property var raw: ({})            // the whole file
    property bool loaded: false
    property var history: []
    signal themeApplied()

    function num(x, lo, hi, d) { const n = Number(x); return (isFinite(n) && x !== null && x !== "" && typeof x !== "boolean") ? Math.min(hi, Math.max(lo, n)) : d; }
    function bool(x, d) { return typeof x === "boolean" ? x : d; }
    function norm(c) {
        const d = defaults, o = {};
        o.rest = rests.indexOf(c.rest) >= 0 ? c.rest : d.rest;
        o.thickness = Math.round(num(c.thickness, 2, 6, d.thickness));
        o.fluidity = num(c.fluidity, 0.5, 1.6, d.fluidity);
        o.swell = Math.round(num(c.swell, 0, 24, d.swell));
        o.delay = Math.round(num(c.delay, 0, 300, d.delay));
        o.closeDelay = Math.round(num(c.closeDelay, 100, 800, d.closeDelay));
        o.motion = bool(c.motion, d.motion);
        o.mode = (c.mode === "clean" || c.mode === "liquid") ? c.mode : d.mode;
        const e = (c.edges && typeof c.edges === "object") ? c.edges : {};
        o.edges = {};
        for (const k of edgeNames) o.edges[k] = purposes.indexOf(e[k]) >= 0 ? e[k] : d.edges[k];
        o.pinned = Array.isArray(c.pinned) ? c.pinned.filter(x => typeof x === "string" && x.length > 0 && x.length < 80).slice(0, 12) : [];
        o.clock24 = bool(c.clock24, d.clock24);
        o.seconds = bool(c.seconds, d.seconds);
        o.notifSeconds = Math.round(num(c.notifSeconds, 2, 20, d.notifSeconds));
        const a = (c.ai && typeof c.ai === "object") ? c.ai : {};
        o.ai = { perMinute: Math.round(num(a.perMinute, 1, 600, d.ai.perMinute)), perDay: Math.round(num(a.perDay, 1, 100000, d.ai.perDay)) };
        return o;
    }
    readonly property var cur: norm(raw.current && typeof raw.current === "object" ? raw.current : {})
    readonly property string rest: cur.rest
    readonly property int thickness: cur.thickness
    readonly property real fluidity: cur.fluidity
    readonly property int swell: cur.swell
    readonly property int delay: cur.delay
    readonly property int closeDelay: cur.closeDelay
    readonly property bool motion: cur.motion
    readonly property string mode: cur.mode

    // ---- the shared look, validated like the islands settings do
    function pick(v, list, d) { return list.indexOf(v) >= 0 ? v : d; }
    readonly property string material: pick(raw.material, materials, "liquid")
    readonly property string shape: pick(raw.shape, shapes, "pill")
    readonly property string density: pick(raw.density, densities, "normal")
    readonly property string accent: (typeof raw.accent === "string" && /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(raw.accent)) ? raw.accent : ""
    readonly property real scale: num(raw.scale, 0.85, 1.3, 1)
    readonly property real densK: density === "compact" ? 0.88 : density === "roomy" ? 1.14 : 1
    // corner radius of the drop's lower end for the chosen shape
    readonly property int corner: shape === "rectangle" ? 6 : shape === "soft" ? 24 : shape === "round" ? 44 : 68
    // height of the resting content strip (minimal) and what windows must leave free at the top
    readonly property int restH: Math.round(30 * scale * densK)
    readonly property int topZone: rest === "minimal" ? restH : rest === "line" ? thickness : 0
    readonly property var edges: cur.edges
    readonly property var gaugeAll: ["volume", "brightness", "battery", "timer", "ai"]
    readonly property var gauges: Array.isArray(raw.gauges) ? raw.gauges.filter(x => gaugeAll.indexOf(x) >= 0) : gaugeAll
    readonly property var suggestAll: ["link", "screenshot", "battery", "calendar", "download"]
    readonly property var suggest: Array.isArray(raw.suggest) ? raw.suggest.filter(x => suggestAll.indexOf(x) >= 0) : suggestAll
    readonly property bool splitOn: bool(raw.splitOn, true)
    readonly property var splitAll: ["music", "timer", "focus", "ai", "charging", "files"]
    readonly property var splitKinds: Array.isArray(raw.splitKinds) ? raw.splitKinds.filter(x => splitAll.indexOf(x) >= 0) : splitAll
    readonly property var pinned: cur.pinned
    function pin(id) { if (pinned.indexOf(id) < 0) set("pinned", pinned.concat([id])); }
    function unpin(id) { set("pinned", pinned.filter(x => x !== id)); }
    readonly property bool clock24: cur.clock24
    readonly property bool seconds: cur.seconds
    readonly property int notifSeconds: cur.notifSeconds
    readonly property var ai: cur.ai
    readonly property string themeId: (typeof raw.theme === "string" && themeIds.indexOf(raw.theme) >= 0) ? raw.theme : "glass"
    readonly property string wallpaper: typeof raw.wallpaper === "string" ? raw.wallpaper : ""
    readonly property string wallExpanded: { const w = wallpaper.trim(); return w.startsWith("~/") ? home + w.slice(1) : w; }
    readonly property var imageExt: ["png", "jpg", "jpeg", "webp", "bmp", "gif", "avif"]
    readonly property bool wallHasExt: imageExt.indexOf(wallExpanded.slice(wallExpanded.lastIndexOf(".") + 1).toLowerCase()) >= 0
    property string wallFound: ""
    readonly property string wallpaperFile: wallExpanded === "" ? "" : (wallHasExt ? wallExpanded : (wallFound.startsWith(wallExpanded + ".") ? wallFound : ""))
    onWallExpandedChanged: {
        wallFound = "";
        const w = wallExpanded, i = w.lastIndexOf("/");
        if (w === "" || wallHasExt || !w.startsWith("/") || /[*?\[\]\\]/.test(w.slice(i + 1))) return;
        wf.hits = []; wf.command = ["find", w.slice(0, i + 1), "-maxdepth", "1", "-type", "f", "-name", w.slice(i + 1) + ".*"]; wf.running = true;
    }
    Process { id: wf; property var hits: []
        stdout: SplitParser { onRead: l => { if (root.imageExt.indexOf(l.slice(l.lastIndexOf(".") + 1).toLowerCase()) >= 0) wf.hits = wf.hits.concat([l]); } }
        onExited: root.wallFound = hits.length === 1 ? hits[0] : "" }

    // undo covers both the "current" object and the shared look keys
    readonly property var lookKeys: ["material", "shape", "density", "accent", "scale", "splitOn", "splitKinds", "gauges", "suggest"]   // top level, shared with the islands
    function snap() { history = history.concat([JSON.stringify(raw)]).slice(-30); }
    function put(key, value) {
        const r = Object.assign({}, raw);
        if (lookKeys.indexOf(key) >= 0) r[key] = value;
        else { const c = Object.assign({}, raw.current || {}); c[key] = value; r.current = c; }
        raw = r; save.restart();
        if (key === "rest" || key === "shape") applyTheme(themeId);
    }
    function set(key, value) { snap(); put(key, value); }
    // the assistant's keys are top level (the backend reads them); the caller passes the whole object, unknown keys included
    function setAi(o) { snap(); raw = Object.assign({}, raw, { ai: o }); save.restart(); }
    // live changes while dragging: one undo step for the whole drag
    function begin() { snap(); }
    function live(key, value) { put(key, value); }
    function setEdge(edge, purpose) { set("edges", Object.assign({}, edges, { [edge]: purpose })); }
    // two edges swap their purposes (a drag from one edge to another)
    function swapEdges(a, b) { const m = Object.assign({}, edges); const t = m[a]; m[a] = m[b]; m[b] = t; set("edges", m); }
    function undo() { if (history.length === 0) return false; const h = history.slice(); const r = JSON.parse(h.pop()); history = h; const t = r.theme; raw = r; save.restart(); applyTheme(typeof t === "string" ? t : "glass"); return true; }
    function reset() { snap(); const r = Object.assign({}, raw); delete r.current; raw = r; save.restart(); applyTheme(themeId); }
    readonly property bool canUndo: history.length > 0

    Process {
        id: themeProc
        onExited: code => { if (code === 0) root.themeApplied(); }
    }
    function setTheme(id) {
        if (themeIds.indexOf(id) < 0) return false;
        const r = Object.assign({}, raw);
        r.theme = id;
        raw = r;
        save.restart();
        applyTheme(id);
        return true;
    }
    // writes theme.json and niri.kdl again, after the settings file (niri gaps depend on shell, rest and shape)
    property string wantTheme: ""
    function applyTheme(id) { wantTheme = themeIds.indexOf(id) >= 0 ? id : themeId; applyT.restart(); }
    Timer { id: applyT; interval: 600; onTriggered: {
        if (themeProc.running) { restart(); return; }
        themeProc.command = [
            "sh", "-c",
            "[ -x \"$2\" ] && exec \"$2\" apply \"$1\"; command -v modex-theme >/dev/null 2>&1 && exec modex-theme apply \"$1\"",
            "sh", root.wantTheme, root.themeScript
        ];
        themeProc.running = true;
    } }
    function cycleTheme() {
        const i = themeIds.indexOf(themeId);
        return setTheme(themeIds[(i + 1) % themeIds.length]);
    }

    property string last: ""
    Process { id: mk; command: ["mkdir", "-p", root.configDir]; running: true }
    Process { id: writer; stdinEnabled: true; onStarted: { write(root.last); stdinEnabled = false; } }
    Timer { id: save; interval: 350; onTriggered: {
        const out = Object.assign({}, root.raw); const c = Object.assign({}, out.current || {}, { schema: root.schema }); out.current = c;
        root.last = JSON.stringify(out, null, 2) + "\n";
        writer.command = ["sh", "-c", "cat > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"", "sh", root.configDir + "/shell.json"];
        writer.stdinEnabled = true; writer.running = true; } }
    function parse(t) {
        if (t === last) return;
        try { const o = JSON.parse(t); raw = (o && typeof o === "object" && !Array.isArray(o)) ? o : {}; }
        catch (e) { console.warn("modex: shell.json is not valid JSON, keeping previous settings"); }
        loaded = true;
    }
    FileView { id: file; path: root.configDir + "/shell.json"; watchChanges: true; printErrors: false
        onLoaded: if (!save.running) root.parse(text())
        onFileChanged: if (!save.running) reload()
        onLoadFailed: root.loaded = true }

    // ---- the command style settings field: "thickness 3", "dark", "24 hour clock" ...
    // returns { ok, text } and applies the change; every change can be undone
    readonly property var commands: [
        { words: "rest hidden", kind: "set", key: "rest", value: "hidden", hint: "nothing on screen at rest" },
        { words: "rest minimal", kind: "set", key: "rest", value: "minimal", hint: "time, workspaces and status at rest" },
        { words: "rest line", kind: "set", key: "rest", value: "line", hint: "a thin line at the top at rest" },
        { words: "thickness", kind: "num", key: "thickness", lo: 2, hi: 6, hint: "line thickness 2 to 6" },
        { words: "swell", kind: "num", key: "swell", lo: 0, hi: 24, hint: "how far the line rises towards the pointer" },
        { words: "fluidity", kind: "num", key: "fluidity", lo: 0.5, hi: 1.6, hint: "0.5 firm to 1.6 loose" },
        { words: "delay", kind: "num", key: "delay", lo: 0, hi: 300, hint: "hover delay in ms" },
        { words: "close delay", kind: "num", key: "closeDelay", lo: 100, hi: 800, hint: "ms before a panel closes" },
        { words: "notification seconds", kind: "num", key: "notifSeconds", lo: 2, hi: 20, hint: "how long a notification stays" },
        { words: "motion on", kind: "set", key: "motion", value: true, hint: "animations on" },
        { words: "motion off", kind: "set", key: "motion", value: false, hint: "no animation" },
        { words: "24 hour clock", kind: "set", key: "clock24", value: true, hint: "24 hour time" },
        { words: "12 hour clock", kind: "set", key: "clock24", value: false, hint: "12 hour time" },
        { words: "seconds on", kind: "set", key: "seconds", value: true, hint: "show seconds" },
        { words: "seconds off", kind: "set", key: "seconds", value: false, hint: "hide seconds" },
        { words: "mode clean", kind: "set", key: "mode", value: "clean", hint: "calm, damped motion" },
        { words: "mode liquid", kind: "set", key: "mode", value: "liquid", hint: "loose liquid motion" },
        { words: "liquid glass", kind: "set", key: "material", value: "liquid", hint: "Liquid Glass material (both shells)" },
        { words: "frosted glass", kind: "set", key: "material", value: "frosted", hint: "frosted material (both shells)" },
        { words: "solid", kind: "set", key: "material", value: "solid", hint: "solid material (both shells)" },
        { words: "undo", kind: "undo", hint: "undo the last change" },
        { words: "reset", kind: "reset", hint: "back to the defaults" }
    ]
    function match(q) {
        const t = q.trim().toLowerCase(); if (t === "") return [];
        return commands.filter(c => c.words.indexOf(t.replace(/\s+[-+]?[0-9.]+$/, "")) === 0 || t.indexOf(c.words) === 0 || c.words.indexOf(t) >= 0).slice(0, 5);
    }
    function run(q) {
        const t = q.trim().toLowerCase();
        for (const c of commands) {
            if (c.kind === "num" && t.indexOf(c.words) === 0) {
                const v = parseFloat(t.slice(c.words.length));
                if (!isFinite(v)) return { ok: false, text: c.words + " needs a number (" + c.hint + ")" };
                set(c.key, Math.min(c.hi, Math.max(c.lo, v))); return { ok: true, text: c.words + " " + cur[c.key] };
            }
            if (c.kind !== "num" && t === c.words) {
                if (c.kind === "undo") return { ok: undo(), text: canUndo || true ? "Undone" : "" };
                if (c.kind === "reset") { reset(); return { ok: true, text: "Back to the defaults" }; }
                set(c.key, c.value); return { ok: true, text: c.hint };
            }
        }
        if (t === "dark" || t === "light") { const id = t === "dark" ? "glass" : "glass-light"; setTheme(id); return { ok: true, text: "theme " + id }; }
        return { ok: false, text: "" };
    }
}
