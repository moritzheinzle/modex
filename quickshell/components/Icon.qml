import QtQuick
import QtQuick.Shapes
import Quickshell
import "../core"
import "icons/IconData.js" as D
import "icons/IconReg.js" as Reg

// One line icon from icons/IconData.js: 24x24 grid, round caps and joins, one stroke weight, tinted by `color`.
// `name` is an icon name, "name:level" (battery 0..1, wifi 0..3, volume 0..2) or an old Nerd Font character.
// The box is square, whole even pixels, and its position is snapped to whole device pixels.
// Roles: bar 16, tile 20, hero 28, list 18 (see Icon.bar / tile / hero / list).
Item {
    id: ic
    readonly property int bar: 16
    readonly property int tile: 20
    readonly property int hero: 28
    readonly property int list: 18
    property string name: ""
    property int size: 16
    property color color: Theme.text
    property bool filled: false
    property real strokeWidth: 1.75
    property real level: -1            // overrides the ":level" part of the name
    property bool charging: false      // battery: bolt over the body
    property string check: ""          // test-only alignment role: "box" = must sit at the centre of its parent
    readonly property int px: Math.max(2, Math.round(size / 2) * 2)
    readonly property var res: { const r = D.resolve(name); if (level >= 0) r.lv = level; return r; }
    readonly property bool isKnown: name === "" || D.known(res)
    readonly property var ps: D.paths(res, charging)
    readonly property real k: px / 24
    readonly property color cutout: Theme.lum(color) > 0.55 ? "#101214" : "#FFFFFF"
    implicitWidth: px
    implicitHeight: px
    width: px
    height: px
    visible: name !== ""
    // joined sub-paths by style
    function join(flag) { let s = ""; for (const p of ps) { const f = (p[0] === "~" || p[0] === "!" || p[0] === "?") ? p[0] : ""; if (f === flag) s += (f ? p.substring(1) : p); } return s; }
    readonly property string dFill: join("~")
    readonly property string dLine: join("")
    readonly property string dSolid: join("!")
    readonly property string dDim: join("?")

    // snap to whole device pixels
    property real snapX: 0
    property real snapY: 0
    function snap() {
        if (!ic.visible || !ic.parent) return;
        const win = ic.Window.window;
        const dpr = win ? win.devicePixelRatio : 1;
        const p = ic.mapToItem(null, 0, 0);
        const sx = Math.round(p.x * dpr) / dpr - p.x, sy = Math.round(p.y * dpr) / dpr - p.y;
        if (Math.abs(sx - snapX) > 0.001) snapX = sx;
        if (Math.abs(sy - snapY) > 0.001) snapY = sy;
    }
    onXChanged: Qt.callLater(snap)
    onYChanged: Qt.callLater(snap)
    onVisibleChanged: Qt.callLater(snap)
    onParentChanged: Qt.callLater(snap)
    Connections { target: ic.parent; ignoreUnknownSignals: true
        function onWidthChanged() { Qt.callLater(ic.snap); }
        function onHeightChanged() { Qt.callLater(ic.snap); }
        function onXChanged() { Qt.callLater(ic.snap); }
        function onYChanged() { Qt.callLater(ic.snap); } }
    readonly property bool _test: Quickshell.env("MODEX_TEST") === "1"
    Component.onCompleted: { Qt.callLater(snap); if (_test) { Reg.addIcon(ic); if (!isKnown) Reg.markUnknown(name); } }
    Component.onDestruction: if (_test) Reg.delIcon(ic)

    Shape {
        id: sh
        x: D.offset(ic.res)[0] * ic.k + ic.snapX
        y: D.offset(ic.res)[1] * ic.k + ic.snapY
        width: 24; height: 24
        scale: ic.k
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        // ~ paths: outline, filled with the colour in the filled variant
        ShapePath { strokeColor: ic.color; strokeWidth: ic.strokeWidth; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            fillColor: ic.filled ? ic.color : "transparent"
            PathSvg { path: ic.dFill } }
        // plain outline parts (details are cut out of a filled body)
        ShapePath { strokeColor: ic.filled && ic.dFill !== "" ? ic.cutout : ic.color; strokeWidth: ic.strokeWidth; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            fillColor: "transparent"
            PathSvg { path: ic.dLine } }
        // always-filled dots and fills
        ShapePath { strokeColor: "transparent"; strokeWidth: 0; fillColor: ic.filled && ic.dFill !== "" ? ic.cutout : ic.color
            PathSvg { path: ic.dSolid } }
        // inactive parts (wifi arcs above the signal)
        ShapePath { strokeColor: Qt.alpha(ic.color, 0.3); strokeWidth: ic.strokeWidth; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            fillColor: "transparent"
            PathSvg { path: ic.dDim } }
    }
}
