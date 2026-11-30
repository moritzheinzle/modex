import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../config"
import "../services"
import "./views"

PanelWindow {
    id: win

    required property var screenObj
    screen: screenObj

    readonly property string outputName: screenObj ? screenObj.name : ""
    readonly property bool isFocusedOutput: NiriService.focusedOutput === outputName || NiriService.focusedOutput === ""
    readonly property string activeState: isFocusedOutput ? Config.notchState : "idle"
    readonly property bool showSatellite: isFocusedOutput && Config.layout === "magnetic" && MediaService.isPlaying && activeState !== "media"

    readonly property int targetWidth: {
        if (!isFocusedOutput) return 132;
        switch (activeState) {
            case "hub":      return 424;
            case "notif":    return 392;
            case "media":    return 384;
            case "osd":      return 304;
            case "gemini":   return 510;
            case "custom":   return 376;
            default:         return 216;
        }
    }

    readonly property int targetHeight: {
        if (!isFocusedOutput) return 26;
        switch (activeState) {
            case "hub":      return 146;
            case "notif":    return 84;
            case "media":    return 112;
            case "osd":      return 56;
            case "gemini":   return (Config.assistantResponse.length > 0 || Config.assistantTools.length > 0 || Config.assistantMode === "confirm") ? 248 : 138;
            case "custom":   return 76;
            default:         return Theme.stripHeight; // Exact 36px match with TopStripWindow!
        }
    }

    readonly property real targetRadius: activeState === "idle" ? 16 : 26
    readonly property real earRadius: activeState === "idle" ? 14 : 18

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 280
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "modex-notch"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (isFocusedOutput && activeState === "gemini")
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    // Click-through everywhere outside the unified notch + satellite
    mask: Region {
        item: hitRegion
    }

    Timer {
        id: leaveTimer
        interval: 350
        onTriggered: {
            if (!Config.notchPinned && Config.notchState === "hub") {
                Config.notchState = "idle";
            }
        }
    }

    Item {
        id: hitRegion
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: notchFrame.width + (satellite.visible ? satellite.width + 10 : 0)
        height: Math.max(notchFrame.height + 4, Theme.stripHeight)

        HoverHandler {
            id: notchHover
            onHoveredChanged: {
                if (!win.isFocusedOutput) return;
                if (hovered) {
                    leaveTimer.stop();
                    if (!Config.notchPinned && Config.notchState === "idle") {
                        Config.notchState = "hub";
                    }
                } else {
                    if (!Config.notchPinned && Config.notchState === "hub") {
                        leaveTimer.restart();
                    }
                }
            }
        }

        // Single unified geometric container (ears + body = ONE continuous mathematical curve, zero seams!)
        Item {
            id: notchFrame
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
            }

            property real bodyW: win.targetWidth
            property real bodyH: win.targetHeight
            property real botR: win.targetRadius
            property real earR: win.earRadius

            Behavior on bodyW { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutBack; easing.overshoot: 0.45 } }
            Behavior on bodyH { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutBack; easing.overshoot: 0.35 } }
            Behavior on botR  { NumberAnimation { duration: Theme.animMedium; easing.type: Easing.OutCubic } }
            Behavior on earR  { NumberAnimation { duration: Theme.animMedium; easing.type: Easing.OutCubic } }

            width: bodyW + earR * 2
            height: bodyH

            Canvas {
                id: notchCanvas
                anchors.fill: parent
                antialiasing: true

                property color fillCol: Theme.notchBg
                property color rimCol: win.activeState === "gemini" ? Theme.accent : Theme.border
                property real rimWidth: win.activeState === "gemini" ? 2.4 : (Config.theme === "glass" ? 1.2 : 0.0)
                property real glowPhase: 0.0
                property real pointerX: width * 0.5
                property real pointerY: height * 0.5
                property bool pointerInside: notchHover.hovered
                property real bw: notchFrame.bodyW
                property real bh: notchFrame.bodyH
                property real br: notchFrame.botR
                property real er: notchFrame.earR

                Connections {
                    target: notchHover
                    function onPointChanged() {
                        notchCanvas.pointerX = notchHover.point.position.x;
                        notchCanvas.pointerY = notchHover.point.position.y;
                        notchCanvas.requestPaint();
                    }
                    function onHoveredChanged() {
                        notchCanvas.requestPaint();
                    }
                }

                Timer {
                    interval: 16
                    running: win.activeState === "gemini"
                    repeat: true
                    onTriggered: {
                        notchCanvas.glowPhase += 0.07;
                        notchCanvas.requestPaint();
                    }
                }

                onFillColChanged: requestPaint()
                onRimColChanged: requestPaint()
                onRimWidthChanged: requestPaint()
                onBwChanged: requestPaint()
                onBhChanged: requestPaint()
                onBrChanged: requestPaint()
                onErChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const e = Math.min(er, bh * 0.45);
                    const r = Math.min(br, bh - e, bw * 0.45);
                    const xL = e;
                    const xR = width - e;
                    const h = height - (rimWidth > 0 ? rimWidth : 0);

                    // Single mathematically continuous Apple notch path
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    ctx.arcTo(xL, 0, xL, e, e);
                    ctx.lineTo(xL, h - r);
                    ctx.arcTo(xL, h, xL + r, h, r);
                    ctx.lineTo(xR - r, h);
                    ctx.arcTo(xR, h, xR, h - r, r);
                    ctx.lineTo(xR, e);
                    ctx.arcTo(xR, 0, width, 0, e);
                    ctx.closePath();

                    ctx.save();
                    ctx.fillStyle = fillCol;
                    ctx.fill();
                    ctx.clip();

                    // Liquid Glass internal optical refraction sheen
                    if (Config.theme === "glass") {
                        const sheenG = ctx.createLinearGradient(0, 0, 0, height);
                        sheenG.addColorStop(0.0, "rgba(255, 255, 255, 0.20)");
                        sheenG.addColorStop(0.32, "rgba(255, 255, 255, 0.0)");
                        sheenG.addColorStop(0.80, "rgba(255, 255, 255, 0.0)");
                        sheenG.addColorStop(1.0, "rgba(90, 200, 250, 0.14)");
                        ctx.fillStyle = sheenG;
                        ctx.fillRect(0, 0, width, height);
                    }

                    // Cursor-tracking specular light refraction spot inside the notch
                    if (pointerInside) {
                        const lg = ctx.createRadialGradient(pointerX, pointerY, 0, pointerX, pointerY, 130);
                        if (Config.theme === "glass") {
                            lg.addColorStop(0.0, "rgba(255, 255, 255, 0.22)");
                            lg.addColorStop(0.5, "rgba(90, 200, 250, 0.09)");
                            lg.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                        } else {
                            lg.addColorStop(0.0, "rgba(255, 255, 255, 0.09)");
                            lg.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
                        }
                        ctx.fillStyle = lg;
                        ctx.fillRect(0, 0, width, height);
                    }
                    ctx.restore();

                    // Continuous curved outer rim: Siri rainbow wave (AI) OR chromatic Liquid Glass rim
                    if (rimWidth > 0) {
                        ctx.beginPath();
                        ctx.moveTo(0, 0.5);
                        ctx.arcTo(xL, 0.5, xL, e, e);
                        ctx.lineTo(xL, h - r);
                        ctx.arcTo(xL, h, xL + r, h, r);
                        ctx.lineTo(xR - r, h);
                        ctx.arcTo(xR, h, xR, h - r, r);
                        ctx.lineTo(xR, e);
                        ctx.arcTo(xR, 0.5, width, 0.5, e);

                        if (win.activeState === "gemini") {
                            const shift = Math.sin(glowPhase) * width * 0.35;
                            const siriGrad = ctx.createLinearGradient(shift, 0, width + shift, height);
                            siriGrad.addColorStop(0.0, "#4285F4");
                            siriGrad.addColorStop(0.32, "#BF5AF2");
                            siriGrad.addColorStop(0.65, "#FF2D55");
                            siriGrad.addColorStop(1.0, "#5AC8FA");
                            ctx.strokeStyle = siriGrad;
                        } else if (Config.theme === "glass") {
                            const glassRim = ctx.createLinearGradient(0, 0, width, height);
                            glassRim.addColorStop(0.0, "rgba(255, 255, 255, 0.45)");
                            glassRim.addColorStop(0.5, "rgba(90, 200, 250, 0.32)");
                            glassRim.addColorStop(1.0, "rgba(198, 140, 255, 0.36)");
                            ctx.strokeStyle = glassRim;
                        } else {
                            ctx.strokeStyle = rimCol;
                        }
                        ctx.lineWidth = rimWidth;
                        ctx.stroke();
                    }
                }
            }

            // Content area strictly inset inside the center body (between the ears)
            Item {
                id: contentBox
                x: notchFrame.earR + 14
                y: 0
                width: Math.max(0, notchFrame.bodyW - 28)
                height: notchFrame.bodyH
                clip: true

                IdleView {
                    anchors.fill: parent
                    outputName: win.outputName
                    isFocusedOutput: win.isFocusedOutput
                    opacity: win.activeState === "idle" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                HoverHubView {
                    anchors.fill: parent
                    opacity: win.activeState === "hub" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 170 } }
                }

                NotificationView {
                    anchors.fill: parent
                    opacity: win.activeState === "notif" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 170 } }
                }

                MediaView {
                    anchors.fill: parent
                    opacity: win.activeState === "media" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 170 } }
                }

                OsdView {
                    anchors.fill: parent
                    opacity: win.activeState === "osd" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                CalendarControlsView {
                    anchors.fill: parent
                    opacity: win.activeState === "calendar" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 170 } }
                }

                AssistantView {
                    anchors.fill: parent
                    opacity: win.activeState === "gemini" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 170 } }
                }

                // Custom IPC Display
                RowLayout {
                    anchors.fill: parent
                    spacing: 12
                    opacity: win.activeState === "custom" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 170 } }

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 10
                        color: Theme.chipBg
                        Text {
                            anchors.centerIn: parent
                            text: Config.customIcon
                            font.pixelSize: 15
                            color: Theme.accent
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: Config.customTitle
                            font.family: Theme.fontSans
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: Config.customSubtitle
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            color: Theme.textMuted
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }

        // Magnetic Split-Notch Companion Satellite Capsule (borderless clean pill)
        Rectangle {
            id: satellite
            visible: win.showSatellite
            anchors {
                top: parent.top
                topMargin: 4
                left: notchFrame.right
                leftMargin: 6
            }
            height: 28
            width: win.showSatellite ? 86 : 0
            radius: 14
            color: Theme.notchBg
            clip: true

            Behavior on width { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutBack } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Text {
                    text: "󰎈"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: Theme.accent
                }
                Text {
                    Layout.fillWidth: true
                    text: MediaService.artist || MediaService.title || "Media"
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Config.openNotch("media", true)
            }
        }
    }
}
