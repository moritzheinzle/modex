pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The drop shelf: file URLs only, in memory. Never reads or changes the files.
Singleton {
    id: root
    property var items: []
    readonly property bool ready: true
    property string error: ""
    function add(urls) {
        const a = items.slice();
        for (const u of urls) { const s = u.toString(); if (s.startsWith("file://") && a.indexOf(s) < 0) a.push(s); }
        items = a.slice(-24);
    }
    function remove(u) { items = items.filter(i => i !== u); }
    function clear() { items = []; }
    function name(u) { return decodeURIComponent(u.substring(u.lastIndexOf("/") + 1)); }
    function path(u) { return decodeURIComponent(u.replace(/^file:\/\//, "")); }
    function copyPath(u) { cp.command = ["wl-copy", "--", path(u)]; cp.running = true; }
    function open(u) { if (!/^file:\/\/\//.test(u)) return; op.command = ["xdg-open", path(u)]; op.running = true; }
    function copyText(t) { cp.command = ["wl-copy", "--", String(t)]; cp.running = true; }
    Process { id: cp }
    Process { id: op }
}
