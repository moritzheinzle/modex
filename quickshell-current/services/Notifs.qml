pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../core"

// Notification server and queue. Text is always plain. Floods are coalesced: at most three wait, the rest only count.
Singleton {
    id: root
    property var history: []
    property var queue: []              // waiting + head; head is shown
    readonly property var head: queue.length > 0 ? queue[0] : null
    readonly property int waiting: Math.max(0, queue.length - 1)
    property int dropped: 0             // coalesced beyond the three waiting
    property bool dnd: false
    property int unread: 0
    property var live: ({})
    property int seq: 0
    readonly property bool ready: true
    NotificationServer {
        bodySupported: true; actionsSupported: true; imageSupported: false
        onNotification: n => {
            n.tracked = true;
            const id = ++root.seq;
            const m = root.live; m[id] = n; root.live = m;
            n.closed.connect(() => { const l = root.live; delete l[id]; root.live = l; root.queue = root.queue.filter(t => t.id !== id); });
            const acts = (n.actions || []).map(a => ({ id: a.identifier, text: a.text || a.identifier || "Open" })).filter(a => a.id !== "default");
            const item = { id: id, app: n.appName || "", summary: String(n.summary || "").slice(0, 160), body: String(n.body || "").slice(0, 500),
                           urgent: n.urgency === NotificationUrgency.Critical, time: Qt.formatTime(new Date(), "HH:mm"), actions: acts.slice(0, 3),
                           secs: Math.max(Cfg.notifSeconds, n.expireTimeout > 0 ? Math.min(60, n.expireTimeout / 1000) : 0) };
            root.history = [item].concat(root.history).slice(0, 30);
            root.unread++;
            if (!root.dnd || item.urgent) {
                if (root.queue.length >= 4) { root.dropped++; } else root.queue = root.queue.concat([item]);
                Bus.notification(item);
            }
        }
    }
    // a plain event of the shell itself (timer finished, ...) shown like a notification
    function push(app, summary, body) { const item = { id: ++seq, app: app, summary: summary, body: body, urgent: false, time: Qt.formatTime(new Date(), "HH:mm"), actions: [], secs: Cfg.notifSeconds }; if (queue.length < 4) queue = queue.concat([item]); else dropped++; Bus.notification(item); }
    function next() { queue = queue.slice(1); if (queue.length === 0) dropped = 0; }
    function clearQueue() { queue = []; dropped = 0; }
    function remove(id) { history = history.filter(i => i.id !== id); queue = queue.filter(i => i.id !== id); if (live[id]) live[id].dismiss(); }
    function invoke(id, action) { const n = live[id]; if (!n) return; for (const a of n.actions) if (a.identifier === action) { a.invoke(); break; } }
}
