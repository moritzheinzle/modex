pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// One source of truth for ~/.config/modex/shell.json. Every key is validated;
// unknown keys are kept and written back untouched.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string configDir: Quickshell.env("MODEX_CONFIG_DIR") || (home + "/.config/modex")
    readonly property string stateDir: Quickshell.env("MODEX_STATE_DIR") || (home + "/.local/state/modex")
    readonly property string modexDir: Quickshell.env("MODEX_ROOT") || (home + "/modex")
    readonly property string aiDir: Quickshell.env("MODEX_AI_DIR") || (modexDir + "/ai")
    readonly property string uvPath: home + "/.local/bin/uv"
    readonly property string themeScript: modexDir + "/scripts/modex-theme"

    readonly property var styles: ["tabs", "frame", "islands", "strip", "hairline"]
    readonly property var themeIds: ["glass", "glass-light", "obsidian", "midnight", "paper", "sand", "wallpaper"]
    readonly property var allModules: ["workspaces", "title", "clock", "media", "volume", "brightness", "network", "bluetooth", "battery", "cpu", "ram", "tray", "notifications", "focus", "ai"]
    readonly property var eventKeys: ["volume", "brightness", "mic", "power", "network", "bluetooth", "workspace", "theme", "focus", "notifications"]
    readonly property var eventNames: ({ volume: "Volume and mute", brightness: "Brightness", mic: "Microphone mute", power: "Charging and low battery",
        network: "Wi-Fi", bluetooth: "Bluetooth", workspace: "Workspace change", theme: "Theme change", focus: "Focus timer", notifications: "Notifications" })
    readonly property var allHub: ["calendar", "media", "system", "notifications", "shelf", "ask"]
    readonly property var moduleNames: ({
        workspaces: "Workspaces", title: "Window title", clock: "Clock", media: "Media", volume: "Volume",
        brightness: "Brightness", network: "Network", bluetooth: "Bluetooth", battery: "Battery", cpu: "CPU",
        ram: "Memory", tray: "Tray", notifications: "Notifications", focus: "Focus timer", ai: "AI status"
    })
    readonly property var hubNames: ({ calendar: "Calendar", media: "Media", system: "System", notifications: "Notifications", shelf: "Drop shelf", ask: "Ask" })

    readonly property var defaults: ({
        theme: "obsidian", barStyle: "islands", topGap: 10, islandWidth: 150, islandScale: 1, spring: 1, notifSeconds: 5, accent: "", scale: 1, radius: -1, animation: 1,
        clock24: true, showSeconds: false,
        left: ["workspaces", "title"], center: ["clock"],
        right: ["tray", "volume", "network", "battery", "notifications"],
        hub: ["ask", "calendar", "notifications", "system", "media", "shelf"],
        barOpacity: 1, wallpaper: "", ai: { perMinute: 10, perDay: 200 }, osd: true, focusMinutes: 25
    })

    property var cfg: ({})
    property bool loaded: false

    function num(x, lo, hi, d) { const n = Number(x); return (isFinite(n) && x !== null && x !== "" && x !== true && x !== false) ? Math.min(hi, Math.max(lo, n)) : d; }
    function bool(x, d) { return typeof x === "boolean" ? x : d; }
    function list(x, allowed, d, seen) {
        if (!Array.isArray(x)) return d.filter(i => seen.indexOf(i) < 0).map(i => { seen.push(i); return i; });
        const out = [];
        for (const i of x) if (allowed.indexOf(i) >= 0 && seen.indexOf(i) < 0) { out.push(i); seen.push(i); }
        return out;
    }
    function normalize(c) {
        const d = defaults;
        const o = {};
        o.theme = (typeof c.theme === "string" && /^[a-z0-9-]{1,32}$/.test(c.theme)) ? c.theme : d.theme;
        o.barStyle = styles.indexOf(c.barStyle) >= 0 ? c.barStyle : d.barStyle;
        o.accent = (typeof c.accent === "string" && /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(c.accent)) ? c.accent : "";
        o.scale = num(c.scale, 0.85, 1.3, d.scale);
        o.radius = Math.round(num(c.radius, -1, 28, d.radius));
        o.animation = Math.round(num(c.animation, 0, 2, d.animation));
        o.clock24 = bool(c.clock24, d.clock24);
        o.showSeconds = bool(c.showSeconds, d.showSeconds);
        const seen = [];
        o.left = list(c.left, allModules, d.left, seen);
        o.center = list(c.center, allModules, d.center, seen);
        o.right = list(c.right, allModules, d.right, seen);
        o.hub = list(c.hub, allHub, d.hub, []);
        o.barOpacity = num(c.barOpacity, 0.3, 1, d.barOpacity);
        o.wallpaper = typeof c.wallpaper === "string" ? c.wallpaper : "";
        const a = (c.ai && typeof c.ai === "object") ? c.ai : {};
        o.ai = { perMinute: Math.round(num(a.perMinute, 1, 600, d.ai.perMinute)), perDay: Math.round(num(a.perDay, 1, 100000, d.ai.perDay)) };
        o.osd = bool(c.osd, d.osd);
        o.topGap = Math.round(num(c.topGap, 0, 24, d.topGap));
        o.islandWidth = Math.round(num(c.islandWidth, 100, 260, d.islandWidth));
        o.islandScale = num(c.islandScale, 0.8, 1.3, d.islandScale);
        o.spring = num(c.spring, 0.5, 2, d.spring);
        o.notifSeconds = Math.round(num(c.notifSeconds, 2, 20, d.notifSeconds));
        const ev = (c.events && typeof c.events === "object") ? c.events : {};
        o.events = {};
        for (const k of eventKeys) o.events[k] = bool(ev[k], true);
        o.focusMinutes = Math.round(num(c.focusMinutes, 1, 180, d.focusMinutes));
        return o;
    }
    readonly property var v: normalize(cfg)

    readonly property string theme: v.theme
    readonly property string barStyle: v.barStyle
    readonly property string accent: v.accent
    readonly property real scale: v.scale
    readonly property int radius: v.radius
    readonly property int animation: v.animation
    readonly property bool clock24: v.clock24
    readonly property bool showSeconds: v.showSeconds
    readonly property var left: v.left
    readonly property var center: v.center
    readonly property var right: v.right
    readonly property var hub: v.hub
    readonly property real barOpacity: v.barOpacity
    readonly property string wallpaper: v.wallpaper
    readonly property var ai: v.ai
    readonly property bool osd: v.osd
    readonly property int topGap: v.topGap
    readonly property int islandWidth: v.islandWidth
    readonly property real islandScale: v.islandScale
    readonly property real spring: v.spring
    readonly property int notifSeconds: v.notifSeconds
    readonly property var events: v.events
    function eventOn(k) { return osd && events[k] !== false; }
    function setEvent(k, on) { set("events", Object.assign({}, events, { [k]: on })); }
    readonly property int focusMinutes: v.focusMinutes

    function has(id) { return left.indexOf(id) >= 0 || center.indexOf(id) >= 0 || right.indexOf(id) >= 0; }
    function hubHas(id) { return hub.indexOf(id) >= 0; }

    function set(key, value) {
        const c = Object.assign({}, cfg);
        c[key] = value;
        cfg = c;
        saveTimer.restart();
    }
    function setAi(key, value) { set("ai", Object.assign({}, ai, { [key]: value })); }

    function setTheme(id) {
        if (!/^[a-z0-9-]{1,32}$/.test(id)) return;
        const changed = id !== theme;
        set("theme", id);
        checkScript.running = true;
        if (changed && loaded) Island.osd("theme", "", id, -1);
    }
    function cycleTheme() { setTheme(themeIds[(themeIds.indexOf(theme) + 1) % themeIds.length]); }
    function setBarStyle(id) { if (styles.indexOf(id) >= 0) set("barStyle", id); }
    function cycleBarStyle() { setBarStyle(styles[(styles.indexOf(barStyle) + 1) % styles.length]); }

    // Module placement: where = "left" | "center" | "right" | "" (hidden)
    function placeOf(id) { return left.indexOf(id) >= 0 ? "left" : center.indexOf(id) >= 0 ? "center" : right.indexOf(id) >= 0 ? "right" : ""; }
    function place(id, where) {
        const c = Object.assign({}, cfg);
        for (const k of ["left", "center", "right"]) c[k] = v[k].filter(i => i !== id);
        if (where) c[where] = c[where].concat([id]);
        cfg = c; saveTimer.restart();
    }
    function nudge(id, dir) {
        const w = placeOf(id); if (!w) return;
        const a = v[w].slice(), i = a.indexOf(id), j = i + dir;
        if (j < 0 || j >= a.length) return;
        a.splice(i, 1); a.splice(j, 0, id);
        set(w, a);
    }
    // Drag and drop reorder: put `id` into lane `where` before `beforeId` (or at the end).
    function moveModule(id, where, beforeId) {
        if (id === beforeId || allModules.indexOf(id) < 0) return;
        const c = Object.assign({}, cfg);
        for (const k of ["left", "center", "right"]) c[k] = v[k].filter(i => i !== id);
        if (where) {
            const a = c[where].slice(), i = beforeId ? a.indexOf(beforeId) : -1;
            if (i >= 0) a.splice(i, 0, id); else a.push(id);
            c[where] = a;
        }
        cfg = c; saveTimer.restart();
    }
    function moveHub(id, beforeId) {
        if (id === beforeId || allHub.indexOf(id) < 0) return;
        const a = hub.filter(i => i !== id), i = beforeId ? a.indexOf(beforeId) : -1;
        if (i >= 0) a.splice(i, 0, id); else a.push(id);
        set("hub", a);
    }
    function hubHide(id) { set("hub", hub.filter(i => i !== id)); }
    function hubToggle(id) { set("hub", hubHas(id) ? hub.filter(i => i !== id) : hub.concat([id])); }
    function hubNudge(id, dir) {
        const a = hub.slice(), i = a.indexOf(id), j = i + dir;
        if (i < 0 || j < 0 || j >= a.length) return;
        a.splice(i, 1); a.splice(j, 0, id);
        set("hub", a);
    }

    Process { id: mk; command: ["mkdir", "-p", root.configDir]; running: true }
    Process {
        id: checkScript
        command: ["test", "-x", root.themeScript]
        onExited: code => { if (code === 0) applyProc.running = true; }
    }
    Process { id: applyProc; command: [root.themeScript, "apply", root.theme] }

    property string lastWritten: ""
    Timer {
        id: saveTimer
        interval: 400
        onTriggered: {
            root.lastWritten = JSON.stringify(root.cfg, null, 2) + "\n";
            file.setText(root.lastWritten);
        }
    }
    function parse(t) {
        if (t === lastWritten) return;
        try { const o = JSON.parse(t); cfg = (o && typeof o === "object" && !Array.isArray(o)) ? o : {}; }
        catch (e) { console.warn("modex: shell.json is not valid JSON, keeping previous settings"); }
        loaded = true;
    }
    FileView {
        id: file
        path: root.configDir + "/shell.json"
        watchChanges: true
        printErrors: false
        onLoaded: if (!saveTimer.running) root.parse(text())
        onFileChanged: if (!saveTimer.running) reload()
        onLoadFailed: root.loaded = true
    }
}
