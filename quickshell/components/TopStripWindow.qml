import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../config"
import "../services"

PanelWindow {
    id: win

    required property var screenObj
    screen: screenObj

    readonly property string outputName: screenObj ? screenObj.name : ""
    readonly property string barStyle: Config.barStyle
    readonly property bool isMenubar: barStyle === "menubar"
    readonly property bool isEdge: barStyle === "edge"
    readonly property bool isRings: barStyle === "rings"
    readonly property bool isCapsules: barStyle === "capsules"

    property string hoveredWindowLabel: ""

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Theme.stripHeight
    exclusiveZone: Theme.stripHeight
    color: "transparent"

    WlrLayershell.namespace: "modex-strip"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    property string dateStr: Qt.formatDate(new Date(), "ddd d")
    property string timeStr: Qt.formatTime(new Date(), "HH:mm")

    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const now = new Date();
            win.dateStr = Qt.formatDate(now, "ddd d");
            win.timeStr = Qt.formatTime(now, "HH:mm");
        }
    }

    // macOS Menu Bar full-width backdrop (only in 'menubar' style)
    LiquidGlassSurface {
        anchors.fill: parent
        radius: 0
        surfaceColor: Theme.barBg
        opacity: win.isMenubar ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.animMedium; easing.type: Easing.OutCubic } }
    }

    // ==================== LEFT STRIP: NIRI SPATIAL RIBBON ====================
    Item {
        id: leftCapsule
        anchors {
            left: parent.left
            leftMargin: win.isMenubar ? 14 : 12
            verticalCenter: parent.verticalCenter
        }
        height: 28
        width: leftRow.implicitWidth + (win.isCapsules || win.isRings ? 22 : 8)

        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        LiquidGlassSurface {
            anchors.fill: parent
            radius: 14
            visible: win.isCapsules || win.isRings
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: NiriService.toggleOverview()
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0) NiriService.focusColumnLeft();
                else NiriService.focusColumnRight();
            }
        }

        RowLayout {
            id: leftRow
            anchors.centerIn: parent
            spacing: 11

            // Minimal Apple-style Workspace Pips
            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 4
                Repeater {
                    model: {
                        const _r = NiriService.revision;
                        return NiriService.workspacesForOutput(win.outputName);
                    }
                    delegate: Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: modelData.is_active ? 16 : (wsArea.containsMouse ? 9 : 5)
                        height: 5
                        radius: 2.5
                        color: modelData.is_active ? Theme.textPrimary : Theme.textMuted
                        opacity: modelData.is_active ? 1.0 : (wsArea.containsMouse ? 0.78 : 0.34)
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        MouseArea {
                            id: wsArea
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NiriService.focusWorkspace(modelData.idx)
                        }
                    }
                }
            }

            // Pure GPU Geometric Niri Column-Strip Minimap (zero font-emoji clutter!)
            Row {
                Layout.alignment: Qt.AlignVCenter
                visible: !win.isRings
                spacing: 4
                Repeater {
                    model: {
                        const _r = NiriService.revision;
                        return NiriService.columnsForOutput(win.outputName);
                    }
                    delegate: Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: colArea.containsMouse ? 9 : 7
                        width: modelData.isFocused
                            ? Math.max(22, Math.min(44, Math.round(modelData.widthRatio * 38)))
                            : Math.max(12, Math.min(26, Math.round(modelData.widthRatio * 22)))
                        radius: height / 2
                        color: modelData.isFocused
                            ? Theme.textPrimary
                            : (modelData.isUrgent ? Theme.amber : Theme.textPrimary)
                        opacity: modelData.isFocused ? 0.96 : (colArea.containsMouse ? 0.62 : (modelData.isUrgent ? 0.9 : 0.22))

                        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: 130 } }
                        Behavior on opacity { NumberAnimation { duration: 130 } }

                        MouseArea {
                            id: colArea
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onEntered: win.hoveredWindowLabel = (modelData.appId || modelData.title || "")
                            onExited: win.hoveredWindowLabel = ""
                            onClicked: mouse => {
                                if (mouse.button === Qt.MiddleButton) NiriService.closeWindow(modelData.id);
                                else NiriService.focusWindow(modelData.id);
                            }
                        }
                    }
                }
            }

            // Focused App / Hovered Preview
            Text {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: 140
                text: {
                    if (win.hoveredWindowLabel.length > 0) return win.hoveredWindowLabel;
                    const _r = NiriService.revision;
                    const cols = NiriService.columnsForOutput(win.outputName);
                    for (let i = 0; i < cols.length; i++) {
                        if (cols[i].isFocused) return cols[i].appId || cols[i].title || "";
                    }
                    return "Desktop";
                }
                font.family: Theme.fontSans
                font.pixelSize: 12
                font.weight: Font.Medium
                color: Theme.textPrimary
                opacity: 0.9
                elide: Text.ElideRight

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NiriService.toggleOverview()
                }
            }
        }
    }

    // ==================== RIGHT STATUS CLUSTER: PURE SF-SYMBOL VECTORS + ZERO-LAG GPU TELEMETRY ====================
    Item {
        id: rightCapsule
        anchors {
            right: parent.right
            rightMargin: win.isMenubar ? 14 : 12
            verticalCenter: parent.verticalCenter
        }
        height: 28
        width: rightRow.implicitWidth + (win.isCapsules || win.isRings ? 22 : 8)

        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        LiquidGlassSurface {
            anchors.fill: parent
            radius: 14
            visible: win.isCapsules || win.isRings
        }

        // Whole right status bar toggles Unified Control Center (left click), cycles theme (right click), adjusts volume (wheel)
        MouseArea {
            id: wholeRightArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Config.cycleTheme();
                else Config.toggleControlCenter(win.outputName);
            }
            onWheel: wheel => SystemStats.adjustVolume(wheel.angleDelta.y > 0 ? 5 : -5)
        }

        RowLayout {
            id: rightRow
            anchors.centerIn: parent
            spacing: 12
            opacity: wholeRightArea.containsMouse ? 1.0 : 0.90
            Behavior on opacity { NumberAnimation { duration: 140 } }

            // 1. Spotlight Search SF Icon (click opens Floating Spotlight Launcher!)
            Item {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 15; implicitHeight: 15
                SfIcon {
                    anchors.centerIn: parent
                    name: "search"
                    size: 14
                    color: Config.spotlightOpen ? Theme.textPrimary : Theme.textMuted
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Config.toggleSpotlight()
                }
            }

            // 2. Zero-Lag GPU Stacked CPU + RAM Micro-Bars (no Canvas repaint overhead!)
            Column {
                Layout.alignment: Qt.AlignVCenter
                spacing: 3

                Rectangle {
                    width: 22; height: 3; radius: 1.5
                    color: Theme.chipBg
                    Rectangle {
                        height: parent.height
                        width: Math.max(3, parent.width * (SystemStats.cpuPercent / 100.0))
                        radius: 1.5
                        color: SystemStats.cpuPercent > 80 ? Theme.red : (SystemStats.cpuPercent > 55 ? Theme.amber : Theme.textPrimary)
                        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    }
                }

                Rectangle {
                    width: 22; height: 3; radius: 1.5
                    color: Theme.chipBg
                    Rectangle {
                        height: parent.height
                        width: Math.max(3, parent.width * (SystemStats.ramPercent / 100.0))
                        radius: 1.5
                        color: Theme.textMuted
                        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    }
                }
            }

            // 3. True SF-Symbol Volume Vector
            SfIcon {
                Layout.alignment: Qt.AlignVCenter
                name: SystemStats.volumeMuted ? "volume-mute" : (SystemStats.volumePercent < 35 ? "volume-low" : "volume")
                size: 15
                color: SystemStats.volumeMuted ? Theme.textMuted : Theme.textPrimary
            }

            // 4. True SF-Symbol Wi-Fi Vector
            SfIcon {
                Layout.alignment: Qt.AlignVCenter
                name: SystemStats.wifiConnected ? "wifi" : "wifi-off"
                size: 15
                color: SystemStats.wifiConnected ? Theme.textPrimary : Theme.textMuted
            }

            // 5. Apple-Exact Battery Capsule
            Row {
                Layout.alignment: Qt.AlignVCenter
                visible: SystemStats.hasBattery
                spacing: 5

                Item {
                    width: 23; height: 11
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        width: 20; height: 11; radius: 3.5
                        color: "transparent"; border.width: 1.2; border.color: Theme.textMuted
                        Rectangle {
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 2 }
                            width: Math.max(2, (parent.width - 4) * (Math.min(100, SystemStats.batteryPercent) / 100.0))
                            radius: 1.5
                            color: SystemStats.batteryCharging ? Theme.green : (SystemStats.batteryPercent <= 20 ? Theme.red : Theme.textPrimary)
                        }
                    }
                    Rectangle { x: 21; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 4; radius: 1; color: Theme.textMuted }
                }

                Text {
                    visible: !win.isRings
                    anchors.verticalCenter: parent.verticalCenter
                    text: SystemStats.batteryPercent + "%"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                }
            }

            // 6. True macOS Control Center Dual-Toggle SF Icon
            SfIcon {
                Layout.alignment: Qt.AlignVCenter
                name: "controls"
                size: 15
                color: Config.controlCenterOpen ? Theme.textPrimary : Theme.textMuted
            }

            // 7. Clean Date & Clock
            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 6
                Text {
                    visible: !win.isRings
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.dateStr
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Theme.textMuted
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.timeStr
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }
            }
        }
    }
}
