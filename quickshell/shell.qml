import QtQuick
import Quickshell
import Quickshell.Wayland
import "core"
import "services"
import "components"
import "bar"
import "notch"
import "panels"
import "launcher"

ShellRoot {
    ModexIpc {}

    Connections {
        target: Niri
        function onWorkspaceChanged(ws) {
            if (ws.is_focused) Ui.flash("", "Workspace " + ws.idx, -1, ws.output);
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: sc
            required property var modelData
            Wallpaper { scr: sc.modelData }
            BarWindow { scr: sc.modelData }
            FrameEdges { scr: sc.modelData }
            NotchWindow { scr: sc.modelData }
            PanelHost { scr: sc.modelData }
            Launcher { scr: sc.modelData }

            // Click-catcher below the overlays: closes pinned panels and releases the keyboard.
            PanelWindow {
                screen: sc.modelData
                visible: Ui.needsCatcher
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.namespace: "modex-catcher"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                mask: Region { x: 0; y: Theme.bar + Theme.sp(8); width: sc.modelData.width; height: sc.modelData.height - Theme.bar - Theme.sp(8) }
                MouseArea { anchors.fill: parent; onPressed: Ui.dismiss() }
            }
        }
    }
}
