import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../config"
import "../services"

PanelWindow {
    id: win

    anchors {
        bottom: true
        left: true
        right: true
    }

    margins.bottom: 24
    implicitHeight: 54
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "modex-spatial-hud"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    color: "transparent"
    mask: Region {}

    // Startup grace period flag (1.5s) to prevent flashing on boot
    property bool ready: false

    Timer {
        interval: 1500
        running: true
        repeat: false
        onTriggered: win.ready = true
    }

    // Auto-dismiss timer (1150ms after last change)
    Timer {
        id: dismissTimer
        interval: 1150
        running: false
        repeat: false
        onTriggered: hudContainer.visibleState = false
    }

    // Track Niri revision & active window changes
    readonly property var niriState: NiriService.revision
    readonly property string activeWs: NiriService.activeWorkspaceName
    readonly property string activeWinTitle: NiriService.activeWindowTitle

    onNiriStateChanged: {
        if (!win.ready) return;
        hudContainer.visibleState = true;
        dismissTimer.restart();
    }

    onActiveWinTitleChanged: {
        if (!win.ready) return;
        hudContainer.visibleState = true;
        dismissTimer.restart();
    }

    Item {
        id: hudContainer
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: contentLayout.implicitWidth + 32
        height: 40

        property bool visibleState: false

        opacity: visibleState ? 1.0 : 0.0
        transform: Translate {
            y: hudContainer.visibleState ? 0 : 8
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        visible: opacity > 0.01

        LiquidGlassSurface {
            anchors.fill: parent
            radius: 20
            surfaceColor: Theme.notchBg
        }

        RowLayout {
            id: contentLayout
            anchors.centerIn: parent
            spacing: 12

            // Workspace name pill / tag
            RowLayout {
                spacing: 6
                SfIcon {
                    name: "grid"
                    size: 14
                    color: Theme.textPrimary
                }
                Text {
                    text: NiriService.activeWorkspaceName || "Workspace"
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
            }

            // Separator dot
            Rectangle {
                width: 3
                height: 3
                radius: 1.5
                color: Theme.textMuted
                opacity: 0.5
            }

            // Clean proportional horizontal strip of GPU Rectangle column blocks
            Row {
                spacing: 4
                Repeater {
                    model: NiriService.columns || []
                    delegate: Rectangle {
                        required property var modelData
                        width: modelData.is_focused ? 20 : 10
                        height: 18
                        radius: 4
                        color: modelData.is_focused ? Theme.textPrimary : Theme.chipBg
                        opacity: modelData.is_focused ? 1.0 : 0.65

                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }
            }

            // Separator dot
            Rectangle {
                width: 3
                height: 3
                radius: 1.5
                color: Theme.textMuted
                opacity: 0.5
            }

            // Focused app title (elided max 160px)
            Text {
                id: titleText
                Layout.maximumWidth: 160
                elide: Text.ElideRight
                text: NiriService.activeWindowTitle || "Desktop"
                color: Theme.textMuted
                font.family: Theme.fontSans
                font.pixelSize: 12
                font.weight: Font.Normal
            }
        }
    }
}
