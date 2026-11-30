pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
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
    property var knownNames: []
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

    // ---- Bluetooth
    property var btList: fake ? [{ mac: "00:00:00:00:00:01", name: "Sample Headphones", connected: true, paired: true, battery: 74 }, { mac: "00:00:00:00:00:02", name: "Sample Keyboard", connected: false, paired: true, battery: -1 },
        { mac: "00:00:00:00:00:03", name: "Sample Speaker", connected: false, paired: false, battery: -1 }] : []
    Process { id: btAll; command: ["sh", "-c", "bluetoothctl devices; echo '--'; bluetoothctl devices Paired; echo '--'; bluetoothctl devices Connected"]
        stdout: StdioCollector { onStreamFinished: {
            const parts = text.split("--\n").map(p => p.split("\n").filter(l => l.startsWith("Device ")));
            const mac = l => l.split(" ")[1], name = l => l.split(" ").slice(2).join(" ");
            const paired = parts[1] ? parts[1].map(mac) : [], con = parts[2] ? parts[2].map(mac) : [];
            root.btList = (parts[0] || []).map(l => ({ mac: mac(l), name: name(l), connected: con.indexOf(mac(l)) >= 0, paired: paired.indexOf(mac(l)) >= 0, battery: -1 }))
                .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired)); } } }
    function refreshBt() { if (!fake) btAll.running = true; }
    Process { id: btAct; onExited: root.refreshBt() }
    function btToggle(mac, connect) {
        if (fake) { btList = btList.map(d => d.mac === mac ? Object.assign({}, d, { connected: connect, paired: true }) : d); return; }
        btAct.command = ["bluetoothctl", connect ? "connect" : "disconnect", mac]; btAct.running = true;
    }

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

    // ---- outputs (read with niri msg; scale changes are temporary and revert unless kept)
    property var outputs: fake ? [{ name: "SAMPLE-1", scale: 1, mode: "1920x1080@60", refresh: 60 }, { name: "SAMPLE-2", scale: 1.5, mode: "2560x1440@120", refresh: 120 }] : []
    Process { id: outRead; command: ["niri", "msg", "-j", "outputs"]
        stdout: StdioCollector { onStreamFinished: { try { const o = JSON.parse(text); root.outputs = Object.keys(o).map(k => ({ name: k, scale: o[k].logical ? o[k].logical.scale : 1,
            mode: o[k].modes && o[k].current_mode !== undefined ? o[k].modes[o[k].current_mode].width + "x" + o[k].modes[o[k].current_mode].height + "@" + Math.round(o[k].modes[o[k].current_mode].refresh_rate / 1000) : "", refresh: 0 })); } catch (e) {} } } }
    function refreshOutputs() { if (!fake) outRead.running = true; }
    property string pendingOut: ""
    property real prevScale: 1
    property int countdown: 0
    Process { id: outSet; onExited: root.refreshOutputs() }
    function applyScale(name, scale) {
        const cur = outputs.find(o => o.name === name); if (!cur || pendingOut !== "") return;
        pendingOut = name; prevScale = cur.scale; countdown = 10;
        outputs = outputs.map(o => o.name === name ? Object.assign({}, o, { scale: scale }) : o);
        if (!fake) { outSet.command = ["niri", "msg", "output", name, "scale", String(scale)]; outSet.running = true; }
        keepTimer.restart();
    }
    function keepChanges() { keepTimer.stop(); pendingOut = ""; countdown = 0; }
    function revertChanges() {
        keepTimer.stop();
        outputs = outputs.map(o => o.name === pendingOut ? Object.assign({}, o, { scale: prevScale }) : o);
        if (!fake) { outSet.command = ["niri", "msg", "output", pendingOut, "scale", String(prevScale)]; outSet.running = true; }
        pendingOut = ""; countdown = 0;
    }
    Timer { id: keepTimer; interval: 1000; repeat: true; onTriggered: { root.countdown--; if (root.countdown <= 0) root.revertChanges(); } }

    // ---- focus modes
    property string focusMode: Notifs.dnd ? "dnd" : "off"
    function setFocusMode(m) {
        if (m === "off") { Notifs.dnd = false; Focus.reset(); }
        else { Notifs.dnd = true; if (m === "work") { if (!Focus.running) Focus.toggle(); } else { if (Focus.running) Focus.toggle(); } }
        focusMode = m;
    }
}
