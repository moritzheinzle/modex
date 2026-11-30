import QtQuick
import QtQuick.Shapes
import "../core"

// Progress ring (or arc segment). GPU curve renderer; the value animates only when it changes.
Item {
    id: r
    property real value: 0                 // 0..1
    property real thickness: Theme.sp(4)
    property color color: Theme.accent
    property color track: Theme.chipHover
    property real startAngle: -90          // degrees, 0 = 3 o'clock
    property real sweep: 360               // full ring; smaller for arcs
    property bool showTrack: true
    property bool animate: true
    default property alias content: inner.data
    implicitWidth: Theme.sp(28); implicitHeight: Theme.sp(28)
    property real shown: Math.max(0, Math.min(1, value))
    Behavior on shown { enabled: r.animate && Theme.motion; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: r.showTrack ? r.track : "transparent"; strokeWidth: r.thickness; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: (r.width - r.thickness) / 2; radiusY: (r.height - r.thickness) / 2; startAngle: r.startAngle; sweepAngle: r.sweep }
        }
        ShapePath {
            strokeColor: r.shown > 0.004 ? r.color : "transparent"; strokeWidth: r.thickness; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: r.width / 2; centerY: r.height / 2; radiusX: (r.width - r.thickness) / 2; radiusY: (r.height - r.thickness) / 2; startAngle: r.startAngle; sweepAngle: r.sweep * r.shown }
        }
    }
    Item { id: inner; anchors.fill: parent }
}
