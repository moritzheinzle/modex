pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../core"

Singleton {
    id: root
    property var history: []          // plain objects, newest first
    property var toast: null          // current popup
    property bool dnd: false
    property int unread: 0
    property var live: ({})           // id -> Notification (for actions)
    property int seq: 0

    NotificationServer {
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => {
            n.tracked = true;
            const id = ++root.seq;
            const l = root.live; l[id] = n; root.live = l;
            n.closed.connect(() => { const m = root.live; delete m[id]; root.live = m; });
            const item = { id: id, app: n.appName || "", summary: n.summary || "", body: n.body || "", urgent: n.urgency === NotificationUrgency.Critical,
                           time: Qt.formatTime(new Date(), "HH:mm"), image: n.image || n.appIcon || "", actions: n.actions.map(a => ({ id: a.identifier, text: a.text })) };
            root.history = [item].concat(root.history).slice(0, 30);
            root.unread++;
            if (!root.dnd || item.urgent) { root.toast = item; toastTimer.interval = item.urgent ? 9000 : Math.max(3000, n.expireTimeout > 0 ? n.expireTimeout * 1000 : 5000); toastTimer.restart(); }
        }
    }
    Timer { id: toastTimer; onTriggered: root.toast = null }
    function dismissToast() { toast = null; }
    function remove(id) { history = history.filter(i => i.id !== id); if (live[id]) live[id].dismiss(); if (toast && toast.id === id) toast = null; }
    function clear() { for (const k in live) live[k].dismiss(); history = []; toast = null; unread = 0; }
    function invoke(id, action) {
        const n = live[id]; if (!n) return;
        for (const a of n.actions) if (a.identifier === action) { a.invoke(); break; }
    }
}
