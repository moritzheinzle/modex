import QtQuick
import QtQuick.Shapes
import "../core"
// Filled shape with individually rounded corners (vector path, no canvas).
Shape {
    id: s
    property color fill: Theme.surface
    property color stroke: "transparent"
    property real tl: 0
    property real tr: 0
    property real br: 0
    property real bl: 0
    preferredRendererType: Shape.CurveRenderer
    layer.enabled: false
    ShapePath {
        fillColor: s.fill
        strokeColor: s.stroke
        strokeWidth: s.stroke.a > 0 ? 1 : 0
        startX: s.tl; startY: 0
        PathLine { x: s.width - s.tr; y: 0 }
        PathArc { x: s.width; y: s.tr; radiusX: s.tr; radiusY: s.tr; useLargeArc: false; direction: PathArc.Clockwise }
        PathLine { x: s.width; y: s.height - s.br }
        PathArc { x: s.width - s.br; y: s.height; radiusX: s.br; radiusY: s.br; direction: PathArc.Clockwise }
        PathLine { x: s.bl; y: s.height }
        PathArc { x: 0; y: s.height - s.bl; radiusX: s.bl; radiusY: s.bl; direction: PathArc.Clockwise }
        PathLine { x: 0; y: s.tl }
        PathArc { x: s.tl; y: 0; radiusX: s.tl; radiusY: s.tl; direction: PathArc.Clockwise }
    }
}
