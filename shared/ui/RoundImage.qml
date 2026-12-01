import QtQuick

// A picture with truly rounded corners (Item.clip only cuts rectangles), cropped to fill. Hidden until loaded.
Item {
    id: r
    property url source
    property real radius: 8
    property int pixels: 128                 // decode size
    readonly property bool ready: img.status === Image.Ready
    visible: ready
    Image { id: img; source: r.source; visible: false; asynchronous: true; sourceSize.width: r.pixels; mipmap: true }
    ShaderEffect {
        anchors.fill: parent
        property variant source: img
        property vector2d size: Qt.vector2d(width, height)
        property real radius: r.radius
        property real aspect: img.implicitHeight > 0 ? img.implicitWidth / img.implicitHeight : 1
        fragmentShader: Qt.resolvedUrl("roundimg.frag.qsb")
    }
}
