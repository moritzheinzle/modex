import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Bottom layer: the wallpaper file, or the theme gradient so glass has something behind it (as in the islands shell).
PanelWindow {
    id: win
    required property var scr
    screen: scr
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Pal.wallColors[0]
    WlrLayershell.namespace: "modex-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    Rectangle { anchors.fill: parent; visible: img.status !== Image.Ready
        gradient: Gradient { orientation: Gradient.Vertical
            GradientStop { position: 0; color: Pal.wallColors[0] }
            GradientStop { position: 0.5; color: Pal.wallColors[Math.min(1, Pal.wallColors.length - 1)] }
            GradientStop { position: 1; color: Pal.wallColors[Math.min(2, Pal.wallColors.length - 1)] } } }
    Image { id: img; anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop
        sourceSize.width: win.scr.width; sourceSize.height: win.scr.height
        source: Cfg.wallpaperFile !== "" ? "file://" + Cfg.wallpaperFile : "" }
}
