pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Backlight from /sys/class/backlight, set through logind (brightnessctl only as a fallback).
// Read once when something needs it and after every change; nothing polls.
Singleton {
    id: root
    property bool ready: false
    property string reason: "Looking for a backlight"
    property real value: 0
    property string dev: ""
    property int max: 0
    function read() { rd.running = true; }
    Component.onCompleted: read()
    Connections { target: Bus; function onWantBrightnessChanged() { if (Bus.wantBrightness) root.read(); } }
    Process {
        id: rd
        command: ["sh", "-c", "d=$(ls -d /sys/class/backlight/* 2>/dev/null | head -n 1); if [ -n \"$d\" ]; then echo \"sys,$(basename \"$d\"),$(cat \"$d/brightness\"),$(cat \"$d/max_brightness\")\"; elif command -v brightnessctl >/dev/null 2>&1; then brightnessctl -m; fi"]
        stdout: StdioCollector { onStreamFinished: {
            const f = text.trim().split(",");
            if (f[0] === "sys" && f.length >= 4) {
                const cur = parseInt(f[2], 10), max = parseInt(f[3], 10);
                if (!isNaN(cur) && !isNaN(max) && max > 0) { root.dev = f[1]; root.max = max; root.value = Math.max(0.01, Math.min(1, cur / max)); root.ready = true; root.reason = ""; return; }
            } else if (f.length >= 5) {
                const pct = parseInt(f[3], 10);
                if (!isNaN(pct)) { root.dev = ""; root.max = 0; root.value = Math.max(0.01, Math.min(1, pct / 100)); root.ready = true; root.reason = ""; return; }
            }
            root.ready = false; root.reason = "No backlight on this machine";
        } }
    }
    Process { id: setp }
    Timer { id: deb; interval: 120; onTriggered: {
        const raw = root.max > 0 ? Math.max(1, Math.round(root.value * root.max)) : 0;
        setp.command = ["sh", "-c", "[ \"$2\" -gt 0 ] && busctl call org.freedesktop.login1 /org/freedesktop/login1/session/auto org.freedesktop.login1.Session SetBrightness ssu backlight \"$1\" \"$2\" >/dev/null 2>&1 || brightnessctl -q set \"$3%\" >/dev/null 2>&1", "sh", root.dev, String(raw), String(Math.round(root.value * 100))];
        if (Quickshell.env("MODEX_TEST") !== "1") setp.running = true;
    } }
    function set(v) { if (!ready) return; value = Math.max(0.01, Math.min(1, v)); deb.restart(); Bus.gauge("brightness", value); }
    function step(d) { set(value + d); }
}
