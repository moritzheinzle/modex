pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../core"

// Notification server. The island shows `toast` (the head of `toasts`); text is always plain.
Singleton {
    id: root
    property var history: []          // plain objects, newest first
    property var toasts: []           // queue of popups, head is shown
    readonly property var toast: toasts.length > 0 ? toasts[0] : null
    readonly property int more: Math.max(0, toasts.length - 1)
    property bool dnd: false
    property string mode: "off"       // off | dnd | work | sleep (set by Connect.setFocusMode)
    function allowedApp(app) { const a = String(app || "").toLowerCase(); return a !== "" && Settings.focusAllowed.some(x => String(x).toLowerCase() === a); }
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
            n.closed.connect(() => { const m = root.live; delete m[id]; root.live = m; root.toasts = root.toasts.filter(t => t.id !== id); });
            const acts = n.actions.map(a => ({ id: a.identifier, text: a.text }));
            const item = { id: id, app: n.appName || "", summary: n.summary || "", body: n.body || "", urgent: n.urgency === NotificationUrgency.Critical,
                           time: Qt.formatTime(new Date(), "HH:mm"), image: n.image || "", icon: n.appIcon || "",
                           actions: acts.filter(a => a.id !== "default"), hasDefault: acts.some(a => a.id === "default"),
                           secs: Math.max(Settings.notifSeconds, n.expireTimeout > 0 ? n.expireTimeout / 1000 : 0) };
            root.history = [item].concat(root.history).slice(0, 30);
            root.unread++;
            if (!root.dnd || item.urgent || (root.mode === "work" && root.allowedApp(item.app))) {
                const first = root.toasts.length === 0;
                root.toasts = root.toasts.concat([item]).slice(-6);
                if (first) toastTimer.restart();
            }
        }
    }
    // The timer only runs while the island shows the toast and the pointer is not on it.
    Timer {
        id: toastTimer
        interval: root.toast ? (root.toast.urgent ? 9000 : root.toast.secs * 1000) : 5000
        running: root.toast !== null && !Island.paused && Island.stateFor(Island.evScreen) === "notification"
        onTriggered: root.dismissToast()
    }
    function dismissToast() { toasts = toasts.slice(1); toastTimer.restart(); }
    function clearToasts() { toasts = []; }
    function remove(id) { history = history.filter(i => i.id !== id); toasts = toasts.filter(i => i.id !== id); if (live[id]) live[id].dismiss(); }
    function clear() { for (const k in live) live[k].dismiss(); history = []; toasts = []; unread = 0; }
    function invoke(id, action) {
        const n = live[id]; if (!n) return;
        for (const a of n.actions) if (a.identifier === action) { a.invoke(); break; }
    }
}
