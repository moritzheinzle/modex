import QtQuick
// Test-only (MODEX_TEST=1): records frame times while running.
Item {
    id: p
    property bool on: false
    property var samples: []
    FrameAnimation { running: p.on; onTriggered: p.samples.push(frameTime * 1000) }
    function start() { samples = []; on = true; }
    function stop() {
        on = false;
        const a = samples.slice(1).sort((x, y) => x - y);
        if (a.length < 3) return "n=" + a.length;
        const q = f => a[Math.min(a.length - 1, Math.floor(a.length * f))];
        const refresh = q(0.1);
        const over = a.filter(x => x > 2 * refresh).length;
        return "n=" + a.length + " median=" + q(0.5).toFixed(2) + "ms p95=" + q(0.95).toFixed(2) + "ms p99=" + q(0.99).toFixed(2) + "ms refresh~" + refresh.toFixed(1) + "ms(" + (1000 / refresh).toFixed(0) + "Hz) over2x=" + over;
    }
}
