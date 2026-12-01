pragma Singleton
import QtQuick
import Quickshell

// The drop shelf: file URLs only, in memory. Never reads or changes the files.
Singleton {
    id: root
    property var items: []
    readonly property bool ready: true
    property string error: ""
    function add(urls) {
        if (!urls) return;
        const a = items.slice();
        for (const u of urls) {
            if (!u) continue;
            const s = u.toString();
            if (s.startsWith("file://") && a.indexOf(s) < 0) a.push(s);
        }
        items = a.slice(-24);
    }
    function remove(u) { items = items.filter(i => i !== u); }
    function clear() { items = []; }
    function dec(s) { try { return decodeURIComponent(s); } catch (e) { return s; } }
    function name(u) { const s = String(u || ""); return dec(s.substring(s.lastIndexOf("/") + 1)); }
    function path(u) { return dec(String(u || "").replace(/^file:\/\//, "")); }
    function copyPath(u) { const p = path(u); if (p !== "") Quickshell.execDetached(["wl-copy", "--", p]); }
    function open(u) { const s = String(u || ""); if (!/^file:\/\/\//.test(s)) return; Quickshell.execDetached(["xdg-open", path(s)]); }
    function copyText(t) { Quickshell.execDetached(["wl-copy", "--", String(t || "")]); }
}
