import QtQuick

// The one bar style of both shells (progress, level, meter, slider track): a soft capsule with a rounded, gently lit
// fill. Colours come from the caller: `fill` is the accent, `ink` the text colour (the track is a faint wash of it, so
// it reads on light and dark). The value glides; set animate false while dragging. No imports from a shell.
Item {
    id: b
    property real value: 0                  // 0..1
    property color fill: "#7aa2ff"
    property color ink: "#ffffff"
    property bool vertical: false
    property bool animate: true
    property bool knob: false               // slider handle at the end of the fill
    property real radius: Math.min(width, height) / 2
    implicitWidth: vertical ? 8 : 120
    implicitHeight: vertical ? 24 : 8
    property real shown: Math.max(0, Math.min(1, value || 0))
    Behavior on shown { enabled: b.animate; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    function wash(a) { return Qt.rgba(ink.r, ink.g, ink.b, a); }
    readonly property real thick: vertical ? width : height
    readonly property real len: vertical ? height : width

    Rectangle { anchors.fill: parent; radius: b.radius; color: b.wash(0.17); border.width: 1; border.color: b.wash(0.09) }
    Rectangle {
        id: f
        // never shorter than it is thick, so the end stays round; a zero value shows nothing
        readonly property real ext: Math.max(b.thick, b.len * b.shown)
        visible: b.shown > 0.002
        width: b.vertical ? b.width : ext
        height: b.vertical ? ext : b.height
        y: b.vertical ? b.height - ext : 0
        radius: b.radius
        gradient: Gradient {
            orientation: b.vertical ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: 0; color: b.vertical ? Qt.lighter(b.fill, 1.16) : b.fill }
            GradientStop { position: 1; color: b.vertical ? b.fill : Qt.lighter(b.fill, 1.16) }
        }
        // soft light along the upper half
        Rectangle {
            visible: b.thick >= 5
            x: b.vertical ? 1 : Math.min(2, f.radius / 2); y: 1
            width: b.vertical ? Math.max(1, f.width / 2 - 1) : Math.max(0, f.width - 2 * x)
            height: b.vertical ? Math.max(0, f.height - 2) : Math.max(1, f.height * 0.46 - 1)
            radius: Math.min(width, height) / 2
            gradient: Gradient {
                orientation: b.vertical ? Gradient.Horizontal : Gradient.Vertical
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.34) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0.04) }
            }
        }
    }
    Rectangle {
        visible: b.knob
        width: b.thick + 8; height: width; radius: width / 2
        x: b.vertical ? (b.width - width) / 2 : Math.max(0, Math.min(b.width - width, b.width * b.shown - width / 2))
        y: b.vertical ? Math.max(0, Math.min(b.height - height, b.height * (1 - b.shown) - height / 2)) : (b.height - height) / 2
        color: "#ffffff"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.22)
        Rectangle { anchors.centerIn: parent; width: parent.width + 4; height: width; radius: width / 2; z: -1; color: Qt.rgba(0, 0, 0, 0.14) }
    }
}
