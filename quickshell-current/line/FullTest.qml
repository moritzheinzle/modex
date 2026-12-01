import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Test only (MODEX_FULLSCREEN_TEST=1): the whole line in ONE full-screen transparent surface, to measure what the
// four strips plus on-demand panel surfaces save.
PanelWindow {
    id: w
    required property var scr
    required property var field
    screen: scr
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "modex-fulltest"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region {}
    Connections { target: w.contentItem.Window.window; ignoreUnknownSignals: true; function onFrameSwapped() { Cur.tick("full"); } }
    LineFx { anchors.fill: parent; field: w.field; cuts: false }
}
