pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../config"

Singleton {
    id: root

    property var activeNotification: null
    property var history: []

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        onNotification: n => root.push(n)
    }

    Timer {
        id: notifTimer
        interval: 4500
        repeat: false
        onTriggered: {
            if (Config.notchState === "notif" && !Config.notchPinned) {
                Config.notchState = "idle";
            }
        }
    }

    function push(n) {
        n.tracked = true;
        root.activeNotification = n;

        const d = new Date();
        const hours = String(d.getHours()).padStart(2, '0');
        const mins = String(d.getMinutes()).padStart(2, '0');
        const timeStr = hours + ":" + mins;

        const item = {
            appName: n.appName || "System",
            summary: n.summary || "",
            body: n.body || "",
            timeStr: timeStr
        };

        let hist = root.history.slice();
        hist.unshift(item);
        if (hist.length > 15) {
            hist.pop();
        }
        root.history = hist;

        // If notch is pinned on gemini or calendar, don't hijack notchState
        if (Config.notchState !== "gemini" && Config.notchState !== "calendar") {
            Config.notchState = "notif";
            notifTimer.restart();
        }
    }

    function dismissActive() {
        if (root.activeNotification) {
            root.activeNotification.dismiss();
            root.activeNotification = null;
        }
        if (Config.notchState === "notif" && !Config.notchPinned) {
            Config.notchState = "idle";
        }
    }

    function clearHistory() {
        root.history = [];
    }
}
