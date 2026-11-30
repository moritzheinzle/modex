import QtQuick
import "../config"

Item {
    id: root

    property string name: "sparkle"
    property int size: 15
    property color color: "#F5F5F7"
    property real strokeWidth: 1.5

    implicitWidth: size
    implicitHeight: size

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            if (width <= 0 || height <= 0) return;

            ctx.save();
            ctx.scale(width / 24.0, height / 24.0);

            ctx.strokeStyle = root.color;
            ctx.fillStyle = root.color;
            ctx.lineWidth = root.strokeWidth;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            const n = root.name;

            if (n === "wifi") {
                // 3 clean concentric top arcs + bottom dot
                // Arc 1 (outer)
                ctx.beginPath();
                ctx.arc(12, 20, 9, Math.PI * 1.22, Math.PI * 1.78);
                ctx.stroke();

                // Arc 2 (middle)
                ctx.beginPath();
                ctx.arc(12, 20, 6, Math.PI * 1.25, Math.PI * 1.75);
                ctx.stroke();

                // Arc 3 (inner)
                ctx.beginPath();
                ctx.arc(12, 20, 3, Math.PI * 1.3, Math.PI * 1.7);
                ctx.stroke();

                // Bottom dot
                ctx.beginPath();
                ctx.arc(12, 20, 1.2, 0, Math.PI * 2);
                ctx.fill();

            } else if (n === "wifi-off") {
                // wifi arcs + clean diagonal slash
                ctx.beginPath();
                ctx.arc(12, 20, 9, Math.PI * 1.22, Math.PI * 1.78);
                ctx.stroke();

                ctx.beginPath();
                ctx.arc(12, 20, 6, Math.PI * 1.25, Math.PI * 1.75);
                ctx.stroke();

                ctx.beginPath();
                ctx.arc(12, 20, 3, Math.PI * 1.3, Math.PI * 1.7);
                ctx.stroke();

                ctx.beginPath();
                ctx.arc(12, 20, 1.2, 0, Math.PI * 2);
                ctx.fill();

                // Slash
                ctx.beginPath();
                ctx.moveTo(4, 4);
                ctx.lineTo(20, 20);
                ctx.stroke();

            } else if (n === "volume") {
                // speaker trapezoid + 2 curved sound wave arcs
                // Speaker body
                ctx.beginPath();
                ctx.moveTo(4, 9);
                ctx.lineTo(8, 9);
                ctx.lineTo(13, 5);
                ctx.lineTo(13, 19);
                ctx.lineTo(8, 15);
                ctx.lineTo(4, 15);
                ctx.closePath();
                ctx.stroke();
                ctx.fill();

                // Wave 1
                ctx.beginPath();
                ctx.arc(13, 12, 5, -Math.PI * 0.35, Math.PI * 0.35);
                ctx.stroke();

                // Wave 2
                ctx.beginPath();
                ctx.arc(13, 12, 8.5, -Math.PI * 0.35, Math.PI * 0.35);
                ctx.stroke();

            } else if (n === "volume-low") {
                // speaker + 1 sound wave arc
                ctx.beginPath();
                ctx.moveTo(4, 9);
                ctx.lineTo(8, 9);
                ctx.lineTo(13, 5);
                ctx.lineTo(13, 19);
                ctx.lineTo(8, 15);
                ctx.lineTo(4, 15);
                ctx.closePath();
                ctx.stroke();
                ctx.fill();

                ctx.beginPath();
                ctx.arc(13, 12, 5, -Math.PI * 0.35, Math.PI * 0.35);
                ctx.stroke();

            } else if (n === "volume-mute") {
                // speaker + clean small x
                ctx.beginPath();
                ctx.moveTo(4, 9);
                ctx.lineTo(8, 9);
                ctx.lineTo(13, 5);
                ctx.lineTo(13, 19);
                ctx.lineTo(8, 15);
                ctx.lineTo(4, 15);
                ctx.closePath();
                ctx.stroke();
                ctx.fill();

                // Small X on right
                ctx.beginPath();
                ctx.moveTo(16, 9);
                ctx.lineTo(21, 15);
                ctx.moveTo(21, 9);
                ctx.lineTo(16, 15);
                ctx.stroke();

            } else if (n === "bluetooth") {
                // crisp geometric Bluetooth rune
                ctx.beginPath();
                ctx.moveTo(12, 3);
                ctx.lineTo(12, 21);
                ctx.lineTo(17, 16);
                ctx.lineTo(7, 9);
                ctx.lineTo(17, 8);
                ctx.lineTo(12, 3);
                ctx.stroke();

                ctx.beginPath();
                ctx.moveTo(12, 21);
                ctx.lineTo(17, 16);
                ctx.lineTo(7, 15);
                ctx.lineTo(12, 12);
                ctx.stroke();

            } else if (n === "controls") {
                // Apple macOS Control Center icon: two horizontal pill tracks with opposite circular knobs (top right, bottom left!)
                // Top track y=8, knob at right (x=16)
                ctx.beginPath();
                ctx.moveTo(5, 8);
                ctx.lineTo(19, 8);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(16, 8, 3.5, 0, Math.PI * 2);
                ctx.fillStyle = root.color;
                ctx.fill();
                ctx.stroke();

                // Bottom track y=16, knob at left (x=8)
                ctx.beginPath();
                ctx.moveTo(5, 16);
                ctx.lineTo(19, 16);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(8, 16, 3.5, 0, Math.PI * 2);
                ctx.fillStyle = root.color;
                ctx.fill();
                ctx.stroke();

            } else if (n === "sun") {
                // clean center circle + 8 short radial rays
                ctx.beginPath();
                ctx.arc(12, 12, 5, 0, Math.PI * 2);
                ctx.stroke();

                for (let i = 0; i < 8; i++) {
                    const angle = (i * Math.PI) / 4;
                    const x1 = 12 + Math.cos(angle) * 7;
                    const y1 = 12 + Math.sin(angle) * 7;
                    const x2 = 12 + Math.cos(angle) * 10;
                    const y2 = 12 + Math.sin(angle) * 10;
                    ctx.beginPath();
                    ctx.moveTo(x1, y1);
                    ctx.lineTo(x2, y2);
                    ctx.stroke();
                }

            } else if (n === "moon") {
                // crisp crescent moon
                ctx.beginPath();
                ctx.arc(12, 12, 8, -Math.PI * 0.75, Math.PI * 0.75, false);
                ctx.arc(14.5, 12, 6.8, Math.PI * 0.72, -Math.PI * 0.72, true);
                ctx.closePath();
                ctx.stroke();
                ctx.fill();

            } else if (n === "sparkle") {
                // 4-point Apple Intelligence / Gemini star sparkle
                ctx.beginPath();
                ctx.moveTo(12, 2);
                ctx.quadraticCurveTo(12, 12, 22, 12);
                ctx.quadraticCurveTo(12, 12, 12, 22);
                ctx.quadraticCurveTo(12, 12, 2, 12);
                ctx.quadraticCurveTo(12, 12, 12, 2);
                ctx.closePath();
                ctx.fill();

            } else if (n === "search") {
                // crisp magnifying glass
                ctx.beginPath();
                ctx.arc(10, 10, 6, 0, Math.PI * 2);
                ctx.stroke();

                ctx.beginPath();
                ctx.moveTo(14.5, 14.5);
                ctx.lineTo(20, 20);
                ctx.stroke();

            } else if (n === "grid") {
                // 2x2 rounded squares (Niri Overview)
                const sz = 7;
                const r = 2;
                // Top-left
                ctx.beginPath();
                ctx.roundedRect(3, 3, sz, sz, r);
                ctx.stroke();
                // Top-right
                ctx.beginPath();
                ctx.roundedRect(14, 3, sz, sz, r);
                ctx.stroke();
                // Bottom-left
                ctx.beginPath();
                ctx.roundedRect(3, 14, sz, sz, r);
                ctx.stroke();
                // Bottom-right
                ctx.beginPath();
                ctx.roundedRect(14, 14, sz, sz, r);
                ctx.stroke();

            } else if (n === "timer") {
                // clean stopwatch circle + top button + hand
                ctx.beginPath();
                ctx.arc(12, 13, 7.5, 0, Math.PI * 2);
                ctx.stroke();

                // Top stem / button
                ctx.beginPath();
                ctx.moveTo(10, 3.5);
                ctx.lineTo(14, 3.5);
                ctx.moveTo(12, 3.5);
                ctx.lineTo(12, 5.5);
                ctx.stroke();

                // Hand
                ctx.beginPath();
                ctx.moveTo(12, 13);
                ctx.lineTo(15, 10);
                ctx.stroke();

            } else if (n === "play") {
                ctx.beginPath();
                ctx.moveTo(6, 4);
                ctx.lineTo(20, 12);
                ctx.lineTo(6, 20);
                ctx.closePath();
                ctx.fill();
                ctx.stroke();

            } else if (n === "pause") {
                ctx.beginPath();
                ctx.roundedRect(6, 4, 3.5, 16, 1);
                ctx.roundedRect(14.5, 4, 3.5, 16, 1);
                ctx.fill();

            } else if (n === "prev") {
                ctx.beginPath();
                ctx.moveTo(5, 4);
                ctx.lineTo(5, 20);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(19, 4);
                ctx.lineTo(8, 12);
                ctx.lineTo(19, 20);
                ctx.closePath();
                ctx.fill();
                ctx.stroke();

            } else if (n === "next") {
                ctx.beginPath();
                ctx.moveTo(5, 4);
                ctx.lineTo(16, 12);
                ctx.lineTo(5, 20);
                ctx.closePath();
                ctx.fill();
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(19, 4);
                ctx.lineTo(19, 20);
                ctx.stroke();

            } else if (n === "terminal") {
                // rounded rectangle with >_
                ctx.beginPath();
                ctx.roundedRect(3, 4, 18, 16, 3);
                ctx.stroke();

                ctx.beginPath();
                ctx.moveTo(7, 9);
                ctx.lineTo(10, 12);
                ctx.lineTo(7, 15);
                ctx.moveTo(12, 16);
                ctx.lineTo(15, 16);
                ctx.stroke();

            } else if (n === "close") {
                // crisp x
                ctx.beginPath();
                ctx.moveTo(6, 6);
                ctx.lineTo(18, 18);
                ctx.moveTo(18, 6);
                ctx.lineTo(6, 18);
                ctx.stroke();
            } else {
                // Fallback sparkle
                ctx.beginPath();
                ctx.moveTo(12, 2);
                ctx.quadraticCurveTo(12, 12, 22, 12);
                ctx.quadraticCurveTo(12, 12, 12, 22);
                ctx.quadraticCurveTo(12, 12, 2, 12);
                ctx.quadraticCurveTo(12, 12, 12, 2);
                ctx.closePath();
                ctx.fill();
            }

            ctx.restore();
        }
    }

    onNameChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()
    onStrokeWidthChanged: canvas.requestPaint()
}
