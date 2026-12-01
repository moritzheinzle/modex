import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../light"

// Frame style: one continuous inner frame around all four edges of the screen.
// Three edge windows reserve left/right/bottom space (BarWindow reserves the top); one overlay
// ShaderEffect draws the unified rounded aperture, inner rim, soft inward shadow, AI perimeter
// light, and smoothly parts the inner edge wherever an island or dock merges out of the frame.
Scope {
    id: f
    required property var scr
    readonly property string name: scr.name
    readonly property bool on: Island.frame
    readonly property int w: Island.frameW

    function v4(c) { return Qt.vector4d(c.r, c.g, c.b, c.a); }

    component Edge: PanelWindow {
        id: ew
        screen: f.scr
        visible: f.on
        color: "transparent"
        mask: Region {}
        exclusiveZone: f.w
        WlrLayershell.namespace: "modex-bar"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        BackgroundEffect.blurRegion: Theme.blur && f.on ? blurR : null
        Region { id: blurR; item: blurBox }
        Item { id: blurBox; anchors.fill: parent }
    }
    Edge { anchors { left: true; top: true; bottom: true } margins.top: Theme.bar; implicitWidth: f.w }
    Edge { anchors { right: true; top: true; bottom: true } margins.top: Theme.bar; implicitWidth: f.w }
    Edge { anchors { left: true; right: true; bottom: true } implicitHeight: f.w }

    PanelWindow {
        id: ring
        screen: f.scr
        visible: f.on
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "modex-bar"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        readonly property bool aiOn: Island.rimActive && f.name === Island.evScreen
        property real rimAmt: aiOn ? (AiService.busy ? 0.95 : 0.45) : 0
        Behavior on rimAmt { enabled: Theme.motion; NumberAnimation { duration: 480; easing.type: Easing.InOutSine } }

        ShaderEffect {
            anchors.fill: parent
            visible: f.on && ring.width > 1 && ring.height > 1
            property vector4d geom: Qt.vector4d(ring.width, ring.height, Theme.bar, f.w)
            property real radius: Theme.radius
            property vector4d tint: f.v4(Theme.surface)
            property vector4d tint2: f.v4(Theme.tint2)
            property vector4d rimColor: f.v4(Theme.mat === "outline" ? Theme.text : (Theme.blur ? Qt.rgba(1, 1, 1, Theme.light ? 0.85 : 0.55) : Theme.rim))
            property vector4d shadowColor: f.v4(Theme.shadowColor)
            property real glassAmt: Theme.glassAmt
            property real rimK: Theme.rimK
            property real grain: Theme.grain
            property real outlineW: Theme.outlineW
            property real bevel: Theme.bevel
            property real gradAmt: Theme.gradAmt
            property real frost: Settings.blurLook
            property real rimAmt: ring.rimAmt
            property real phase: Light.cycles
            property real rimPlain: !Theme.blur ? 1 : 0
            property vector4d colA: Light.colA
            property vector4d colB: Light.colB
            property vector4d colC: Light.colC
            property vector4d spanL: Island.frameSpan(f.name, "l")
            property vector4d spanC: Island.frameSpan(f.name, "c")
            property vector4d spanR: Island.frameSpan(f.name, "r")
            property vector4d spanB: Island.frameSpan(f.name, "b")
            fragmentShader: Qt.resolvedUrl("../shaders/frame.frag.qsb")
        }
    }
}
