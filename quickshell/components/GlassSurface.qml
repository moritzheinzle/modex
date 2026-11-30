import QtQuick
import "../core"

// The one surface every island and panel is drawn with. The item's own geometry is the visible
// shape, so windows can use it directly for input masks and blur regions. A GPU shader draws the
// translucent tint, inner highlight, bright top-left rim fading to the bottom-right, a soft shadow
// in the transparent margin and a faint specular glow that follows the pointer. Solid themes
// get the same surface with the glass effects turned down.
Item {
    id: g
    property real radius: Theme.radius
    property real tl: radius
    property real tr: radius
    property real br: radius
    property real bl: radius
    property color tint: Theme.panel
    property color rimColor: Theme.mat === "outline" ? Theme.text : (Theme.blur ? Qt.rgba(1, 1, 1, Theme.light ? 0.85 : 0.55) : Theme.rim)
    property bool shadowOn: true
    property bool plate: true         // draw the glass body at all
    property real rimAmt: 0          // moving colour rim strength (assistant)
    property real phase: Island.rimPhase
    property real glass: Theme.glassAmt
    property alias hovered: hh.hovered
    readonly property real blurRadius: Math.max(0, Math.min(Math.max(tl, tr, bl, br), Math.min(width, height) / 2))
    // item in this surface's coordinates the pointer glow is computed from
    readonly property bool hasGlow: hh.hovered

    function v4(c) { return Qt.vector4d(c.r, c.g, c.b, c.a); }

    HoverHandler { id: hh }
    property real glowAmt: hh.hovered ? 1 : 0
    Behavior on glowAmt { enabled: Theme.motion; NumberAnimation { duration: 180 } }

    ShaderEffect {
        id: fx
        x: -Theme.glassMargin; y: -Theme.glassMargin
        width: g.width + Theme.glassMargin * 2; height: g.height + Theme.glassMargin * 2
        visible: g.plate && g.width > 1 && g.height > 1
        property vector2d size: Qt.vector2d(g.width, g.height)
        property real margin: Theme.glassMargin
        property vector4d radii: Qt.vector4d(g.tl, g.tr, g.br, g.bl)
        property vector4d tint: g.v4(g.tint)
        property vector4d rimColor: g.v4(g.rimColor)
        property vector4d shadowColor: g.shadowOn || Theme.hardShadow > 0 ? g.v4(Theme.shadowColor) : Qt.vector4d(0, 0, 0, 0)
        property vector2d pointer: Qt.vector2d(hh.point.position.x, hh.point.position.y)
        property real glow: g.glowAmt
        property real glassAmt: g.glass
        property real rimAmt: g.rimAmt
        property real phase: g.phase
        property real grain: Theme.grain
        property real outlineW: Theme.outlineW
        property real rimK: Theme.rimK
        property real lens: Theme.lens
        property real bevel: Theme.bevel
        property real hardShadow: Theme.hardShadow
        property real gradAmt: Theme.gradAmt
        property vector4d tint2: g.v4(Theme.tint2)
        property vector4d colA: g.v4(Qt.rgba(0.35, 0.62, 1.0, 1))
        property vector4d colB: g.v4(Qt.rgba(0.80, 0.42, 1.0, 1))
        property vector4d colC: g.v4(Qt.rgba(1.0, 0.55, 0.45, 1))
        fragmentShader: Qt.resolvedUrl("../shaders/glass.frag.qsb")
    }
}
