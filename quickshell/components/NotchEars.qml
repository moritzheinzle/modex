import QtQuick
import "../config"

Canvas {
    id: root

    property bool isLeft: true
    property color fillColor: Theme.notchBg
    width: Theme.earSize
    height: Theme.earSize

    onFillColorChanged: requestPaint()
    onIsLeftChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        ctx.fillStyle = fillColor;
        ctx.beginPath();

        var w = width;
        var h = height;

        if (isLeft) {
            // Left ear sits to the LEFT of the notch:
            // top edge touches y=0, right edge touches notch left wall (x=w).
            // Curve connects (0, 0) smoothly down to (w, h) curving inward toward (w, 0).
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(w, h);
            ctx.quadraticCurveTo(w, 0, 0, 0);
        } else {
            // Right ear sits to the RIGHT of the notch:
            // top edge touches y=0, left edge touches notch right wall (x=0).
            // Curve connects (0, h) smoothly up to (w, 0) curving inward toward (0, 0).
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(0, h);
            ctx.quadraticCurveTo(0, 0, w, 0);
        }

        ctx.closePath();
        ctx.fill();
    }
}
