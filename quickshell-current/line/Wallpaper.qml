import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Bottom layer: the wallpaper file, or the palette gradient, so there is something behind the line.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Pal.line
    WlrLayershell.namespace: "modex-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    Image { anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop
        sourceSize.width: win.scr.width; sourceSize.height: win.scr.height
        source: Cfg.wallpaperFile !== "" ? "file://" + Cfg.wallpaperFile : "" }
}
