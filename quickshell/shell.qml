import QtQuick
import Quickshell
import Quickshell.Wayland
import "core"
import "services"
import "components"
import "bar"
import "island"
import "dock"

ShellRoot {
    ModexIpc { probe: probe }
    FrameProbe { id: probe }

    Variants {
        model: Settings.loaded ? Quickshell.screens : []   // never build with defaults first
        delegate: Scope {
            id: sc
            required property var modelData
            Wallpaper { scr: sc.modelData }
            BarWindow { scr: sc.modelData }
            FrameEdges { scr: sc.modelData }
            IslandWindow { scr: sc.modelData }
            EdgeGauges { scr: sc.modelData }
            EdgeGauges { scr: sc.modelData; right: true }
            DockWindow { scr: sc.modelData }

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
                readonly property int cut: Island.topReserve
                mask: Region { x: 0; y: catcher.cut; width: sc.modelData.width; height: sc.modelData.height - catcher.cut }
                MouseArea { anchors.fill: parent; onPressed: Ui.dismiss() }
            }
        }
    }
}
