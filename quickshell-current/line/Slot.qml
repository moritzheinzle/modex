import QtQuick
import "../core"

// One panel bump: where it is, how open it is. The springs run only while it moves.
Item {
    id: s
    property int role: 0                 // 0 edge hover, 1 user (assistant, settings), 2 notification, 3 drop
    property bool want: false
    property int edge: 0                 // 0 top 1 right 2 bottom 3 left
    property real centre: 0              // fixed while open
    property real len: 300
    property real depthMax: 200          // size of the pre-sized surface
    property real depthWant: 200         // current wanted depth (content driven)
    readonly property bool clean: Cfg.mode === "clean"
    property real k: 1
    property real spr: clean ? (6.4 / Math.max(0.55, k)) : (3.6 / Math.max(0.45, k))
    property real dmp: clean ? 0.86 : Math.max(0.11, (0.115 - 0.045 * (k - 1)) * Math.sqrt(spr))
    property real closeDmp: clean ? 0.90 : (0.25 * Math.sqrt(spr))
    property bool live: false            // its surface is ready and the strips leave its area to it
    property bool mapped: false          // the surface has its full size
    property rect rect: Qt.rect(0, 0, 1, 1)
    property string kind: ""             // what it shows
    property real dep: 0                 // depth in px
    property real hw: 16                 // half length in px
    readonly property real o: depthWant > 1 ? dep / depthWant : 0
    // a floating slot (notification, timer) may pinch off and hang free 9 px from the edge while it is shown
    property bool floating: false
    property bool detachWant: false
    property real detach: 0
    Behavior on detach { enabled: s.animate; SpringAnimation { spring: s.spr * (s.clean ? 0.9 : 0.85); damping: s.detachWant ? (s.clean ? 0.86 : s.dmp * 1.25) : s.closeDmp; epsilon: 0.01 } }
    onDetachWantChanged: detach = detachWant ? 1 : 0
    readonly property bool moving: want
        ? (Math.abs(dep - depthWant) > 0.3 || Math.abs(hw - len / 2) > 0.3 || (floating && Math.abs(detach - (detachWant ? 1 : 0)) > 0.01))
        : (dep > 0.4 || detach > 0.01)
    readonly property bool shown: dep > 0.4
    property bool animate: true
    Behavior on dep { enabled: s.animate; SpringAnimation { spring: s.want ? s.spr : s.spr * 1.15; damping: s.want ? s.dmp : s.closeDmp; epsilon: 0.05 } }
    Behavior on hw { enabled: s.animate; SpringAnimation { spring: s.want ? s.spr * (s.clean ? 0.95 : 0.78) : s.spr * 1.05; damping: s.want ? (s.clean ? 0.88 : s.dmp * 1.08) : s.closeDmp; epsilon: 0.05 } }
    onWantChanged: {
        if (!want) { floatT.stop(); detachWant = false; }
        dep = want ? depthWant : 0;
        hw = want ? len / 2 : 14;
        if (want && floating) floatT.restart();
    }
    Timer { id: floatT; interval: 650; onTriggered: if (s.want && s.floating) s.detachWant = true }
    onDepthWantChanged: if (want) dep = depthWant
    onLenChanged: if (want) hw = len / 2
    onAnimateChanged: if (!animate) { dep = want ? depthWant : 0; hw = want ? len / 2 : 14; detach = detachWant ? 1 : 0; }
    // opening: the surface gets its size, then the strips step aside, then the bump rises. Closing: the reverse.
    property bool pendingOpen: false
    property int phase: 0
    property alias rise: riseT
    property alias settle: settleT
    Timer { id: riseT; interval: 55
        onTriggered: {
            if (!s.pendingOpen) return;
            if (s.phase === 0) { s.live = true; s.phase = 1; interval = 40; restart(); }
            else { s.phase = 0; interval = 55; s.pendingOpen = false; s.want = true; }
        } }
    Timer { id: settleT; interval: 60
        onTriggered: { if (s.want || s.pendingOpen) return; if (s.live) { s.live = false; restart(); } else s.mapped = false; } }
    onShownChanged: if (!shown && !want && (live || mapped)) settleT.restart()
}
