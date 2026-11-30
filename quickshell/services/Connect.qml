pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth
import "../core"

// Backend of the control center: networks, Bluetooth devices, audio devices and apps, outputs, focus
// modes and optional tools. Everything uses argv lists. With MODEX_TEST=1 a fake backend with sample
// data is used and nothing real is changed.
Singleton {
    id: root
    readonly property bool fake: Quickshell.env("MODEX_TEST") === "1"

    // ---- optional tools (tiles are hidden when missing)
    property bool hasNight: fake
    property bool hasProfile: fake
    property bool hasCaffeine: fake
    property string nightTool: ""
    Process { running: !root.fake; command: ["sh", "-c", "for t in wlsunset gammastep; do command -v $t >/dev/null 2>&1 && { echo night:$t; break; }; done; command -v powerprofilesctl >/dev/null 2>&1 && echo profile; command -v systemd-inhibit >/dev/null 2>&1 && echo caffeine"]
        stdout: SplitParser { onRead: l => { if (l.startsWith("night:")) { root.hasNight = true; root.nightTool = l.substring(6); } else if (l === "profile") root.hasProfile = true; else if (l === "caffeine") root.hasCaffeine = true; } } }
    property bool night: false
    Process { id: nightProc; command: [root.nightTool === "gammastep" ? "gammastep" : "wlsunset"] }
    function toggleNight() { if (fake) { night = !night; return; } nightProc.running = !nightProc.running; night = nightProc.running; }
    property bool caffeine: false
    Process { id: cafProc; command: ["systemd-inhibit", "--what=idle", "--who=modex", "--why=keep awake", "sleep", "infinity"] }
    function toggleCaffeine() { if (fake) { caffeine = !caffeine; return; } cafProc.running = !cafProc.running; caffeine = cafProc.running; }
    property string profile: fake ? "balanced" : ""
    Process { id: profGet; command: ["powerprofilesctl", "get"]; running: root.hasProfile && !root.fake; stdout: SplitParser { onRead: l => root.profile = l.trim() } }
    Process { id: profSet }
    function setProfile(p) { profile = p; if (!fake) { profSet.command = ["powerprofilesctl", "set", p]; profSet.running = true; } }

    // ---- Wi-Fi
    property var networks: fake ? [{ ssid: "Sample Home", signal: 82, secure: true, active: true, known: true }, { ssid: "Sample Cafe", signal: 55, secure: false, active: false, known: false },
        { ssid: "Sample Office", signal: 38, secure: true, active: false, known: true }] : []
    property bool scanning: false
    property string wifiMsg: ""
    Process { id: scan; command: ["nmcli", "-t", "-e", "no", "-f", "IN-USE,SIGNAL,SECURITY,SSID", "dev", "wifi", "list", "--rescan", "auto"]
        stdout: StdioCollector { onStreamFinished: {
            const seen = {}, out = [];
            for (const l of text.split("\n")) {
                const f = l.split(":"); if (f.length < 4) continue;
                const ssid = f.slice(3).join(":"); if (ssid === "" || seen[ssid]) continue; seen[ssid] = true;
                out.push({ ssid: ssid, signal: parseInt(f[1]) || 0, secure: f[2] !== "" && f[2] !== "--", active: f[0] === "*", known: false });
            }
            root.networks = out.sort((a, b) => (b.active - a.active) || (b.signal - a.signal)); root.scanning = false; } } }
    function rescan() { if (fake) return; scanning = true; scan.running = true; }
    property var knownNames: fake ? ["Sample Home", "Sample Office"] : []
    Process { id: forgetProc; onExited: root.refreshWifi() }
    function forgetWifi(ssid) {
        if (fake) { knownNames = knownNames.filter(n => n !== ssid); return; }
        if (forgetProc.running || typeof ssid !== "string" || ssid === "") return;
        forgetProc.command = ["nmcli", "connection", "delete", "id", ssid]; forgetProc.running = true;
    }
    Process { id: known; command: ["nmcli", "-t", "-e", "no", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector { onStreamFinished: root.knownNames = text.split("\n").filter(l => l.endsWith(":802-11-wireless")).map(l => l.slice(0, -16)) } }
    // The password goes to nmcli on stdin only (--ask); never into argv, logs, settings or notifications.
    Process { id: conn; stdinEnabled: true; property string pw: ""
        onStarted: {
            if (pw !== "") { write(pw + "\n"); pw = ""; }
            stdinEnabled = false;   // close stdin: nmcli must fail on a further prompt instead of waiting forever
        }
        onExited: (code) => { root.wifiMsg = code === 0 ? "Connected" : "Could not connect"; root.rescan(); } }
    function connectWifi(ssid, password) {
        if (fake) { networks = networks.map(n => Object.assign({}, n, { active: n.ssid === ssid })); return; }
        if (conn.running) return;
        wifiMsg = "Connecting";
        conn.stdinEnabled = true;
        conn.pw = password || "";
        conn.command = ["nmcli", "--ask", "dev", "wifi", "connect", ssid];
        conn.running = true;
    }
    Process { id: disc; onExited: root.rescan() }
    Process { id: wifiDev; command: ["nmcli", "-t", "-e", "no", "-f", "TYPE,STATE,DEVICE", "dev"]
        stdout: StdioCollector { onStreamFinished: {
            for (const l of text.split("\n")) {
                const f = l.split(":");
                if (f[0] === "wifi" && f[1].startsWith("connected")) { disc.command = ["nmcli", "dev", "disconnect", f.slice(2).join(":")]; disc.running = true; return; }
            } } } }
    function disconnectWifi() { if (fake) { networks = networks.map(n => Object.assign({}, n, { active: false })); return; } wifiDev.running = true; }
    function refreshWifi() { if (fake) return; rescan(); known.running = true; }

    // ---- Bluetooth: Quickshell.Bluetooth. Discovery runs only while the Bluetooth page is open.
    property bool btPageOpen: false
    readonly property var btAdapter: fake ? null : Bluetooth.defaultAdapter
    property var fakeBt: [{ mac: "00:00:00:00:00:01", name: "Sample Headphones", connected: true, paired: true, battery: 74 }, { mac: "00:00:00:00:00:02", name: "Sample Keyboard", connected: false, paired: true, battery: -1 },
        { mac: "00:00:00:00:00:03", name: "Sample Speaker", connected: false, paired: false, battery: -1 }]
    readonly property var btList: {
        if (fake) return fakeBt;
        if (!btAdapter) return [];
        return btAdapter.devices.values.filter(d => d.name !== "" || d.paired).map(d => ({ mac: d.address, name: d.name || d.address, connected: d.connected, paired: d.paired, pairing: d.pairing,
            battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1, dev: d })).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name));
    }
    readonly property bool btScanning: fake ? btPageOpen : (btAdapter !== null && btAdapter.discovering)
    Binding { target: root.btAdapter; property: "discovering"; value: root.btPageOpen; when: root.btAdapter !== null && !root.fake && root.btAdapter.enabled }
    function refreshBt() { }
    function btToggle(item, connect) {
        if (fake) { fakeBt = fakeBt.map(d => d.mac === item.mac ? Object.assign({}, d, { connected: connect, paired: true }) : d); return; }
        if (item.dev) { if (connect) item.dev.connect(); else item.dev.disconnect(); }
    }
    function btPair(item) { if (fake) { fakeBt = fakeBt.map(d => d.mac === item.mac ? Object.assign({}, d, { paired: true }) : d); return; } if (item.dev) item.dev.pair(); }
    function btRemove(item) { if (fake) { fakeBt = fakeBt.map(d => d.mac === item.mac ? Object.assign({}, d, { paired: false, connected: false }) : d); return; } if (item.dev) item.dev.forget(); }

    // ---- audio devices and apps
    readonly property var nodes: Pipewire.nodes.values
    readonly property var sinks: fake ? [{ id: "s1", name: "Sample Speakers", node: null }, { id: "s2", name: "Sample HDMI", node: null }]
        : nodes.filter(n => n.isSink && !n.isStream && n.audio).map(n => ({ id: String(n.id), name: n.nickname || n.description || n.name, node: n }))
    readonly property var sources: fake ? [{ id: "m1", name: "Sample Microphone", node: null }]
        : nodes.filter(n => !n.isSink && !n.isStream && n.audio).map(n => ({ id: String(n.id), name: n.nickname || n.description || n.name, node: n }))
    readonly property var streams: fake ? [{ id: "a1", name: "Sample Player", volume: 0.7, node: null }, { id: "a2", name: "Sample Browser", volume: 0.4, node: null }]
        : nodes.filter(n => n.isStream && n.isSink && n.audio).map(n => ({ id: String(n.id), name: (n.properties && n.properties["application.name"]) || n.description || n.name, volume: n.audio.volume, node: n }))
    PwObjectTracker { objects: root.fake ? [] : root.nodes.filter(n => n.audio) }
    property string sampleSink: "s1"
    function setDefaultSink(s) { if (fake) { sampleSink = s.id; return; } if (s.node) Pipewire.preferredDefaultAudioSink = s.node; }
    function setDefaultSource(s) { if (!fake && s.node) Pipewire.preferredDefaultAudioSource = s.node; }
    function setStreamVolume(s, v) { if (!fake && s.node && s.node.audio) s.node.audio.volume = Math.max(0, Math.min(1, v)); }

    // ---- outputs (read with niri msg; every change is temporary and reverts after 10 s unless kept)
    property var outputs: fake ? [
        { name: "SAMPLE-1", scale: 1, mode: "1920x1080@60", curId: "1920x1080@60.000", modes: [{ id: "1920x1080@60.000", w: 1920, h: 1080, hz: 60 }, { id: "1920x1080@144.000", w: 1920, h: 1080, hz: 144 }, { id: "1280x720@60.000", w: 1280, h: 720, hz: 60 }], x: 0, y: 0, lw: 1920, lh: 1080 },
        { name: "SAMPLE-2", scale: 1.5, mode: "2560x1440@120", curId: "2560x1440@120.000", modes: [{ id: "2560x1440@120.000", w: 2560, h: 1440, hz: 120 }, { id: "2560x1440@60.000", w: 2560, h: 1440, hz: 60 }], x: 1920, y: 0, lw: 1706, lh: 960 }] : []
    Process { id: outRead; command: ["niri", "msg", "-j", "outputs"]
        stdout: StdioCollector { onStreamFinished: { try { const o = JSON.parse(text); root.outputs = Object.keys(o).map(k => {
            const e = o[k], ms = Array.isArray(e.modes) ? e.modes.slice(0, 60) : [], cm = (e.current_mode !== undefined && e.current_mode !== null) ? ms[e.current_mode] : null;
            const modes = ms.map(m => ({ id: m.width + "x" + m.height + "@" + (m.refresh_rate / 1000).toFixed(3), w: m.width, h: m.height, hz: Math.round(m.refresh_rate / 100) / 10 }));
            const lg = e.logical || {};
            return { name: k, scale: lg.scale || 1, mode: cm ? cm.width + "x" + cm.height + "@" + Math.round(cm.refresh_rate / 1000) : "", curId: cm ? cm.width + "x" + cm.height + "@" + (cm.refresh_rate / 1000).toFixed(3) : "", modes: modes,
                x: lg.x || 0, y: lg.y || 0, lw: lg.width || 0, lh: lg.height || 0 }; }); } catch (e) {} } } }
    function refreshOutputs() { if (!fake) outRead.running = true; }
    // what changed and how to undo it: { kind: scale|mode|position, name, prev }
    property string pendingOut: ""
    property var pendingUndo: null
    property real prevScale: 1
    property int countdown: 0
    Process { id: outSet; onExited: root.refreshOutputs() }
    function outCmd(kind, name, v) {
        if (kind === "scale") return ["niri", "msg", "output", name, "scale", String(v)];
        if (kind === "mode") return ["niri", "msg", "output", name, "mode", String(v)];
        return ["niri", "msg", "output", name, "position", "set", String(Math.round(v.x)), String(Math.round(v.y))];
    }
    function patchOut(name, p) { outputs = outputs.map(o => o.name === name ? Object.assign({}, o, p) : o); }
    function stage(kind, name, prev, next, patch) {
        if (pendingOut !== "") return false;
        pendingOut = name; pendingUndo = { kind: kind, name: name, prev: prev }; countdown = 10;
        patchOut(name, patch);
        if (!fake) { outSet.command = outCmd(kind, name, next); outSet.running = true; }
        keepTimer.restart();
        return true;
    }
    function applyScale(name, scale) { const cur = outputs.find(o => o.name === name); if (cur && cur.scale !== scale) { prevScale = cur.scale; stage("scale", name, cur.scale, scale, { scale: scale }); } }
    function applyMode(name, id) {
        const cur = outputs.find(o => o.name === name); if (!cur || cur.curId === id || !cur.modes.some(m => m.id === id)) return;
        const m = cur.modes.find(x => x.id === id);
        stage("mode", name, cur.curId, id, { curId: id, mode: m.w + "x" + m.h + "@" + Math.round(m.hz) });
    }
    function applyPosition(name, x, y) {
        const cur = outputs.find(o => o.name === name); if (!cur || (cur.x === Math.round(x) && cur.y === Math.round(y))) return;
        stage("position", name, { x: cur.x, y: cur.y }, { x: x, y: y }, { x: Math.round(x), y: Math.round(y) });
    }
    function keepChanges() { keepTimer.stop(); pendingOut = ""; pendingUndo = null; countdown = 0; }
    function revertChanges() {
        keepTimer.stop();
        const u = pendingUndo;
        if (u) {
            if (u.kind === "scale") patchOut(u.name, { scale: u.prev });
            else if (u.kind === "mode") { const o = outputs.find(x => x.name === u.name), m = o ? o.modes.find(z => z.id === u.prev) : null; patchOut(u.name, { curId: u.prev, mode: m ? m.w + "x" + m.h + "@" + Math.round(m.hz) : "" }); }
            else patchOut(u.name, { x: u.prev.x, y: u.prev.y });
            if (!fake) { outSet.command = outCmd(u.kind, u.name, u.prev); outSet.running = true; }
        }
        pendingOut = ""; pendingUndo = null; countdown = 0;
    }
    Timer { id: keepTimer; interval: 1000; repeat: true; onTriggered: { root.countdown--; if (root.countdown <= 0) root.revertChanges(); } }

    // ---- focus modes: Off | Do not disturb | Work | Sleep. They really differ:
    //   dnd   holds every notification except urgent ones
    //   work  like dnd, but apps on the allowed list still show, and the focus timer starts
    //   sleep like dnd, dims the shell via a dark theme (if enabled) and mutes sounds (only if the user enabled that)
    property string focusMode: "off"
    property int focusEndMin: 0            // auto-end after N minutes, 0 = until switched off
    property real focusEndAt: 0
    property string preTheme: ""
    property bool mutedByFocus: false
    readonly property var darkPair: ({ "glass-light": "glass", paper: "obsidian", sand: "midnight", "retro-platinum": "midnight" })
    function setFocusMode(m) {
        if (["off", "dnd", "work", "sleep"].indexOf(m) < 0) return;
        const prev = focusMode;
        focusMode = m; Notifs.mode = m; Notifs.dnd = m !== "off";
        if (m === "work") { if (!Focus.running) Focus.toggle(); } else if (Focus.running || Focus.done) Focus.reset();
        if (m === "sleep" && prev !== "sleep") {
            if (Settings.focusSleepDark && Theme.light) { preTheme = Settings.theme; Settings.setTheme(darkPair[Settings.theme] || "obsidian"); }
            if (Settings.focusSleepMute && !Sys.muted) { mutedByFocus = true; if (!fake) Sys.toggleMute(); }
        } else if (prev === "sleep" && m !== "sleep") {
            if (preTheme !== "") { Settings.setTheme(preTheme); preTheme = ""; }
            if (mutedByFocus) { mutedByFocus = false; if (!fake && Sys.muted) Sys.toggleMute(); }
        }
        focusEndAt = (m !== "off" && focusEndMin > 0) ? Date.now() + focusEndMin * 60000 : 0;
    }
    function setFocusEnd(min) { focusEndMin = min; focusEndAt = (focusMode !== "off" && min > 0) ? Date.now() + min * 60000 : 0; }
    Timer { interval: 15000; repeat: true; running: root.focusEndAt > 0; onTriggered: if (Date.now() >= root.focusEndAt) root.setFocusMode("off") }
    // switching quiet mode elsewhere (hub toggle) keeps the mode label honest
    Connections { target: Notifs
        function onDndChanged() { if (!Notifs.dnd && root.focusMode !== "off") root.setFocusMode("off"); else if (Notifs.dnd && root.focusMode === "off") { root.focusMode = "dnd"; Notifs.mode = "dnd"; } } }
}
