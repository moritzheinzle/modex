import QtQuick
import QtQuick.Shapes
import "../core"

// A small history line (values 0..100, newest at the right) with a soft fill under it.
Item {
    id: s
    property var values: []
    property int count: 60                 // samples across the full width
    property color color: Theme.accent
    property real thickness: 1.5
    readonly property var pts: {
        let v = values.slice(-count);
        if (v.length > 0) while (v.length < count) v.unshift(v[0]);      // a full line from the first sample on
        const step = width / Math.max(1, count - 1), x0 = width - (v.length - 1) * step;
        return v.map((p, i) => Qt.point(x0 + i * step, 1 + (height - 2) * (1 - Math.max(0, Math.min(100, p)) / 100)));
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.alpha(Theme.text, 0.12) }
    Shape {
        anchors.fill: parent; visible: s.pts.length > 1; preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: "transparent"
            fillGradient: LinearGradient { y1: 0; y2: s.height; x1: 0; x2: 0
                GradientStop { position: 0; color: Theme.alpha(s.color, 0.32) } GradientStop { position: 1; color: Theme.alpha(s.color, 0.02) } }
            PathPolyline { path: s.pts.length > 1 ? s.pts.concat([Qt.point(s.pts[s.pts.length - 1].x, s.height), Qt.point(s.pts[0].x, s.height), s.pts[0]]) : [] } }
        ShapePath { strokeColor: s.color; strokeWidth: s.thickness; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathPolyline { path: s.pts.length > 1 ? s.pts : [] } }
    }
}
