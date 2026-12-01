pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../host"

// Quiet one-line offers (copied link, screenshot, low battery, event soon, finished download). scripts/modex-suggest holds the
// rules and runs locally; this shows one offer at a time while the shell is free (Host.suggestFree) and runs a tapped action.
// Every field of a line is checked and clipped; commands are argv lists and run only on a tap.
Singleton {
    id: root
    property var offer: null              // {id, kind, title, detail, actions: [{label, argv|ask|panel}]}
    property bool hovered: false
    property var recent: null             // a screenshot or download offer that timed out unanswered, for a quiet glance
    Timer { id: recentT; interval: 600000; onTriggered: root.recent = null }
    readonly property bool show: offer !== null && Host.suggestFree

    function clip(s, n) { return String(s === undefined || s === null ? "" : s).replace(/[\x00-\x1f\x7f]+/g, " ").slice(0, n); }
    function clean(a) {
        if (!a || typeof a !== "object" || typeof a.label !== "string") return null;
        const o = { label: clip(a.label, 16) };
        if (Array.isArray(a.argv) && a.argv.length > 0 && a.argv.length <= 8 && a.argv.every(x => typeof x === "string" && x.length <= 4096)) o.argv = a.argv.slice();
        else if (typeof a.ask === "string" && a.ask !== "") o.ask = clip(a.ask, 1200);
        else if (a.panel === "calendar") o.panel = "calendar";
        else return null;
        return o;
    }
    function take(line) {
        let o;
        try { o = JSON.parse(line); } catch (e) { return false; }
        if (!o || o.type !== "suggest" || ["link", "screenshot", "battery", "calendar", "download"].indexOf(o.kind) < 0 || typeof o.title !== "string") return false;
        hovered = false; recent = null;
        offer = { id: clip(o.id, 80), kind: o.kind, title: clip(o.title, 60), detail: clip(o.detail, 120),
                  actions: (Array.isArray(o.actions) ? o.actions : []).map(clean).filter(a => a !== null).slice(0, 3) };
        shownT.restart(); staleT.restart();
        return true;
    }
    function dismiss() { offer = null; hovered = false; }
    function run(i) {
        const a = offer ? offer.actions[i] : null;
        if (!a) return;
        dismiss();
        if (a.argv) Quickshell.execDetached(a.argv);
        else if (a.ask) Host.ask(a.ask);
        else if (a.panel === "calendar") Host.openCalendar();
    }
    // visible for 12 s (not while the pointer is on it); one that never found a free moment is dropped after a minute
    Timer { id: shownT; interval: 12000; running: root.show && !root.hovered
        onTriggered: { if (root.offer && (root.offer.kind === "screenshot" || root.offer.kind === "download")) { root.recent = root.offer; recentT.restart(); } root.dismiss(); } }
    Timer { id: staleT; interval: 60000; running: root.offer !== null && !root.show; onTriggered: root.dismiss() }

    Process {
        command: ["python3", Host.modexDir + "/scripts/modex-suggest", "watch"]
        running: !Host.test
        stdout: SplitParser { onRead: l => root.take(l) }
    }
}
