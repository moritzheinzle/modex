import QtQuick
import "../core"
import "../services"
import "../light"

// The thread: the one motif of the assistant. A single hairline when ready; plucked by typing; a slow braid while thinking that
// unspools into the hairline as the answer arrives; a bead per tool; tight and warn-coloured for a confirmation; slack and bad-coloured
// for an error. Drawn by one fragment shader from uniforms (shared clock and colours with the rim: light/Light.qml).
// With motion off it is a static hairline whose colour and length carry the state.
Item {
    id: th
    property string state: "ready"      // ready | thinking | confirm | error
    property real stream: 0             // 0..1, how much of the answer has arrived
    property real readyLen: Theme.sp(48)    // length of the resting hairline (animated when it changes)
    property real lenMin: Theme.sp(64)
    property real lenMax: Theme.sp(200)
    property real amp: Theme.sp(11)
    property bool pluckOn: true
    property real maxLen: Theme.sp(200)
    readonly property bool live: Theme.motion
    readonly property bool thinking: state === "thinking"
    implicitWidth: Math.round(maxLen) + 8
    implicitHeight: Math.round(amp) * 2 + 12
    width: implicitWidth; height: implicitHeight

    property real wide: live && thinking && stream <= 0.001 ? 1 : 0
    Behavior on wide { enabled: th.live; NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }
    property real spread: live && thinking ? Math.max(0, 1 - stream * 1.15) : 0
    Behavior on spread { enabled: th.live; NumberAnimation { duration: 800; easing.type: Easing.InOutCubic } }
    property real lenReady: readyLen
    Behavior on lenReady { enabled: th.live; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    property real energy: state === "thinking" ? 1 : 0.8
    Behavior on energy { enabled: th.live; NumberAnimation { duration: 400 } }
    property real toneMix: state === "confirm" || state === "error" ? 1 : 0
    Behavior on toneMix { enabled: th.live; NumberAnimation { duration: 260 } }
    property real sag: live && state === "error" ? 1 : 0
    Behavior on sag { enabled: th.live; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    property real pluckT: 1
    property real pluckX: 0
    property real beadPos: -1
    // static (no motion): the state is carried by colour and length
    readonly property color toneColor: state === "error" ? Theme.bad : state === "confirm" ? Theme.warn : Theme.accent

    function pluck(x) { if (!live || !pluckOn) return; pluckX = Math.max(0, Math.min(maxLen, x)); pl.restart(); }
    function bead() { if (!live) return; bd.restart(); }
    NumberAnimation { id: pl; target: th; property: "pluckT"; from: 0; to: 1; duration: 350; easing.type: Easing.OutQuad }
    NumberAnimation { id: bd; target: th; property: "beadPos"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutSine
        onFinished: th.beadPos = -1 }
    SequentialAnimation { id: pulse
        NumberAnimation { target: th; property: "energy"; to: 1.5; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation { target: th; property: "energy"; to: 0.8; duration: 520; easing.type: Easing.InOutSine } }
    onStateChanged: if (state === "confirm" && live) pulse.restart()
    Connections { target: AiService; enabled: th.thinking
        function onToolsChanged() { if (AiService.tools.length > 0) th.bead(); } }

    ShaderEffect {
        anchors.fill: parent
        property vector2d size: Qt.vector2d(width, height)
        property real t: Light.t
        property real readyLen: th.live || th.state !== "thinking" ? th.lenReady : Math.max(th.lenReady, Theme.sp(96))
        property real lenMin: th.lenMin
        property real lenMax: th.lenMax
        property real wide: th.wide
        property real spread: th.spread
        property real amp: th.amp
        property real energy: th.live ? th.energy : 0.85
        property real pluckT: th.pluckT
        property real pluckX: th.pluckX
        property real pluckA: Theme.sp(3.2)
        property real bead: th.beadPos
        property real sag: th.sag
        property real toneMix: th.live ? th.toneMix : (th.state === "ready" ? 0 : 1)
        property vector4d tone: Qt.vector4d(th.toneColor.r, th.toneColor.g, th.toneColor.b, 1)
        property vector4d colA: Light.colA
        property vector4d colB: Light.colB
        property vector4d colC: Light.colC
        fragmentShader: Qt.resolvedUrl("../shaders/thread.frag.qsb")
    }
}
