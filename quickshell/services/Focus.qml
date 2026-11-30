pragma Singleton
import QtQuick
import Quickshell
import "../core"

Singleton {
    id: root
    property bool running: false
    property int remaining: Settings.focusMinutes * 60
    property bool done: false
    readonly property string text: Qt.formatTime(new Date(0, 0, 0, 0, Math.floor(remaining / 60), remaining % 60), "mm:ss")
    readonly property real progress: 1 - remaining / (Settings.focusMinutes * 60)
    function toggle() { if (done) reset(); running = !running; }
    function reset() { running = false; done = false; remaining = Settings.focusMinutes * 60; }
    property int minutes: Settings.focusMinutes
    onMinutesChanged: if (!running) reset()
    Timer {
        interval: 1000; repeat: true; running: root.running
        onTriggered: {
            root.remaining--;
            if (root.remaining <= 0) { root.running = false; root.done = true; Island.osd("focus", "\uf017", "Focus session done", -1); }
        }
    }
}
