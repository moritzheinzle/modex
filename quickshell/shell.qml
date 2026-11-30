import QtQuick
import Quickshell
import Quickshell.Wayland
import "./config"
import "./services"
import "./components"
import "./notch"

ShellRoot {
    id: root

    // Auto-trigger Notch OSD on PipeWire volume changes
    Timer {
        id: osdHideTimer
        interval: 1600
        onTriggered: {
            if (Config.notchState === "osd" && !Config.notchPinned) {
                Config.notchState = "idle";
            }
        }
    }

    Connections {
        target: SystemStats
        function onOsdTriggered() {
            if (!Config.notchPinned || Config.notchState === "osd") {
                Config.notchState = "osd";
                osdHideTimer.restart();
            }
        }
    }

    ModexIpc {}

    // Floating Spotlight Launcher + Spatial Workspace Switcher HUD (shown on focused monitor)
    SpotlightWindow {}
    SpatialHudWindow {}

    // Per-monitor Top Strip + Unified Control Center + Bezel-Attached Notch
    Variants {
        model: Quickshell.screens

        delegate: Scope {
            required property var modelData

            // Click anywhere outside a keyboard-grabbing overlay to close it
            PanelWindow {
                screen: modelData
                visible: Config.notchState === "gemini" || Config.spotlightOpen
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.namespace: "modex-click-catcher"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                MouseArea {
                    anchors.fill: parent
                    onPressed: {
                        if (Config.notchState === "gemini") Config.dismissNotch();
                        Config.spotlightOpen = false;
                    }
                }
            }

            TopStripWindow {
                screenObj: modelData
            }

            RightPanelWindow {
                screenObj: modelData
            }

            NotchWindow {
                screenObj: modelData
            }
        }
    }
}
