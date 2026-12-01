import QtQuick
import "../core"
import "../components"
import "../light"

// The one shader instance of the split group (see shaders/group.frag): the boxes of the drops, joined by a smooth minimum whose blend
// goes from fused to separate. It covers the window; visible only while the group is shown, so nothing is drawn at rest.
Item {
    id: g
    property var boxes: []          // array of vector4d (x, y, w, h) in window px, up to 5
    property real blend: 0          // px
    property bool shown: false
    property real radius: Math.min(Theme.sp(26), Theme.radius * 1.4)
    property bool attach: false
    property bool cut: false          // box 0 is drawn elsewhere (the status island under a falling drop)
    property color tint: Theme.panel
    visible: shown
    function box(i) { return i < boxes.length ? boxes[i] : Qt.vector4d(0, 0, 0, 0); }
    ShaderEffect {
        x: 0; y: 0; width: g.width; height: g.height
        property vector2d size: Qt.vector2d(width, height)
        property vector4d b0: g.box(0)
        property vector4d b1: g.box(1)
        property vector4d b2: g.box(2)
        property vector4d b3: g.box(3)
        property vector4d b4: g.box(4)
        property real k: g.blend
        property real rad: g.radius
        property real attach: g.attach ? 1 : 0
        property real fk: Theme.sp(28)
        property vector4d tint: Qt.vector4d(g.tint.r, g.tint.g, g.tint.b, g.tint.a)
        property vector4d rimColor: Theme.mat === "outline" ? Qt.vector4d(Theme.text.r, Theme.text.g, Theme.text.b, 1)
            : (Theme.blur ? Qt.vector4d(1, 1, 1, Theme.light ? 0.85 : 0.55) : Qt.vector4d(Theme.rim.r, Theme.rim.g, Theme.rim.b, Theme.rim.a))
        property vector4d shadowColor: Qt.vector4d(Theme.shadowColor.r, Theme.shadowColor.g, Theme.shadowColor.b, Theme.shadowColor.a)
        property real glassAmt: Theme.glassAmt
        property real rimK: Theme.rimK
        property real outlineW: Theme.outlineW
        property real margin: Theme.glassMargin
        property real cut: g.cut ? 1 : 0
        fragmentShader: Qt.resolvedUrl("../shaders/group.frag.qsb")
    }
}
