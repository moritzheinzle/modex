import QtQuick
import "../config"

Item {
    id: root

    property real radius: 16
    property color surfaceColor: Theme.notchBg
    property bool enableCursorGlow: true
    property real glowRadius: 110
    property real pointerX: width * 0.5
    property real pointerY: height * 0.5
    property bool pointerActive: false

    readonly property bool isGlass: Config.theme === "glass"
    readonly property bool isPaper: Config.theme === "paper"

    // Main frosted glass body
    Rectangle {
        id: body
        anchors.fill: parent
        radius: root.radius
        color: root.surfaceColor
        clip: true

        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        // 1. Vertical optical refraction gradient (top specular sheen -> soft bottom caustics)
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            gradient: Gradient {
                GradientStop { position: 0.0;  color: root.isGlass ? Qt.rgba(1, 1, 1, 0.22) : (root.isPaper ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.07)) }
                GradientStop { position: 0.28; color: "transparent" }
                GradientStop { position: 0.82; color: "transparent" }
                GradientStop { position: 1.0;  color: root.isGlass ? Qt.rgba(0.35, 0.78, 0.98, 0.11) : "transparent" }
            }
        }

        // 2. Real-time cursor-tracking specular glass light spot
        Canvas {
            id: cursorGlow
            anchors.fill: parent
            visible: root.enableCursorGlow && root.pointerActive
            opacity: root.pointerActive ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (!root.pointerActive) return;
                const r = root.glowRadius;
                const g = ctx.createRadialGradient(root.pointerX, root.pointerY, 0, root.pointerX, root.pointerY, r);
                if (root.isPaper) {
                    g.addColorStop(0.0, "rgba(255, 255, 255, 0.52)");
                    g.addColorStop(1.0, "rgba(255, 255, 255, 0.0)");
                } else if (root.isGlass) {
                    g.addColorStop(0.0, "rgba(255, 255, 255, 0.24)");
                    g.addColorStop(0.45, "rgba(90, 200, 250, 0.10)");
                    g.addColorStop(1.0, "rgba(90, 200, 250, 0.0)");
                } else {
                    g.addColorStop(0.0, "rgba(255, 255, 255, 0.11)");
                    g.addColorStop(1.0, "rgba(255, 255, 255, 0.0)");
                }
                ctx.fillStyle = g;
                ctx.fillRect(0, 0, width, height);
            }
        }

        // 3. Fresnel inner luminous rim (Apple Liquid Glass signature edge)
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: "transparent"
            border.width: root.isGlass ? 1 : (root.isPaper ? 1 : 0)
            border.color: root.isGlass ? Qt.rgba(1, 1, 1, 0.30) : (root.isPaper ? Qt.rgba(0.1, 0.1, 0.09, 0.10) : "transparent")
        }
    }

    // Passive pointer tracker (never steals clicks or wheel events from child controls!)
    HoverHandler {
        id: glassHover
        onHoveredChanged: {
            root.pointerActive = hovered;
            if (hovered) cursorGlow.requestPaint();
        }
        onPointChanged: {
            root.pointerX = point.position.x;
            root.pointerY = point.position.y;
            if (root.pointerActive) cursorGlow.requestPaint();
        }
    }
}
