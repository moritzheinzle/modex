import QtQuick
import Quickshell
import Quickshell.Wayland
import "core"
import "services"
import "components"
import "bar"
import "island"
import "panels"

ShellRoot {
    ModexIpc {}

    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: sc
            required property var modelData
            Wallpaper { scr: sc.modelData }
            BarWindow { scr: sc.modelData }
            FrameEdges { scr: sc.modelData }
            IslandWindow { scr: sc.modelData }
            PanelHost { scr: sc.modelData }

            // Click-catcher below the overlays: closes pinned panels and the user-opened island and
            // releases the keyboard. Its input region leaves the bar rows themselves alone.
            PanelWindow {
                id: catcher
                screen: sc.modelData
                visible: Ui.needsCatcher
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.namespace: "modex-catcher"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                readonly property int cut: (Settings.barStyle === "islands" ? Theme.islandTop + Theme.islandH : Theme.bar) + Theme.sp(2)
                mask: Region { x: 0; y: catcher.cut; width: sc.modelData.width; height: sc.modelData.height - catcher.cut }
                MouseArea { anchors.fill: parent; onPressed: Ui.dismiss() }
            }
        }
    }
}
