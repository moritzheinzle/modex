import QtQuick
import QtQuick.Shapes
import "../core"
import "icons/IconData.js" as D

// One line icon from the islands' tested set (icons/ links to quickshell/components/icons): 24x24 grid, centred, round caps,
// one stroke weight. The box is square with whole even pixels so icons line up with each other and with text.
Item {
    id: ic
    property string name: ""
    property int size: 18
    property color color: Pal.text
    property real strokeWidth: 1.75
    property real level: -1
    property bool charging: false
    readonly property var alias: ({ chevron: "chevron-right", "volume-mute": "volume:0", undo: "retry", layers: "window" })
    readonly property int px: Math.max(2, Math.round(size / 2) * 2)
    readonly property var res: { const r = D.resolve(alias[name] || name); if (level >= 0) r.lv = level; return r; }
    readonly property bool isKnown: name === "" || D.known(res)
    readonly property var ps: D.paths(res, charging)
    implicitWidth: px; implicitHeight: px; width: px; height: px
    visible: name !== ""
    onIsKnownChanged: if (!isKnown) console.warn("modex: unknown icon " + name)
    Component.onCompleted: if (!isKnown) console.warn("modex: unknown icon " + name)
    // path prefix: "~" outline that may be filled, "!" always filled, "?" drawn dim
    function join(flag) { let s = ""; for (const p of ps) { const f = (p[0] === "~" || p[0] === "!" || p[0] === "?") ? p[0] : ""; if (f === flag) s += f ? p.substring(1) : p; } return s; }
    Shape {
        x: D.offset(ic.res)[0] * ic.px / 24
        y: D.offset(ic.res)[1] * ic.px / 24
        width: 24; height: 24
        scale: ic.px / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: ic.color; strokeWidth: ic.strokeWidth; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; fillColor: "transparent"
            PathSvg { path: ic.join("~") + ic.join("") } }
        ShapePath { strokeColor: "transparent"; strokeWidth: 0; fillColor: ic.color
            PathSvg { path: ic.join("!") } }
        ShapePath { strokeColor: Qt.alpha(ic.color, 0.3); strokeWidth: ic.strokeWidth; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; fillColor: "transparent"
            PathSvg { path: ic.join("?") } }
    }
}
