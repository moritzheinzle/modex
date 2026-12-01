import QtQuick
import "../core"
// Layer effect: soft fade of the edges (px feather: top, right, bottom, left). Use as `layer.effect: EdgeFade { feather: ... }`.
ShaderEffect {
    property vector2d size: Qt.vector2d(width, height)
    property vector4d feather: Qt.vector4d(0, 0, 0, 0)
    fragmentShader: Qt.resolvedUrl("../shaders/edgefade.frag.qsb")
}
