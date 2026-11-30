import QtQuick
import "../config"

Item {
    id: root

    property real value: 0        // 0..100
    property color arcColor: Theme.accent
    property real strokeWidth: 3.5
    property string label: ""
    property string valueText: Math.round(value) + "%"
    property bool showCenterText: true

    property real animatedValue: value
    Behavior on animatedValue { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    onAnimatedValueChanged: gaugeCanvas.requestPaint()
    onArcColorChanged: gaugeCanvas.requestPaint()

    Canvas {
        id: gaugeCanvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const cx = width / 2;
            const cy = height / 2;
            const r = Math.min(cx, cy) - root.strokeWidth - 1;
            if (r <= 1) return;

            const startA = -Math.PI * 0.5;
            const pct = Math.max(0.02, Math.min(1.0, root.animatedValue / 100.0));
            const endA = startA + Math.PI * 2 * pct;

            // Background track ring
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = Theme.isLight ? "rgba(26,25,23,0.10)" : "rgba(255,255,255,0.10)";
            ctx.lineWidth = root.strokeWidth;
            ctx.stroke();

            // Soft luminous halo behind active arc
            ctx.beginPath();
            ctx.arc(cx, cy, r, startA, endA);
            ctx.strokeStyle = Qt.rgba(root.arcColor.r, root.arcColor.g, root.arcColor.b, 0.28);
            ctx.lineWidth = root.strokeWidth + 3;
            ctx.lineCap = "round";
            ctx.stroke();

            // Crisp active arc
            ctx.beginPath();
            ctx.arc(cx, cy, r, startA, endA);
            ctx.strokeStyle = root.arcColor;
            ctx.lineWidth = root.strokeWidth;
            ctx.lineCap = "round";
            ctx.stroke();
        }
    }

    Column {
        anchors.centerIn: parent
        visible: root.showCenterText
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.valueText
            font.family: Theme.fontMono
            font.pixelSize: Math.max(9, Math.round(root.width * 0.21))
            font.weight: Font.DemiBold
            color: Theme.textPrimary
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.label.length > 0
            text: root.label
            font.family: Theme.fontSans
            font.pixelSize: Math.max(8, Math.round(root.width * 0.14))
            color: Theme.textMuted
        }
    }
}
