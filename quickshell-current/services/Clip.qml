pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lightweight Wayland clipboard history: polls wl-paste every 2.5s (skipped in MODEX_TEST=1).
Singleton {
    id: root
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"
    readonly property bool ready: true
    property var items: []
    property string _lastSeen: ""

    function record(raw) {
        if (typeof raw !== "string" || raw.length === 0 || raw.trim() === "" || raw.length > 500) return;
        if (raw === _lastSeen) return;
        _lastSeen = raw;
        items = [raw].concat(items.filter(x => x !== raw)).slice(0, 15);
    }

    function poll() {
        if (test || proc.running) return;
        proc.running = true;
    }

    function copy(text) {
        const s = String(text || "");
        if (s === "") return;
        _lastSeen = s;
        items = [s].concat(items.filter(x => x !== s)).slice(0, 15);
        if (!test) Quickshell.execDetached(["wl-copy", "--", s]);
    }

    function remove(idx) {
        if (idx < 0 || idx >= items.length) return;
        items = items.filter((_, i) => i !== idx);
    }

    function clear() {
        items = [];
    }

    Process {
        id: proc
        command: ["wl-paste", "--no-newline"]
        stdout: StdioCollector {
            onStreamFinished: root.record(text)
        }
        stderr: StdioCollector {}
    }

    Timer {
        interval: 2500
        repeat: true
        running: !root.test
        triggeredOnStart: true
        onTriggered: root.poll()
    }
}
