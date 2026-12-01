pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Wayland clipboard history: polls wl-paste every 2.5s (skipped when MODEX_TEST=1).
// Stores up to 20 deduplicated non-empty text items (<= 600 chars) with pinned items kept at top.
Singleton {
    id: root
    readonly property bool test: Quickshell.env("MODEX_TEST") === "1"
    readonly property int maxItems: 20
    readonly property int maxLength: 600

    property var items: []
    property var pinned: []
    property string _lastSeen: ""

    readonly property int unpinnedCount: {
        let n = 0;
        for (const it of items) {
            if (pinned.indexOf(it) < 0) n++;
        }
        return n;
    }

    function isPinned(text) {
        return typeof text === "string" && text !== "" && pinned.indexOf(text) >= 0;
    }

    function _rebuild(pinList, unpinnedList) {
        const nextPinned = [];
        const seen = {};
        for (const p of pinList) {
            if (typeof p === "string" && p.length > 0 && p.trim() !== "" && p.length <= maxLength && !seen[p]) {
                seen[p] = true;
                nextPinned.push(p);
                if (nextPinned.length >= maxItems) break;
            }
        }
        const nextItems = nextPinned.slice();
        for (const u of unpinnedList) {
            if (nextItems.length >= maxItems) break;
            if (typeof u === "string" && u.length > 0 && u.trim() !== "" && u.length <= maxLength && !seen[u]) {
                seen[u] = true;
                nextItems.push(u);
            }
        }
        pinned = nextPinned;
        items = nextItems;
    }

    function record(raw) {
        if (typeof raw !== "string" || raw.length === 0 || raw.trim() === "" || raw.length > maxLength) return;
        if (raw === _lastSeen) return;
        _lastSeen = raw;
        if (pinned.indexOf(raw) >= 0) {
            _rebuild(pinned, items);
            return;
        }
        const unpinned = items.filter(x => pinned.indexOf(x) < 0 && x !== raw);
        _rebuild(pinned, [raw].concat(unpinned));
    }

    function poll() {
        if (test || proc.running) return;
        proc.running = true;
    }

    function copy(text) {
        const s = typeof text === "string" ? text : String(text === undefined || text === null ? "" : text);
        if (s === "" || s.trim() === "") return;
        if (s.length <= maxLength) {
            _lastSeen = s;
            if (pinned.indexOf(s) >= 0) {
                _rebuild(pinned, items);
            } else {
                const unpinned = items.filter(x => pinned.indexOf(x) < 0 && x !== s);
                _rebuild(pinned, [s].concat(unpinned));
            }
        }
        if (!test) Quickshell.execDetached(["wl-copy", "--", s]);
    }

    function togglePin(text) {
        const s = typeof text === "string" ? text : String(text === undefined || text === null ? "" : text);
        if (s === "" || s.trim() === "" || s.length > maxLength) return;
        const unpinned = items.filter(x => pinned.indexOf(x) < 0);
        if (pinned.indexOf(s) >= 0) {
            _rebuild(pinned.filter(x => x !== s), [s].concat(unpinned));
        } else {
            _rebuild([s].concat(pinned), unpinned);
        }
    }

    function remove(text) {
        const s = typeof text === "string" ? text : String(text === undefined || text === null ? "" : text);
        if (s === "") return;
        const nextPinned = pinned.filter(x => x !== s);
        const nextUnpinned = items.filter(x => pinned.indexOf(x) < 0 && x !== s);
        _rebuild(nextPinned, nextUnpinned);
    }

    function clear() {
        _rebuild(pinned, []);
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
