pragma Singleton
import QtQuick
import Quickshell

// In-memory drop shelf. Holds file URLs only; never touches the files.
Singleton {
    id: root
    property var items: []
    function add(urls) {
        const a = items.slice();
        for (const u of urls) {
            const s = u.toString();
            if (s.startsWith("file://") && a.indexOf(s) < 0) a.push(s);
        }
        items = a;
    }
    function remove(u) { items = items.filter(i => i !== u); }
    function clear() { items = []; }
    function name(u) { return decodeURIComponent(u.substring(u.lastIndexOf("/") + 1)); }
}
