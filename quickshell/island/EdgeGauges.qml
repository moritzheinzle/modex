import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"

// Optional light along one screen edge (shaders/edgegauge.frag): volume, timer and assistant on the right, brightness and
// battery on the left. It never repeats the island: a kind lights only while the island does not show it (its event
// switched off; for timer and assistant, the centre covered by something else). Off by default; the window does not exist
// otherwise and never takes input.
PanelWindow {
    id: w
    required property var scr
    property bool right: false
    screen: scr
    readonly property bool focused: scr.name === Island.focusScreen
    function on(k) { return focused && Settings.gauges.indexOf(k) >= 0; }

    // transient values (volume, brightness, battery)
    property real value: 0
    property real batt: 0
    property bool showMain: false
    property bool showBatt: false
    Connections { target: Island
        function onGauged(kind, v) {
            if (v < 0) return;
            if (kind === (w.right ? "volume" : "brightness") && w.on(kind) && !Settings.eventOn(kind)) { w.value = v; w.showMain = true; mainT.restart(); }
            else if (!w.right && kind === "power" && w.on("battery") && !Settings.eventOn("power")) { w.batt = v; w.showBatt = true; battT.restart(); }
        } }
    Timer { id: mainT; interval: 1600; onTriggered: w.showMain = false }
    Timer { id: battT; interval: 2400; onTriggered: w.showBatt = false }
    readonly property var tm: AiService.runningTimers.length > 0 ? AiService.runningTimers[0] : null
    readonly property bool covered: ["idle", "activity", "split", "ai", "answer", "timer"].indexOf(Island.stateFor(scr.name)) < 0
    readonly property bool showTimer: right && on("timer") && tm !== null && covered
    readonly property bool showAi: right && on("ai") && AiService.busy && covered
    readonly property bool any: showMain || showBatt || showTimer || showAi
    visible: any || linger.running
    onAnyChanged: if (!any) linger.restart()
    Timer { id: linger; interval: 400 }

    anchors { top: true; bottom: true; left: !w.right; right: w.right }
    implicitWidth: Theme.sp(40)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "modex-gauge"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    component Gauge: Item {
        id: g
        property bool lit: false
        property real fill: 0
        property color accent: Theme.accent
        property real len: Theme.sp(220)
        property real at: 0.5                       // centre as a fraction of the screen height
        readonly property real thick: Theme.sp(5)
        readonly property real inset: Theme.sp(4)
        readonly property real reach: Theme.sp(24)  // room for glow and shadow, so nothing is ever cut off
        x: w.right ? w.width - width : 0
        y: Math.round(w.height * at - height / 2)
        width: inset + thick + reach; height: len + 2 * reach
        opacity: lit ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 240 } }
        Behavior on fill { enabled: Theme.motion; SpringAnimation { spring: 3; damping: 0.45; epsilon: 0.002 } }
        ShaderEffect {
            anchors.fill: parent
            property vector2d size: Qt.vector2d(width, height)
            property real len: g.len
            property real thick: g.thick
            property real inset: g.inset
            property real reach: g.reach
            property real side: w.right ? 1 : 0
            property real fill: Math.max(0, Math.min(1, g.fill))
            property color accent: g.accent
            property color shadow: Theme.alpha("#000000", Theme.light ? 0.16 : 0.24)
            fragmentShader: Qt.resolvedUrl("../shaders/edgegauge.frag.qsb")
        }
    }
    Gauge { lit: w.showMain; fill: w.value }
    Gauge { lit: w.showBatt; fill: w.batt; at: 0.8; len: Theme.sp(150); accent: w.batt <= 0.15 ? Theme.bad : Theme.good }
    Gauge { lit: w.showTimer; at: 0.8; len: Theme.sp(150)
        fill: w.tm ? AiService.timerLeft(w.tm) / Math.max(1, w.tm.durationSec) : 0 }
    // the assistant at work: the light breathes up and down; it runs only while it is busy
    Gauge { id: ai; lit: w.showAi; at: 0.2; len: Theme.sp(150); fill: 0.5
        Behavior on fill { enabled: false }
        SequentialAnimation { running: w.showAi && Theme.motion; loops: Animation.Infinite
            NumberAnimation { target: ai; property: "fill"; to: 1; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { target: ai; property: "fill"; to: 0.15; duration: 900; easing.type: Easing.InOutSine } } }
}
