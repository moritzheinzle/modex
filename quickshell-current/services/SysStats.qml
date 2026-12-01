pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Demand-driven system telemetry & power actions. Zero polling while pollActive is false.
Singleton {
    id: root
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"
    property bool pollActive: false
    property int cpu: 0
    property int ram: 0
    property real ramUsedGb: 0
    property real ramTotalGb: 0
    property int temp: 0
    property bool hasTemp: false
    property string tempPath: ""

    property var _prev: [0, 0]
    property bool _armed: false
    property bool _tempSearched: false

    onPollActiveChanged: {
        if (pollActive) {
            const first = !_armed;
            _armed = true;
            if (!_tempSearched) {
                _tempSearched = true;
                tempFind.running = true;
            }
            if (!first) sample();
        } else {
            warmupT.stop();
            _prev = [0, 0];
        }
    }

    function sample() {
        if (!_armed) return;
        stat.reload();
        mem.reload();
        if (hasTemp && tempPath !== "") tempFile.reload();
    }

    function lock() {
        if (test) return;
        Quickshell.execDetached([
            "sh", "-c",
            "command -v swaylock >/dev/null 2>&1 && exec swaylock; command -v hyprlock >/dev/null 2>&1 && exec hyprlock; exec loginctl lock-session"
        ]);
    }

    function sleep() {
        if (test) return;
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function reboot() {
        if (test) return;
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function poweroff() {
        if (test) return;
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    FileView {
        id: stat
        path: root._armed ? "/proc/stat" : ""
        printErrors: false
        onLoaded: {
            const line = text().split("\n")[0];
            if (!line) return;
            const p = line.trim().split(/\s+/).slice(1).map(Number);
            if (p.length < 4 || isNaN(p[0])) return;
            const idle = p[3] + (p[4] || 0);
            const tot = p.reduce((a, b) => a + (isFinite(b) ? b : 0), 0);
            if (root._prev[1] > 0 && tot > root._prev[1]) {
                const raw = Math.round(100 * (1 - (idle - root._prev[0]) / (tot - root._prev[1])));
                root.cpu = Math.max(0, Math.min(100, raw));
            } else if (root.pollActive && root._prev[1] === 0) {
                warmupT.restart();
            }
            root._prev = [idle, tot];
        }
    }

    FileView {
        id: mem
        path: root._armed ? "/proc/meminfo" : ""
        printErrors: false
        onLoaded: {
            const t = text();
            const g = k => { const m = t.match(new RegExp(k + ":\\s+(\\d+)")); return m ? Number(m[1]) : 0; };
            const tot = g("MemTotal");
            let av = g("MemAvailable");
            if (av <= 0) av = g("MemFree") + g("Buffers") + g("Cached");
            if (tot > 0) {
                root.ramTotalGb = tot / 1048576;
                root.ramUsedGb = Math.max(0, tot - av) / 1048576;
                root.ram = Math.max(0, Math.min(100, Math.round(100 * (tot - av) / tot)));
            }
        }
    }

    Process {
        id: tempFind
        command: [
            "sh", "-c",
            "for want in k10temp coretemp zenpower cpu_thermal acpitz amdgpu; do " +
            "for d in /sys/class/hwmon/hwmon*; do [ -r \"$d/name\" ] || continue; n=$(cat \"$d/name\" 2>/dev/null); " +
            "[ \"$n\" = \"$want\" ] && [ -r \"$d/temp1_input\" ] && { echo \"$d/temp1_input\"; exit 0; }; done; done; " +
            "for f in /sys/class/hwmon/hwmon*/temp1_input /sys/class/thermal/thermal_zone*/temp; do " +
            "[ -r \"$f\" ] && { echo \"$f\"; exit 0; }; done; exit 1"
        ]
        stdout: SplitParser {
            onRead: l => {
                const s = l.trim();
                if (s.startsWith("/sys/")) {
                    root.tempPath = s;
                    root.hasTemp = true;
                }
            }
        }
    }

    FileView {
        id: tempFile
        path: root.tempPath
        printErrors: false
        onLoaded: {
            const v = Number(text().trim());
            if (isFinite(v) && v > -100000) {
                root.temp = v > 1000 ? Math.round(v / 1000) : Math.round(v);
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.pollActive
        onTriggered: root.sample()
    }

    Timer {
        id: warmupT
        interval: 250
        repeat: false
        onTriggered: if (root.pollActive) stat.reload()
    }
}
