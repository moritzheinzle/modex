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

    readonly property var styles: ["islands", "island-only", "connected", "fused", "notch", "frame", "strip", "hairline", "dock"]
    // "fused" (one metaball surface) is not good enough yet: still accepted from old configs, but hidden from the gallery, the layout picker and cycling
    readonly property var pickable: styles.filter(x => x !== "fused")
    readonly property var layoutAlias: ({ tabs: "notch", capsules: "islands" })
    readonly property var materials: ["liquid", "frosted", "solid", "black", "paper", "outline", "bevel", "platinum"]
    readonly property var motions: ["liquid", "snappy", "none"]
    // "windows" (live capture of the windows behind) crashed the shell on screen changes: old configs map to "wallpaper"
    readonly property var refractions: ["off", "wallpaper"]
    readonly property var statusStyles: ["icons", "rings", "bars", "minimal"]
    readonly property var widgetKinds: ["weather", "timer", "math", "system", "card"]
    readonly property var ccTileIds: ["wifi", "bt", "focus", "theme", "night", "power", "mic", "shot", "awake", "display", "weather", "timers", "calendar", "media"]
    readonly property var shapes: ["pill", "round", "soft", "rectangle"]
    readonly property var densities: ["compact", "normal", "roomy"]
    readonly property var builtinPresets: [
        { id: "liquid-islands", name: "Liquid Islands", layout: "islands", theme: "glass", material: "liquid", shape: "pill", density: "normal", dock: false, status: "rings" },
        { id: "liquid-frame", name: "Liquid Frame", layout: "frame", theme: "glass", material: "liquid", shape: "round", density: "normal", dock: false, status: "rings" },
        { id: "liquid-light", name: "Liquid Light", layout: "islands", theme: "glass-light", material: "liquid", shape: "pill", density: "normal", dock: false },
        { id: "black-island", name: "Black Island", layout: "island-only", theme: "midnight", material: "black", shape: "pill", density: "normal", dock: false },
        { id: "black-dock", name: "Black Dock", layout: "dock", theme: "midnight", material: "black", shape: "round", density: "normal", dock: true },
        { id: "paper-islands", name: "Paper Islands", layout: "islands", theme: "paper", material: "paper", shape: "soft", density: "normal", dock: false },
        { id: "paper-frame", name: "Paper Frame", layout: "frame", theme: "paper", material: "paper", shape: "soft", density: "normal", dock: false },
        { id: "sand-round", name: "Sand Round", layout: "islands", theme: "sand", material: "solid", shape: "round", density: "roomy", dock: false },
        { id: "slate-rectangle", name: "Slate Rectangle", layout: "notch", theme: "slate", material: "solid", shape: "rectangle", density: "compact", dock: false },
        { id: "outline-minimal", name: "Outline Minimal", layout: "islands", theme: "obsidian", material: "outline", shape: "soft", density: "compact", dock: false },
        { id: "connected-glass", name: "Connected Glass", layout: "connected", theme: "glass", material: "frosted", shape: "round", density: "normal", dock: false },
        { id: "wallpaper-dock", name: "Wallpaper Dock", layout: "islands", theme: "wallpaper", material: "frosted", shape: "round", density: "normal", dock: true },
        { id: "rings-minimal", name: "Rings Minimal", layout: "islands", theme: "glass", material: "liquid", shape: "pill", density: "normal", dock: false, status: "rings" },
        { id: "bars-minimal", name: "Bars Minimal", layout: "islands", theme: "midnight", material: "black", shape: "pill", density: "compact", dock: false, status: "bars" },
        { id: "retro-blue", name: "Retro Blue", layout: "notch", theme: "retro-blue", material: "bevel", shape: "rectangle", density: "normal", dock: false, motion: "snappy", border: 3 },
        { id: "retro-platinum", name: "Retro Platinum", layout: "frame", theme: "retro-platinum", material: "platinum", shape: "rectangle", density: "normal", dock: false, motion: "snappy", border: 3 },
        { id: "hairline-zen", name: "Hairline Zen", layout: "hairline", theme: "obsidian", material: "solid", shape: "pill", density: "compact", dock: false }]
    readonly property var themeIds: ["glass", "glass-light", "obsidian", "midnight", "paper", "sand", "wallpaper", "slate", "retro-blue", "retro-platinum"]
    readonly property var allModules: ["clock", "workspaces", "stats", "title", "media", "volume", "brightness", "network", "bluetooth", "battery", "cpu", "ram", "disk", "temp", "tray", "notifications", "focus", "ai"]
    readonly property var gaugeKinds: ["volume", "brightness", "battery", "timer", "ai"]
    readonly property var eventKeys: ["volume", "brightness", "mic", "power", "network", "bluetooth", "workspace", "theme", "focus", "notifications"]
    readonly property var eventNames: ({ volume: "Volume and mute", brightness: "Brightness", mic: "Microphone mute", power: "Charging and low battery",
        network: "Wi-Fi", bluetooth: "Bluetooth", workspace: "Workspace change", theme: "Theme change", focus: "Focus timer", notifications: "Notifications" })
    readonly property var allHub: ["calendar", "events", "clipboard", "media", "system", "notifications", "shelf", "ask", "widget"]
    readonly property var moduleNames: ({
        workspaces: "Workspaces", stats: "Performance", title: "Window title", clock: "Clock", media: "Media", volume: "Volume",
        brightness: "Brightness", network: "Network", bluetooth: "Bluetooth", battery: "Battery", cpu: "CPU",
        ram: "Memory", disk: "Disk", temp: "Temperature", tray: "Tray", notifications: "Notifications", focus: "Focus timer", ai: "AI status"
    })
    readonly property var hubNames: ({ calendar: "Calendar", events: "Events & To-do", clipboard: "Clipboard", media: "Media", system: "System", notifications: "Notifications", shelf: "Drop shelf", ask: "Ask", widget: "Pinned widget" })

    readonly property var defaults: ({
        theme: "glass", layout: "islands", material: "liquid", shape: "pill", density: "normal", dock: false, dockAutohide: false, dockPinned: [], userPresets: [], borderWidth: -1, motionStyle: "liquid", topGap: 10, islandWidth: 150, islandScale: 1, spring: 1, notifSeconds: 5, accent: "", scale: 1, radius: -1, animation: 1,
        clock24: true, showSeconds: false,
        left: ["workspaces", "stats", "ai"], center: ["clock"], clockDate: true,
        right: ["tray", "volume", "network", "battery", "notifications"],
        hub: ["calendar", "events", "clipboard", "notifications", "system", "media", "shelf", "ask"],
        refraction: "wallpaper", refractStrength: 0.6, dispersion: 0.35, glassTint: 0.5, blurLook: 0.35,
        statusStyle: "rings", spotlightMerge: true, mediaHover: true, splitOn: true, splitKinds: ["music", "timer", "focus", "ai", "charging", "files"], gauges: [], suggest: ["link", "screenshot", "battery", "calendar", "download"], hubWidget: "", ccTiles: [], ccExpanded: false, focusAllowed: [], focusSleepMute: false, focusSleepDark: true,
        centerRest: "glance", barOpacity: 1, wallpaper: "", ai: { perMinute: 10, perDay: 200 }, osd: true, focusMinutes: 25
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
        const lay = c.layout !== undefined ? c.layout : c.barStyle;
        o.layout = styles.indexOf(lay) >= 0 ? lay : (layoutAlias[lay] || d.layout);
        o.material = materials.indexOf(c.material) >= 0 ? c.material : d.material;
        o.shape = shapes.indexOf(c.shape) >= 0 ? c.shape : d.shape;
        o.density = densities.indexOf(c.density) >= 0 ? c.density : d.density;
        o.dock = bool(c.dock, d.dock) || o.layout === "dock";
        o.borderWidth = Math.round(num(c.borderWidth, -1, 6, d.borderWidth));
        o.motionStyle = motions.indexOf(c.motionStyle) >= 0 ? c.motionStyle : d.motionStyle;
        o.dockAutohide = bool(c.dockAutohide, d.dockAutohide);
        o.dockPinned = Array.isArray(c.dockPinned) ? c.dockPinned.filter(x => typeof x === "string" && x.length < 200).slice(0, 30) : d.dockPinned;
        o.userPresets = Array.isArray(c.userPresets) ? c.userPresets.filter(p => p && typeof p.id === "string" && typeof p.name === "string"
            && styles.indexOf(p.layout) >= 0 && materials.indexOf(p.material) >= 0 && shapes.indexOf(p.shape) >= 0 && densities.indexOf(p.density) >= 0
            && /^[a-z0-9-]{1,32}$/.test(p.theme || "")).slice(0, 20) : [];
        o.accent = (typeof c.accent === "string" && /^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(c.accent)) ? c.accent : "";
        o.scale = num(c.scale, 0.85, 1.3, d.scale);
        o.radius = Math.round(num(c.radius, -1, 28, d.radius));
        o.animation = Math.round(num(c.animation, 0, 2, d.animation));
        o.clock24 = bool(c.clock24, d.clock24);
        o.showSeconds = bool(c.showSeconds, d.showSeconds);
        const seen = [];
        o.left = list(c.left, allModules, d.left, seen);
        if (!Array.isArray(c.center) && Array.isArray(c.right) && c.right.indexOf("clock") >= 0) seen.push("clock");
        o.center = list(c.center, allModules, d.center, seen);
        o.right = list(c.right, allModules, d.right, seen);
        o.hub = list(c.hub, allHub, d.hub, []);
        o.barOpacity = num(c.barOpacity, 0.3, 1, d.barOpacity);
        o.wallpaper = typeof c.wallpaper === "string" ? c.wallpaper : "";
        const a = (c.ai && typeof c.ai === "object") ? c.ai : {};
        o.ai = { perMinute: Math.round(num(a.perMinute, 1, 600, d.ai.perMinute)), perDay: Math.round(num(a.perDay, 1, 100000, d.ai.perDay)) };
        o.osd = bool(c.osd, d.osd);
        o.refraction = c.refraction === "windows" ? "wallpaper" : (refractions.indexOf(c.refraction) >= 0 ? c.refraction : d.refraction);
        o.refractStrength = num(c.refractStrength, 0, 1, d.refractStrength);
        o.dispersion = num(c.dispersion, 0, 1, d.dispersion);
        o.glassTint = num(c.glassTint, 0, 1, d.glassTint);
        o.blurLook = num(c.blurLook, 0, 1, d.blurLook);
        o.statusStyle = statusStyles.indexOf(c.statusStyle) >= 0 ? c.statusStyle : d.statusStyle;
        o.spotlightMerge = bool(c.spotlightMerge, d.spotlightMerge);
        o.mediaHover = bool(c.mediaHover, d.mediaHover);
        o.splitOn = bool(c.splitOn, d.splitOn);
        o.gauges = Array.isArray(c.gauges) ? c.gauges.filter(x => gaugeKinds.indexOf(x) >= 0) : d.gauges;
        o.clockDate = bool(c.clockDate, d.clockDate);
        o.centerRest = c.centerRest === "line" ? "line" : d.centerRest;
        o.suggest = Array.isArray(c.suggest) ? c.suggest.filter(x => d.suggest.indexOf(x) >= 0) : d.suggest;
        o.splitKinds = Array.isArray(c.splitKinds) ? c.splitKinds.filter(x => d.splitKinds.indexOf(x) >= 0) : d.splitKinds;
        o.hubWidget = widgetKinds.indexOf(c.hubWidget) >= 0 ? c.hubWidget : "";
        o.ccExpanded = bool(c.ccExpanded, d.ccExpanded);
        o.focusSleepMute = bool(c.focusSleepMute, d.focusSleepMute);
        o.focusSleepDark = bool(c.focusSleepDark, d.focusSleepDark);
        o.focusAllowed = Array.isArray(c.focusAllowed) ? c.focusAllowed.filter(x => typeof x === "string" && x.length > 0 && x.length < 80).slice(0, 30) : [];
        const seenT = [];
        o.ccTiles = Array.isArray(c.ccTiles) ? c.ccTiles.filter(t => t && typeof t.id === "string" && ccTileIds.indexOf(t.id) >= 0 && seenT.indexOf(t.id) < 0 && (seenT.push(t.id) > 0))
            .map(t => ({ id: t.id, wide: t.wide === true })).slice(0, 20) : null;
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
    readonly property string layout: v.layout
    readonly property string barStyle: v.layout
    readonly property string material: v.material
    readonly property int borderWidth: v.borderWidth
    readonly property string motionStyle: v.motionStyle
    readonly property string shape: v.shape
    readonly property string density: v.density
    readonly property bool dock: v.dock
    readonly property bool dockAutohide: v.dockAutohide
    readonly property var dockPinned: v.dockPinned
    readonly property var userPresets: v.userPresets
    readonly property var allPresets: builtinPresets.concat(userPresets)
    function same(p) { return (p.status || "icons") === statusStyle && (p.motion || "liquid") === motionStyle && (p.border === undefined ? borderWidth < 0 : borderWidth === p.border) && p.layout === layout && p.theme === theme && p.material === material && p.shape === shape && p.density === density && !!p.dock === dock && radius < 0; }
    readonly property var activePreset: { for (const p of allPresets) if (same(p)) return p; return null; }
    readonly property string accent: v.accent
    readonly property real scale: v.scale
    readonly property int radius: v.radius
    readonly property int animation: v.animation
    readonly property bool clock24: v.clock24
    readonly property bool showSeconds: v.showSeconds
    readonly property bool clockDate: v.clockDate
    readonly property string centerRest: v.centerRest     // beside the resting clock: "glance", or "line" (clock only)
    readonly property var left: v.left
    readonly property var center: v.center
    readonly property var right: v.right
    readonly property var hub: v.hub
    readonly property real barOpacity: v.barOpacity
    readonly property string wallpaper: v.wallpaper
    // The wallpaper as a real file path: "~/" is expanded; a path without an extension is accepted when exactly one image with that
    // stem exists next to it. "" while unresolved, so no image ever tries to open a missing file.
    readonly property var imageExt: ["png", "jpg", "jpeg", "webp", "bmp", "gif", "svg", "avif", "jxl"]
    readonly property string wallExpanded: { const w = wallpaper.trim(); return w.startsWith("~/") ? home + w.slice(1) : w; }
    readonly property bool wallHasExt: imageExt.indexOf(wallExpanded.slice(wallExpanded.lastIndexOf(".") + 1).toLowerCase()) >= 0
    property string wallFound: ""
    readonly property string wallpaperFile: wallExpanded === "" ? "" : (wallHasExt ? wallExpanded : (wallFound.startsWith(wallExpanded + ".") ? wallFound : ""))
    function findWall() {
        wallFound = "";
        const w = wallExpanded, i = w.lastIndexOf("/");
        if (w === "" || wallHasExt || !w.startsWith("/") || /[*?\[\]\\]/.test(w.slice(i + 1))) return;
        wallFind.running = false;
        wallFind.hits = [];
        wallFind.command = ["find", w.slice(0, i + 1), "-maxdepth", "1", "-type", "f", "-name", w.slice(i + 1) + ".*"];
        wallFind.running = true;
    }
    onWallExpandedChanged: findWall()
    Process {
        id: wallFind
        property var hits: []
        stdout: SplitParser { onRead: l => { if (root.imageExt.indexOf(l.slice(l.lastIndexOf(".") + 1).toLowerCase()) >= 0) wallFind.hits = wallFind.hits.concat([l]); } }
        onExited: root.wallFound = hits.length === 1 ? hits[0] : ""
    }
    readonly property var ai: v.ai
    readonly property bool osd: v.osd
    readonly property string refraction: v.refraction
    readonly property real refractStrength: v.refractStrength
    readonly property real dispersion: v.dispersion
    readonly property real glassTint: v.glassTint
    readonly property real blurLook: v.blurLook
    readonly property string statusStyle: v.statusStyle
    readonly property bool spotlightMerge: v.spotlightMerge
    readonly property bool mediaHover: v.mediaHover          // hovering the media art in the centre island expands the media card
    readonly property bool splitOn: v.splitOn                // hovering the centre island separates it into one sub-island per activity
    readonly property var splitKinds: v.splitKinds
    readonly property var gauges: v.gauges                   // edge lights, shared with Current
    function setGauge(k, on) { set("gauges", on ? gauges.filter(x => x !== k).concat([k]) : gauges.filter(x => x !== k)); }
    readonly property var suggest: v.suggest                 // kinds of quiet offers, shared with Current
    function setSuggest(k, on) { set("suggest", on ? suggest.filter(x => x !== k).concat([k]) : suggest.filter(x => x !== k)); }
    function setSplitKind(k, on) { set("splitKinds", on ? splitKinds.filter(x => x !== k).concat([k]) : splitKinds.filter(x => x !== k)); }
    readonly property string hubWidget: v.hubWidget
    readonly property bool ccExpanded: v.ccExpanded
    readonly property bool focusSleepMute: v.focusSleepMute
    readonly property bool focusSleepDark: v.focusSleepDark
    readonly property var focusAllowed: v.focusAllowed
    readonly property var ccTiles: v.ccTiles          // null = defaults
    readonly property var ccDefault: ccTileIds.map(id => ({ id: id, wide: ["wifi", "bt", "calendar", "media"].indexOf(id) >= 0 }))
    readonly property var ccList: ccTiles === null ? ccDefault : ccTiles
    readonly property var ccRich: ["weather", "timers", "calendar", "media"]       // shown in the right column of the expanded control center
    function ccSave(list) { set("ccTiles", list.map(t => ({ id: t.id, wide: !!t.wide }))); }
    function ccMove(id, beforeId) {
        if (id === beforeId) return;
        const a = ccList.filter(t => t.id !== id), it = ccList.find(t => t.id === id);
        if (!it) return;
        const i = beforeId ? a.findIndex(t => t.id === beforeId) : -1;
        if (i >= 0) a.splice(i, 0, it); else a.push(it);
        ccSave(a);
    }
    function ccToggleWide(id) { ccSave(ccList.map(t => t.id === id ? { id: t.id, wide: !t.wide } : t)); }
    function ccRemove(id) { ccSave(ccList.filter(t => t.id !== id)); }
    function ccAdd(id) { if (ccTileIds.indexOf(id) >= 0 && !ccList.some(t => t.id === id)) ccSave(ccList.concat([{ id: id, wide: ["wifi", "bt", "calendar", "media"].indexOf(id) >= 0 }])); }
    function ccReset() { resetKeys(["ccTiles"]); }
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

    // undo history of settings changes (bounded)
    property var history: []
    function snap() { history = history.concat([JSON.stringify(cfg)]).slice(-20); }
    function undo() { if (history.length === 0) return false; const h = history.slice(); cfg = JSON.parse(h.pop()); history = h; saveTimer.restart(); return true; }
    function resetKeys(keys) { snap(); const c = Object.assign({}, cfg); for (const k of keys) delete c[k]; cfg = c; saveTimer.restart(); }
    function set(key, value) {
        snap();
        const c = Object.assign({}, cfg);
        c[key] = value;
        cfg = c;
        saveTimer.restart();
    }
    // pin a widget kind to the hub (only the kind is stored) and make sure the hub card exists
    function pinWidget(kind) {
        snap();
        const c = Object.assign({}, cfg);
        c.hubWidget = kind;
        if (kind !== "" && hub.indexOf("widget") < 0) c.hub = hub.concat(["widget"]);
        cfg = c; saveTimer.restart();
    }
    // other ai keys in the file (city, sendContext, local) are kept
    function setAi(key, value) { const old = cfg.ai && typeof cfg.ai === "object" ? cfg.ai : {}; set("ai", Object.assign({}, old, ai, { [key]: value })); }

    function setTheme(id) {
        if (!/^[a-z0-9-]{1,32}$/.test(id)) return;
        const changed = id !== theme;
        set("theme", id);
        checkScript.running = true;
        if (changed && loaded) Island.osd("theme", "", id, -1);
    }
    function cycleTheme() { setTheme(themeIds[(themeIds.indexOf(theme) + 1) % themeIds.length]); }
    function setBarStyle(id) { const l = styles.indexOf(id) >= 0 ? id : layoutAlias[id]; if (l) { const c = Object.assign({}, cfg); c.layout = l; delete c.barStyle; cfg = c; saveTimer.restart(); } }
    function applyPreset(id) {
        snap();
        const p = allPresets.find(x => x.id === id);
        if (!p) return false;
        const c = Object.assign({}, cfg);
        c.layout = p.layout; c.material = p.material; c.shape = p.shape; c.density = p.density; c.dock = !!p.dock; c.radius = -1; c.theme = p.theme; c.motionStyle = p.motion || "liquid"; c.statusStyle = p.status || "icons"; c.borderWidth = p.border === undefined ? -1 : p.border;
        delete c.barStyle;
        const changed = p.theme !== theme;
        cfg = c; saveTimer.restart();
        if (changed) { checkScript.running = true; }
        return true;
    }
    function cyclePreset() { const i = allPresets.findIndex(x => same(x)); return applyPreset(allPresets[(i + 1) % allPresets.length].id); }
    function saveUserPreset(name) {
        const id = (name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "") || "custom").slice(0, 24) + "-" + (userPresets.length + 1);
        set("userPresets", userPresets.concat([{ id: id, name: name.slice(0, 40) || "Custom", layout: layout, theme: theme, material: material, shape: shape, density: density, dock: dock, motion: motionStyle, status: statusStyle, border: borderWidth < 0 ? undefined : borderWidth }]));
    }
    function renameUserPreset(id, name) { set("userPresets", userPresets.map(p => p.id === id ? Object.assign({}, p, { name: name.slice(0, 40) }) : p)); }
    function deleteUserPreset(id) { set("userPresets", userPresets.filter(p => p.id !== id)); }
    function dockPin(id, before) {
        const a = dockPinned.filter(x => x !== id), i = before ? a.indexOf(before) : -1;
        if (i >= 0) a.splice(i, 0, id); else a.push(id);
        set("dockPinned", a);
    }
    function dockUnpin(id) { set("dockPinned", dockPinned.filter(x => x !== id)); }
    function cycleBarStyle() { setBarStyle(pickable[(pickable.indexOf(layout) + 1) % pickable.length]); }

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

    readonly property int schema: 3
    Process { id: writer; stdinEnabled: true; onStarted: { write(root.lastWritten); stdinEnabled = false; } }
    Process { id: mk; command: ["mkdir", "-p", root.configDir]; running: true }
    Process {
        id: checkScript
        command: ["test", "-x", root.themeScript]
        onExited: code => { if (code === 0) applyProc.running = true; }
    }
    readonly property string lookKey: shape + "|" + borderWidth + "|" + material + "|" + radius
    onLookKeyChanged: if (loaded) lookTimer.restart()
    Timer { id: lookTimer; interval: 1200; onTriggered: checkScript.running = true }
    Process { id: applyProc; command: [root.themeScript, "apply", root.theme] }

    property string lastWritten: ""
    Timer {
        id: saveTimer
        interval: 400
        onTriggered: {
            // crash safe: write a temp file next to it, then rename over the real one; schema version kept in the file
            const out = Object.assign({}, root.cfg, { version: root.schema });
            root.lastWritten = JSON.stringify(out, null, 2) + "\n";
            writer.command = ["sh", "-c", "cat > \"$1.tmp\" && mv -f \"$1.tmp\" \"$1\"", "sh", root.configDir + "/shell.json"];
            writer.stdinEnabled = true;
            writer.running = true;
        }
    }
    // One-time layout moves, each applied to files older than its schema (the file then says the current version), so later
    // choices by hand stay. Keys this shell does not know are kept.
    //  2: the clock and the performance stats moved to the left island
    //  3: the clock is back in the centre island (only if it still leads the left one), the window title left the left island
    function migrate(c) {
        const placed = ["left", "center", "right"].filter(k => Array.isArray(c[k]));
        if (Number(c.version) >= schema || placed.length === 0) return c;
        const o = Object.assign({}, c);
        if (!(Number(c.version) >= 2)) {
            const old = ["cpu", "ram", "disk", "temp"];
            let left = Array.isArray(c.left) ? c.left.filter(i => old.indexOf(i) < 0 && i !== "clock" && i !== "stats") : null;
            if (Array.isArray(c.center)) o.center = c.center.filter(i => i !== "clock" && i !== "stats");
            if (Array.isArray(c.right)) o.right = c.right.filter(i => old.indexOf(i) < 0 && i !== "clock" && i !== "stats");
            if (left === null) left = ["workspaces", "title"];
            const at = left.indexOf("workspaces");
            left.splice(at + 1, 0, "stats");
            o.left = ["clock"].concat(left);
        }
        if (Array.isArray(o.left)) {
            const lead = o.left[0] === "clock";
            if (lead) o.center = ["clock"].concat(Array.isArray(o.center) ? o.center.filter(i => i !== "clock") : []);
            o.left = o.left.filter(i => i !== "title" && !(lead && i === "clock"));
        }
        o.version = schema;
        saveTimer.restart();
        return o;
    }
    function parse(t) {
        if (t === lastWritten) return;
        try { const o = JSON.parse(t); cfg = migrate((o && typeof o === "object" && !Array.isArray(o)) ? o : {}); }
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
