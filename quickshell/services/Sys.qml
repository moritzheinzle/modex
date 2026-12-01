pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import "../core"

// Hardware state. Each source polls only while something displays it.
Singleton {
    id: root

    // --- demand flags, set by views via Ui/Settings
    readonly property bool hubOpen: Ui.openId === "hub"
    readonly property bool statsOpen: Ui.openId === "stats"
    readonly property bool wantStats: statsOpen || Settings.has("stats") || Settings.has("cpu") || Settings.has("ram") || Settings.has("disk") || Settings.has("temp") || Ui.openId === "cpu" || Ui.openId === "ram" || Ui.openId === "disk" || Ui.openId === "temp" || (hubOpen && Settings.hubHas("system"))
    readonly property bool wantNet: Settings.has("network") || Ui.openId === "network"
    readonly property bool wantBt: Settings.has("bluetooth") || Ui.openId === "bluetooth"

    // --- cpu / ram
    property int cpu: 0
    property int ram: 0
    property real ramUsedGb: 0
    property real ramTotalGb: 0
    property var cpuHist: []
    property var _prev: [0, 0]
    FileView { id: stat; path: "/proc/stat"; printErrors: false; onLoaded: {
        const p = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        const idle = p[3] + (p[4] || 0), tot = p.reduce((a, b) => a + b, 0);
        if (root._prev[1] > 0 && tot > root._prev[1]) {
            root.cpu = Math.round(100 * (1 - (idle - root._prev[0]) / (tot - root._prev[1])));
            const h = root.cpuHist.concat([root.cpu]); root.cpuHist = h.slice(-60);
        }
        root._prev = [idle, tot];
    } }
    FileView { id: mem; path: "/proc/meminfo"; printErrors: false; onLoaded: {
        const t = text(); const g = k => { const m = t.match(new RegExp(k + ":\\s+(\\d+)")); return m ? Number(m[1]) : 0; };
        const tot = g("MemTotal"), av = g("MemAvailable");
        root.ramTotalGb = tot / 1048576; root.ramUsedGb = (tot - av) / 1048576; root.ram = tot ? Math.round(100 * (tot - av) / tot) : 0;
    } }
    // slow while only the bar shows it, quicker while a panel does
    Timer { interval: root.statsOpen ? 1500 : 3000; repeat: true; running: root.wantStats; triggeredOnStart: true; onTriggered: { stat.reload(); mem.reload(); } }
    // the performance panel: per core, load, swap, disk and top processes from one helper that lives only while it is open
    property var detail: null
    Process {
        running: root.statsOpen
        command: [Settings.modexDir + "/scripts/modex-stats"]
        stdout: SplitParser { onRead: l => { try { const d = JSON.parse(l); if (d && Array.isArray(d.cores)) {
            root.detail = d;
            if (d.disk && d.disk.total > 0) { root.diskTotalGb = d.disk.total; root.diskUsedGb = d.disk.used; root.disk = Math.round(100 * d.disk.used / d.disk.total); }
        } } catch (e) {} } }
    }

    // --- disk (root filesystem) and CPU temperature; both polled only while a module or panel shows them
    property int disk: 0
    property real diskUsedGb: 0
    property real diskTotalGb: 0
    Process { id: dfProc; command: ["df", "-P", "-k", "/"]
        stdout: StdioCollector { onStreamFinished: {
            const f = text.trim().split("\n").pop().trim().split(/\s+/);
            const tot = Number(f[1]), used = Number(f[2]);
            if (tot > 0) { root.diskTotalGb = tot / 1048576; root.diskUsedGb = used / 1048576; root.disk = Math.round(100 * used / tot); }
        } } }
    Timer { interval: 30000; repeat: true; running: root.wantStats && !root.statsOpen && (Settings.has("disk") || root.hubOpen || Ui.openId === "disk"); triggeredOnStart: true; onTriggered: dfProc.running = true }
    property int temp: 0
    property bool hasTemp: false
    property string tempPath: ""
    Process { id: tempFind; running: (Settings.has("temp") || Settings.has("stats") || root.statsOpen) && root.tempPath === ""
        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do n=$(cat $d/name 2>/dev/null); case $n in k10temp|coretemp|zenpower|cpu_thermal|acpitz|amdgpu) [ -r $d/temp1_input ] && { echo $d/temp1_input; exit 0; };; esac; done; exit 1"]
        stdout: SplitParser { onRead: l => { if (l.startsWith("/sys/")) { root.tempPath = l.trim(); root.hasTemp = true; } } } }
    FileView { id: tempFile; path: root.tempPath; printErrors: false; onLoaded: root.temp = Math.round(Number(text().trim()) / 1000) }
    Timer { interval: 4000; repeat: true; running: root.wantStats && root.hasTemp; triggeredOnStart: true; onTriggered: tempFile.reload() }

    // --- battery
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBattery: bat !== null && bat.ready && bat.isPresent && bat.isLaptopBattery
    readonly property int batteryPct: hasBattery ? Math.round(bat.percentage * 100) : 0
    readonly property bool charging: hasBattery && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged)
    readonly property real batteryRaw: hasBattery ? ((charging ? bat.timeToFull : bat.timeToEmpty) || 0) : 0
    readonly property real batterySecs: batteryRaw > 0 && batteryRaw < 172800 ? batteryRaw : 0   // estimates over two days are noise
    readonly property real batteryWatts: hasBattery ? (bat.changeRate || 0) : 0

    // --- audio
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [root.sink] }
    readonly property bool audioReady: sink !== null && sink.audio !== null
    readonly property real volume: audioReady ? sink.audio.volume : 0
    readonly property bool muted: audioReady ? sink.audio.muted : false
    readonly property string sinkName: sink ? (sink.description || sink.name) : ""
    property bool _volInit: false
    onVolumeChanged: { if (_volInit) Island.osd("volume", volGlyph, muted ? "Muted" : "Volume", muted ? 0 : volume); }
    onMutedChanged: { if (_volInit) Island.osd("volume", volGlyph, muted ? "Muted" : "Volume", muted ? 0 : volume); }
    Timer { interval: 1500; running: true; onTriggered: root._volInit = true }

    // --- microphone mute, power and connectivity events (only after start-up has settled)
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.source] }
    readonly property bool micMuted: source !== null && source.audio !== null ? source.audio.muted : false
    function toggleMicMute() { if (source !== null && source.audio !== null) source.audio.muted = !source.audio.muted; }
    onMicMutedChanged: { if (_volInit) Island.osd("mic", micMuted ? "\uf131" : "\uf130", micMuted ? "Microphone muted" : "Microphone on", -1); }
    onChargingChanged: { if (_volInit && hasBattery) Island.osd("power", charging ? "\uf1e6" : "\uf240", charging ? "Plugged in" : "On battery", batteryPct / 100); }
    property bool lowShown: false
    onBatteryPctChanged: {
        if (!_volInit || !hasBattery) return;
        if (batteryPct <= 15 && !charging && !lowShown) { lowShown = true; Island.osd("power", "\uf243", "Battery low", batteryPct / 100); }
        else if (batteryPct > 20 || charging) lowShown = false;
    }
    onNetUpChanged: { if (_volInit) Island.osd("network", "\uf1eb", netUp ? (netName !== "" ? "Connected to " + netName : "Connected") : "Disconnected", -1); }
    property int _btCount: 0
    onBtDevicesChanged: {
        if (_volInit && btDevices.length !== _btCount) Island.osd("bluetooth", "\uf293", btDevices.length > _btCount ? (btDevices[btDevices.length - 1] || "Bluetooth") + " connected" : "Bluetooth device disconnected", -1);
        _btCount = btDevices.length;
    }
    readonly property string volGlyph: muted || volume <= 0 ? "" : volume < 0.5 ? "" : ""
    function setVolume(v) { if (audioReady) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, v)); } }
    function stepVolume(d) { setVolume(volume + d); }
    function toggleMute() { if (audioReady) sink.audio.muted = !sink.audio.muted; }

    // --- brightness: read from /sys/class/backlight, set through logind (no helper needed); brightnessctl only as a fallback
    property bool brightAvail: false
    property real brightness: 0
    property string blName: ""
    property int blMax: 0
    function readBright() { brRead.running = true; }
    Process {
        id: brRead
        command: ["sh", "-c", "d=$(ls -d /sys/class/backlight/* 2>/dev/null | head -n 1); if [ -n \"$d\" ]; then echo \"sys,$(basename \"$d\"),$(cat \"$d/brightness\"),$(cat \"$d/max_brightness\")\"; elif command -v brightnessctl >/dev/null 2>&1; then brightnessctl -m; fi"]
        stdout: StdioCollector { onStreamFinished: {
            const f = text.trim().split(",");
            if (f[0] === "sys" && f.length >= 4 && parseInt(f[3]) > 0) {
                root.blName = f[1]; root.blMax = parseInt(f[3]); root.brightAvail = true; root.brightness = parseInt(f[2]) / root.blMax;
            } else if (f.length >= 5) { root.blName = ""; root.brightAvail = true; root.brightness = parseInt(f[3]) / 100; }
            else root.brightAvail = false;
        } }
    }
    Process { id: brSet }
    Timer { id: brDebounce; interval: 120; onTriggered: {
        const pct = Math.round(root.brightness * 100);
        const raw = root.blMax > 0 ? Math.max(1, Math.round(root.brightness * root.blMax)) : 0;
        brSet.command = ["sh", "-c", "[ \"$2\" -gt 0 ] && busctl call org.freedesktop.login1 /org/freedesktop/login1/session/auto org.freedesktop.login1.Session SetBrightness ssu backlight \"$1\" \"$2\" >/dev/null 2>&1 || brightnessctl -q set \"$3%\" >/dev/null 2>&1",
                         "sh", root.blName, String(raw), String(pct)];
        if (!Connect.fake) brSet.running = true;
    } }
    function setBrightness(v) {
        if (!brightAvail) return;
        brightness = Math.max(0.01, Math.min(1, v));
        brDebounce.restart();
        Island.osd("brightness", "\uf185", "Brightness", brightness);
    }
    function stepBrightness(d) { setBrightness(brightness + d); }
    Component.onCompleted: { readBright(); netProc.running = true; btProc.running = true; }

    // --- network
    property bool netUp: false
    property string netKind: ""        // wifi | ethernet | ""
    property string netName: ""
    property int netSignal: 0
    property bool wifiOn: true
    Process {
        id: netProc
        command: ["sh", "-c", "nmcli -t -e no -f TYPE,STATE,CONNECTION dev; echo '--'; nmcli radio wifi; echo '--'; nmcli -t -f IN-USE,SIGNAL dev wifi list --rescan no"]
        stdout: StdioCollector { onStreamFinished: {
            const parts = text.split("--\n");
            let up = false, kind = "", name = "";
            for (const l of (parts[0] || "").split("\n")) {
                const f = l.split(":");
                if ((f[0] === "wifi" || f[0] === "ethernet") && f[1] === "connected") { up = true; if (kind !== "ethernet") { kind = f[0]; name = f.slice(2).join(":"); } }
            }
            root.netUp = up; root.netKind = kind; root.netName = name;
            root.wifiOn = (parts[1] || "").trim() === "enabled";
            let sig = 0;
            for (const l of (parts[2] || "").split("\n")) if (l.startsWith("*:")) sig = parseInt(l.substring(2)) || 0;
            root.netSignal = sig;
        } }
    }
    // event driven: nmcli monitor reports changes, a short debounce refreshes the state once
    Timer { id: netDebounce; interval: 400; onTriggered: netProc.running = true }
    Process { command: ["nmcli", "monitor"]; running: true; stdout: SplitParser { onRead: l => netDebounce.restart() } }
    Process { id: netSet }
    function setWifi(on) { netSet.command = ["nmcli", "radio", "wifi", on ? "on" : "off"]; netSet.running = true; wifiOn = on; }

    // --- bluetooth
    property bool btOn: false
    property var btDevices: []
    Process {
        id: btProc
        command: ["sh", "-c", "bluetoothctl show; echo '--'; bluetoothctl devices Connected"]
        stdout: StdioCollector { onStreamFinished: {
            const parts = text.split("--\n");
            root.btOn = /Powered: yes/.test(parts[0] || "");
            root.btDevices = (parts[1] || "").split("\n").filter(l => l.startsWith("Device ")).map(l => l.split(" ").slice(2).join(" "));
        } }
    }
    Timer { id: btDebounce; interval: 400; onTriggered: btProc.running = true }
    Process { command: ["bluetoothctl", "--monitor"]; running: true
        stdout: SplitParser { onRead: l => { if (l.indexOf("Connected:") >= 0 || l.indexOf("Powered:") >= 0 || l.indexOf("Device") >= 0) btDebounce.restart(); } } }
    Process { id: btSet }
    function setBt(on) { btSet.command = ["bluetoothctl", "power", on ? "on" : "off"]; btSet.running = true; btOn = on; }
}
