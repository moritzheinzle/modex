pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire

Singleton {
    id: root

    property int cpuPercent: 0
    property int ramPercent: 0
    property var cpuHistory: [8, 12, 10, 14, 11, 15, 13, 12]
    property int batteryPercent: 100
    property bool batteryCharging: false
    property bool hasBattery: false
    property string wifiSsid: ""
    property int wifiSignal: 0
    property bool wifiConnected: false
    property bool wifiEnabled: true
    property bool bluetoothEnabled: false
    property int volumePercent: 50
    property bool volumeMuted: false
    property string osdIcon: "󰕾"
    property string osdLabel: "Volume"
    property int osdValue: 50

    signal osdTriggered()

    property bool _initialVolumeLoaded: false

    // Previous CPU counters for calculating delta percentage
    property real _prevIdle: 0
    property real _prevTotal: 0

    Component.onCompleted: {
        statsTimer.triggered();
        wifiTimer.triggered();
        updateBattery();
    }

    Timer {
        id: statsTimer
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: statsProc.running = true
    }

    Process {
        id: statsProc
        // Reads /proc/stat and /proc/meminfo in one sh command
        command: ["sh", "-c", "head -n 1 /proc/stat && grep -E 'MemTotal|MemAvailable' /proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const lines = text.trim().split("\n");
                    if (lines.length > 0) {
                        // Parse /proc/stat cpu line: cpu  user nice system idle iowait irq softirq steal
                        const parts = lines[0].trim().split(/\s+/);
                        if (parts[0] === "cpu" && parts.length >= 8) {
                            const user = parseFloat(parts[1]);
                            const nice = parseFloat(parts[2]);
                            const system = parseFloat(parts[3]);
                            const idle = parseFloat(parts[4]);
                            const iowait = parseFloat(parts[5]);
                            const irq = parseFloat(parts[6]);
                            const softirq = parseFloat(parts[7]);
                            const steal = parts.length > 8 ? parseFloat(parts[8]) : 0;

                            const idleDelta = idle + iowait;
                            const nonIdleDelta = user + nice + system + irq + softirq + steal;
                            const totalDelta = idleDelta + nonIdleDelta;

                            if (root._prevTotal > 0) {
                                const totalDiff = totalDelta - root._prevTotal;
                                const idleDiff = idleDelta - root._prevIdle;
                                if (totalDiff > 0) {
                                    const cpu = Math.round(100.0 * (totalDiff - idleDiff) / totalDiff);
                                    root.cpuPercent = Math.max(0, Math.min(100, cpu));

                                    let hist = root.cpuHistory.slice();
                                    hist.push(root.cpuPercent);
                                    if (hist.length > 12) hist.shift();
                                    root.cpuHistory = hist;
                                }
                            }
                            root._prevIdle = idleDelta;
                            root._prevTotal = totalDelta;
                        }
                    }

                    let memTotal = 0;
                    let memAvailable = 0;
                    for (let i = 1; i < lines.length; i++) {
                        const l = lines[i];
                        if (l.indexOf("MemTotal:") === 0) {
                            const p = l.split(/\s+/);
                            if (p.length >= 2) memTotal = parseFloat(p[1]);
                        } else if (l.indexOf("MemAvailable:") === 0) {
                            const p = l.split(/\s+/);
                            if (p.length >= 2) memAvailable = parseFloat(p[1]);
                        }
                    }

                    if (memTotal > 0 && memAvailable > 0) {
                        const used = memTotal - memAvailable;
                        const ram = Math.round(100.0 * used / memTotal);
                        root.ramPercent = Math.max(0, Math.min(100, ram));
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        id: wifiTimer
        interval: 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: wifiProc.running = true
    }

    Process {
        id: wifiProc
        command: ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL", "dev", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const lines = text.trim().split("\n");
                    let connected = false;
                    let ssid = "";
                    let signal = 0;
                    for (let i = 0; i < lines.length; i++) {
                        const parts = lines[i].split(":");
                        if (parts.length >= 3 && parts[0] === "yes") {
                            connected = true;
                            ssid = parts[1];
                            signal = parseInt(parts[2]) || 0;
                            break;
                        }
                    }
                    root.wifiConnected = connected;
                    root.wifiSsid = ssid;
                    root.wifiSignal = signal;
                } catch (e) {
                    root.wifiConnected = false;
                    root.wifiSsid = "";
                    root.wifiSignal = 0;
                }
            }
        }
    }

    // UPower battery binding
    Connections {
        target: UPower.displayDevice
        function onIsPresentChanged() { updateBattery(); }
        function onPercentageChanged() { updateBattery(); }
        function onStateChanged() { updateBattery(); }
    }

    function updateBattery() {
        const dev = UPower.displayDevice;
        if (dev && dev.isPresent) {
            root.hasBattery = true;
            root.batteryPercent = Math.round((dev.percentage || 0) * 100);
            // UPower state: 1 = Charging, 2 = Discharging, 4 = FullyCharged
            root.batteryCharging = (dev.state === 1 || dev.state === 4);
        } else {
            root.hasBattery = false;
        }
    }

    // Pipewire audio binding
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    readonly property var audioSink: Pipewire.defaultAudioSink?.audio

    onAudioSinkChanged: {
        updateAudioState();
    }

    Connections {
        target: Pipewire.defaultAudioSink?.audio ?? null
        enabled: target !== null
        ignoreUnknownSignals: true
        function onVolumeChanged() { root.updateAudioState(); }
        function onMutedChanged() { root.updateAudioState(); }
    }

    function updateAudioState() {
        if (!Pipewire.defaultAudioSink || !Pipewire.defaultAudioSink.audio) return;
        const audio = Pipewire.defaultAudioSink.audio;
        const vol = Math.round((audio.volume || 0) * 100);
        const muted = !!audio.muted;

        const changed = (vol !== root.volumePercent || muted !== root.volumeMuted);
        root.volumePercent = vol;
        root.volumeMuted = muted;
        root.osdValue = vol;
        root.osdIcon = muted ? "󰝟" : (vol > 66 ? "󰕾" : (vol > 33 ? "󰖀" : "󰕿"));
        root.osdLabel = "Volume";

        if (root._initialVolumeLoaded && changed) {
            root.osdTriggered();
        }
        root._initialVolumeLoaded = true;
    }

    Process {
        id: volumeProc
    }

    Process {
        id: toggleProc
        onExited: {
            wifiTimer.triggered();
            btStatusProc.running = true;
        }
    }

    Process {
        id: btStatusProc
        command: ["sh", "-c", "bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.bluetoothEnabled = (text.trim() === "1");
            }
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: btStatusProc.running = true
    }

    function setVolume(percent) {
        const clamped = Math.max(0, Math.min(100, Math.round(percent)));
        root.volumePercent = clamped;
        volumeProc.command = ["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", (clamped / 100.0).toFixed(2)];
        volumeProc.running = true;
    }

    function adjustVolume(deltaPercent) {
        volumeProc.command = ["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", Math.abs(deltaPercent) + "%" + (deltaPercent >= 0 ? "+" : "-")];
        volumeProc.running = true;
    }

    function toggleMute() {
        volumeProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"];
        volumeProc.running = true;
    }

    function toggleWifi() {
        const next = !root.wifiConnected;
        root.wifiEnabled = next;
        toggleProc.command = ["nmcli", "radio", "wifi", next ? "on" : "off"];
        toggleProc.running = true;
    }

    function toggleBluetooth() {
        const next = !root.bluetoothEnabled;
        root.bluetoothEnabled = next;
        toggleProc.command = ["bluetoothctl", "power", next ? "on" : "off"];
        toggleProc.running = true;
    }
}
