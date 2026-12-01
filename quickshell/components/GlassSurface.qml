import QtQuick
import "../core"
import "../light"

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
    property bool flatEdge: true          // flat corners lie on the screen edge or inner frame (set false for floating shapes with a flat corner)
    property bool attachTL: tl < 0.5 && flatEdge
    property bool attachTR: tr < 0.5 && flatEdge
    property bool attachBL: false         // set true when merging upward out of the bottom frame
    property bool attachBR: false
    property real cutTop: 0               // local y above which the frame already draws the body
    property real rimSpeed: 0        // wanted clock speed of the shared light (0 still, 0.5 typing, 1.6 thinking)
    property real phase: Light.cycles
    readonly property bool rimPlain: !Theme.blur
    property real glass: Theme.glassAmt
    property alias hovered: hh.hovered
    property Item backdrop: null          // components/Backdrop of the window this surface lives in
    readonly property bool lensOn: backdrop !== null && Theme.lens3d && backdrop.on
    readonly property real blurRadius: Math.max(0, Math.min(Math.max(tl, tr, bl, br), Math.min(width, height) / 2))
    // item in this surface's coordinates the pointer glow is computed from
    readonly property bool hasGlow: hh.hovered

    function v4(c) { return Qt.vector4d(c.r, c.g, c.b, c.a); }

    Binding { target: Light; property: "speed"; value: g.rimSpeed; when: g.rimAmt > 0.01 }
    HoverHandler { id: hh }
    PointHandler { id: ph; acceptedButtons: Qt.LeftButton; grabPermissions: PointerHandler.ApprovesTakeOverByAnything }
    property real pressAmt: ph.active ? (g.height < 90 ? 1 : 0.35) : 0
    Behavior on pressAmt { enabled: Theme.motion; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    // The glow follows the pointer only while it is over this surface. Off the surface nothing is bound to the pointer, so no
    // frame is requested for it (the window repaints in full on any uniform change).
    property vector2d ptr: Qt.vector2d(0, 0)
    Binding { target: g; property: "ptr"; value: Qt.vector2d(hh.point.position.x, hh.point.position.y); when: hh.hovered; restoreMode: Binding.RestoreNone }
    property real glowAmt: hh.hovered ? 1 : 0
    Behavior on glowAmt { enabled: Theme.motion; NumberAnimation { duration: 180 } }

    readonly property bool hasAttach: attachTL || attachTR || attachBL || attachBR
    readonly property real filletPx: Theme.sp(28)
    readonly property real padM: hasAttach ? Math.max(Theme.glassMargin, Math.ceil(filletPx * 0.95)) : Theme.glassMargin

    ShaderEffect {
        id: fx
        x: -g.padM; y: -g.padM
        width: g.width + g.padM * 2; height: g.height + g.padM * 2
        visible: g.plate && g.width > 1 && g.height > 1
        property vector2d size: Qt.vector2d(g.width, g.height)
        property real margin: g.padM
        property vector4d radii: Qt.vector4d(g.tl, g.tr, g.br, g.bl)
        property vector4d tint: g.v4(g.tint)
        property vector4d rimColor: g.v4(g.rimColor)
        property vector4d shadowColor: g.shadowOn || Theme.hardShadow > 0 ? g.v4(Theme.shadowColor) : Qt.vector4d(0, 0, 0, 0)
        property vector2d pointer: g.ptr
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
        property vector4d colA: Light.colA
        property vector4d colB: Light.colB
        property vector4d colC: Light.colC
        property real rimPlain: g.rimPlain ? 1 : 0
        property vector4d attach: Qt.vector4d(g.attachTL ? 1 : 0, g.attachTR ? 1 : 0, g.attachBL ? 1 : 0, g.attachBR ? 1 : 0)
        property real filletK: g.filletPx
        property real cutTop: g.cutTop
        property vector4d bdRect: Qt.vector4d(g.x, g.y + (g.backdrop ? g.backdrop.originY : 0), g.backdrop ? g.backdrop.sw : 1, g.backdrop ? g.backdrop.sh : 1)
        property vector4d txtCol: g.v4(Theme.text)
        property real refr: g.lensOn ? Settings.refractStrength * Theme.sp(22) : 0
        property real disp: Settings.dispersion
        property real press: g.pressAmt
        property real capMix: g.backdrop ? g.backdrop.capMix : 0
        property real frost: Settings.blurLook
        property real topClamp: Island.topReserve
        property real enforce: 1
        property variant backdrop: g.backdrop ? g.backdrop.wallTex : null
        property variant capture: g.backdrop ? g.backdrop.capTex : null
        fragmentShader: Qt.resolvedUrl("../shaders/glass.frag.qsb")
    }
}
