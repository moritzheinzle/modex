import QtQuick
import "../core"

// Glowing assistant orb. GPU shader; if it cannot be loaded, layered gradients are drawn instead.
Item {
    id: o
    property real amp: 0          // 0 calm .. 1 thinking
    implicitWidth: Theme.sp(40); implicitHeight: Theme.sp(40)
    function v4(c) { return Qt.vector4d(c.r, c.g, c.b, c.a); }
    ShaderEffect {
        id: fx
        anchors.fill: parent
        property real time: Island.orbTime
        property real amp: o.amp
        property vector4d colA: o.v4(Qt.rgba(0.35, 0.62, 1.0, 1))
        property vector4d colB: o.v4(Qt.rgba(0.82, 0.40, 1.0, 1))
        property vector4d colC: o.v4(Qt.rgba(1.0, 0.58, 0.40, 1))
        fragmentShader: Qt.resolvedUrl("../shaders/orb.frag.qsb")
        visible: status !== ShaderEffect.Error
    }
    // fallback
    Rectangle {
        visible: fx.status === ShaderEffect.Error
        anchors.centerIn: parent; width: parent.width * 0.7; height: width; radius: width / 2
        gradient: Gradient { orientation: Gradient.Vertical
            GradientStop { position: 0; color: "#8AB4F8" } GradientStop { position: 1; color: "#C792EA" } }
        SequentialAnimation on opacity { running: parent.visible && o.amp > 0 && Theme.motion; loops: Animation.Infinite
            NumberAnimation { to: 0.55; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine } }
    }
}
