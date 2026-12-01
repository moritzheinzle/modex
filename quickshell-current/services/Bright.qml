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
        command: ["sh", "-c", "d=$(ls -d /sys/class/backlight/* 2>/dev/null | head -n 1); [ -n \"$d\" ] && echo \"$(basename \"$d\"),$(cat \"$d/brightness\"),$(cat \"$d/max_brightness\")\""]
        stdout: StdioCollector { onStreamFinished: {
            const f = text.trim().split(",");
            if (f.length >= 3 && parseInt(f[2]) > 0) { root.dev = f[0]; root.max = parseInt(f[2]); root.value = parseInt(f[1]) / root.max; root.ready = true; root.reason = ""; }
            else { root.ready = false; root.reason = "No backlight on this machine"; }
        } }
    }
    Process { id: setp }
    Timer { id: deb; interval: 120; onTriggered: {
        const raw = Math.max(1, Math.round(root.value * root.max));
        setp.command = ["sh", "-c", "busctl call org.freedesktop.login1 /org/freedesktop/login1/session/auto org.freedesktop.login1.Session SetBrightness ssu backlight \"$1\" \"$2\" >/dev/null 2>&1 || brightnessctl -q set \"$3%\" >/dev/null 2>&1", "sh", root.dev, String(raw), String(Math.round(root.value * 100))];
        if (Quickshell.env("MODEX_TEST") !== "1") setp.running = true;
    } }
    function set(v) { if (!ready) return; value = Math.max(0.01, Math.min(1, v)); deb.restart(); Bus.gauge("brightness", value); }
    function step(d) { set(value + d); }
}
