import QtQuick

// Glow around the assistant panel (aiglow.frag). Give it the panel's geometry; it draws `margin` beyond it, so the
// window must be at least that much larger. It animates only while `on`; with motion off it stands still.
Item {
    id: g
    property bool on: false
    property string mood: "idle"            // idle | listening | thinking | answer
    property real level: 0                  // microphone level 0..1
    property real radius: 24
    property real margin: 48
    property bool motion: true
    property bool light: false
    readonly property real speed: mood === "thinking" ? 2.6 : mood === "listening" ? 1.3 : mood === "answer" ? 0.35 : 0.55
    property real flow: speed
    Behavior on flow { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
    property real amt: !on ? 0 : mood === "thinking" ? 1.1 : mood === "listening" ? 1 : mood === "answer" ? 0.62 : 0.66
    Behavior on amt { enabled: g.motion; NumberAnimation { duration: 600; easing.type: Easing.InOutSine } }
    property real heard: mood === "listening" ? Math.max(0, Math.min(1, level)) : 0
    Behavior on heard { enabled: g.motion; SmoothedAnimation { velocity: 4 } }
    property real t: 0
    FrameAnimation { running: g.visible && g.motion; onTriggered: g.t = (g.t + Math.min(0.05, frameTime) * g.flow) % 628.318 }
    visible: amt > 0.01 && width > 1 && height > 1
    ShaderEffect {
        x: -g.margin; y: -g.margin
        width: g.width + 2 * g.margin; height: g.height + 2 * g.margin
        property vector2d size: Qt.vector2d(g.width, g.height)
        property real margin: g.margin
        property real radius: g.radius
        property real t: g.t
        property real level: g.heard
        property real amt: g.amt
        property real soft: g.light ? 1 : 0
        fragmentShader: Qt.resolvedUrl("aiglow.frag.qsb")
    }
}
