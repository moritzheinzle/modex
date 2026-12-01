pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Settings of the Current shell: the "current" object inside ~/.config/modex/shell.json.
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
    readonly property var panelFiles: ({ workspaces: "Workspaces.qml", sound: "Sound.qml", time: "Time.qml", apps: "Apps.qml", media: "Media.qml", clipboard: "Clipboard.qml", system: "System.qml", notes: "Notes.qml", themes: "ThemeQuick.qml", note: "Note.qml", ai: "Ai.qml", settings: "Settings.qml", drop: "Drop.qml" })
    function panelFile(kind) { return panelFiles[kind] || "Empty.qml"; }
    readonly property var purposes: ["workspaces", "sound", "time", "apps", "none"]
    readonly property var purposeNames: ({ workspaces: "Workspaces", sound: "Sound and network", time: "Time and calendar", apps: "Apps and pocket", none: "Nothing" })
    readonly property var edgeNames: ["top", "right", "bottom", "left"]
    readonly property var themeIds: ["glass", "glass-light", "obsidian", "midnight", "paper", "sand", "wallpaper", "slate", "retro-blue", "retro-platinum"]
    readonly property var defaults: ({ thickness: 8, fluidity: 1, swell: 14, delay: 40, closeDelay: 260, reserve: 8, motion: true,
        mode: "liquid", statusStyle: "bezel", fillGaps: true, colors: "theme", accent: "",
        edges: { top: "time", right: "sound", bottom: "apps", left: "workspaces" }, clock24: true, seconds: false, notifSeconds: 6, pinned: [], ai: { perMinute: 10, perDay: 200 } })

    property var raw: ({})            // the whole file
    property bool loaded: false
    property var history: []
    signal themeApplied()

    function num(x, lo, hi, d) { const n = Number(x); return (isFinite(n) && x !== null && x !== "" && typeof x !== "boolean") ? Math.min(hi, Math.max(lo, n)) : d; }
    function bool(x, d) { return typeof x === "boolean" ? x : d; }
    function norm(c) {
        const d = defaults, o = {};
        o.thickness = Math.round(num(c.thickness, 3, 10, d.thickness));
        o.fluidity = num(c.fluidity, 0.5, 1.6, d.fluidity);
        o.swell = Math.round(num(c.swell, 0, 24, d.swell));
        o.delay = Math.round(num(c.delay, 0, 300, d.delay));
        o.closeDelay = Math.round(num(c.closeDelay, 100, 800, d.closeDelay));
        o.reserve = Math.round(num(c.reserve, 0, 24, d.reserve));
        o.motion = bool(c.motion, d.motion);
        o.mode = (c.mode === "clean" || c.mode === "liquid") ? c.mode : d.mode;
        o.statusStyle = (c.statusStyle === "notches" || c.statusStyle === "bezel" || c.statusStyle === "hidden") ? c.statusStyle : d.statusStyle;
        o.fillGaps = bool(c.fillGaps, d.fillGaps);
        o.colors = (c.colors === "theme" || c.colors === "dark" || c.colors === "wallpaper") ? c.colors : d.colors;
        o.accent = (typeof c.accent === "string" && /^#[0-9a-fA-F]{6}$/.test(c.accent)) ? c.accent : "";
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
    readonly property int thickness: cur.thickness
    readonly property real fluidity: cur.fluidity
    readonly property int swell: cur.swell
    readonly property int delay: cur.delay
    readonly property int closeDelay: cur.closeDelay
    readonly property int reserve: cur.reserve
    readonly property bool motion: cur.motion
    readonly property string mode: cur.mode
    readonly property string statusStyle: cur.statusStyle
    readonly property bool fillGaps: cur.fillGaps
    readonly property int topReserve: statusStyle === "bezel" ? 34 : thickness
    readonly property string colors: cur.colors
    readonly property string accent: cur.accent
    readonly property var edges: cur.edges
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

    function snap() { history = history.concat([JSON.stringify(raw.current || {})]).slice(-30); }
    function set(key, value) {
        snap();
        const c = Object.assign({}, raw.current || {}); c[key] = value;
        const r = Object.assign({}, raw); r.current = c; raw = r; save.restart();
    }
    // live changes while dragging: one undo step for the whole drag
    function begin() { snap(); }
    function live(key, value) {
        const c = Object.assign({}, raw.current || {}); c[key] = value;
        const r = Object.assign({}, raw); r.current = c; raw = r; save.restart();
    }
    function setEdge(edge, purpose) { set("edges", Object.assign({}, edges, { [edge]: purpose })); }
    // two edges swap their purposes (a drag from one edge to another)
    function swapEdges(a, b) { const m = Object.assign({}, edges); const t = m[a]; m[a] = m[b]; m[b] = t; set("edges", m); }
    function undo() { if (history.length === 0) return false; const h = history.slice(); const c = JSON.parse(h.pop()); history = h; const r = Object.assign({}, raw); r.current = c; raw = r; save.restart(); return true; }
    function reset() { snap(); const r = Object.assign({}, raw); delete r.current; raw = r; save.restart(); }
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
        if (themeProc.running) themeProc.running = false;
        themeProc.command = [
            "sh", "-c",
            "[ -x \"$2\" ] && exec \"$2\" apply \"$1\"; command -v modex-theme >/dev/null 2>&1 && exec modex-theme apply \"$1\"",
            "sh", id, root.themeScript
        ];
        themeProc.running = true;
        return true;
    }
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

    // ---- the command style settings field: "thickness 8", "dark", "24 hour clock" ...
    // returns { ok, text } and applies the change; every change can be undone
    readonly property var commands: [
        { words: "thickness", kind: "num", key: "thickness", lo: 3, hi: 10, hint: "line thickness 3 to 10" },
        { words: "swell", kind: "num", key: "swell", lo: 0, hi: 24, hint: "how far the line rises towards the pointer" },
        { words: "fluidity", kind: "num", key: "fluidity", lo: 0.5, hi: 1.6, hint: "0.5 firm to 1.6 loose" },
        { words: "delay", kind: "num", key: "delay", lo: 0, hi: 300, hint: "hover delay in ms" },
        { words: "close delay", kind: "num", key: "closeDelay", lo: 100, hi: 800, hint: "ms before a panel closes" },
        { words: "reserve", kind: "num", key: "reserve", lo: 0, hi: 24, hint: "space kept free on every edge" },
        { words: "notification seconds", kind: "num", key: "notifSeconds", lo: 2, hi: 20, hint: "how long a notification stays" },
        { words: "motion on", kind: "set", key: "motion", value: true, hint: "animations on" },
        { words: "motion off", kind: "set", key: "motion", value: false, hint: "no animation" },
        { words: "24 hour clock", kind: "set", key: "clock24", value: true, hint: "24 hour time" },
        { words: "12 hour clock", kind: "set", key: "clock24", value: false, hint: "12 hour time" },
        { words: "seconds on", kind: "set", key: "seconds", value: true, hint: "show seconds" },
        { words: "seconds off", kind: "set", key: "seconds", value: false, hint: "hide seconds" },
        { words: "wallpaper colours", kind: "set", key: "colors", value: "wallpaper", hint: "colours from the wallpaper" },
        { words: "theme colours", kind: "set", key: "colors", value: "theme", hint: "colours from the current theme" },
        { words: "dark border", kind: "set", key: "colors", value: "dark", hint: "deep #0D0E10 black frame" },
        { words: "mode clean", kind: "set", key: "mode", value: "clean", hint: "Apple Clean calm damped feel" },
        { words: "mode liquid", kind: "set", key: "mode", value: "liquid", hint: "organic liquid drop physics" },
        { words: "status notches", kind: "set", key: "statusStyle", value: "notches", hint: "top status clusters in notches" },
        { words: "status bezel", kind: "set", key: "statusStyle", value: "bezel", hint: "integrated 34 px top bezel bar" },
        { words: "status hidden", kind: "set", key: "statusStyle", value: "hidden", hint: "hide top status bar" },
        { words: "fill gaps on", kind: "set", key: "fillGaps", value: true, hint: "fill gaps between tiled windows" },
        { words: "fill gaps off", kind: "set", key: "fillGaps", value: false, hint: "show wallpaper in window gaps" },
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
        if (t === "dark") { set("colors", "dark"); return { ok: true, text: "deep #0D0E10 black frame" }; }
        if (t === "light") { set("colors", "theme"); return { ok: true, text: "colours from the current theme" }; }
        return { ok: false, text: "" };
    }
}
