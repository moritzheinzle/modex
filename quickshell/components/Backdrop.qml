import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// What the glass refracts. One per output window. Never animates by itself.
//  wallpaper: a small texture of the shell's own wallpaper (or theme gradient), rendered once.
//  windows:   ONE ScreencopyView.captureFrame() when an expansion starts, kept in memory only while
//             expanded and dropped afterwards; falls back to the wallpaper if the capture is refused.
Item {
    id: bd
    required property var scr
    property real originY: 0             // screen y of this window's top edge
    property bool wantCapture: false      // an island is expanded
    readonly property string mode: Theme.lens3d ? Settings.refraction : "off"
    readonly property bool on: mode !== "off"
    readonly property bool wantWindows: mode === "windows" && wantCapture
    property bool capturing: false
    property real capMix: 0
    property string capState: "none"      // none | pending | ready | failed   (test visibility)
    onCapStateChanged: Island.setBackdropState(scr.name, mode + ":" + capState)
    readonly property Item wallTex: wallSrc
    readonly property Item capTex: capSrc
    readonly property real sw: scr ? scr.width : 1
    readonly property real sh: scr ? scr.height : 1
    visible: false
    width: 1; height: 1

    // ---- wallpaper source (rendered once at a quarter of the output size)
    Item {
        id: wallItem
        visible: false
        width: bd.sw; height: bd.sh
        Rectangle { anchors.fill: parent
            gradient: Gradient { orientation: Gradient.Vertical
                GradientStop { position: 0; color: Theme.wall[0] }
                GradientStop { position: 0.5; color: Theme.wall[Math.min(1, Theme.wall.length - 1)] }
                GradientStop { position: 1; color: Theme.wall[Math.min(2, Theme.wall.length - 1)] } } }
        Image { id: wimg; anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop
            sourceSize.width: Math.round(bd.sw / 4); sourceSize.height: Math.round(bd.sh / 4)
            source: bd.on && Settings.wallpaperFile !== "" ? "file://" + Settings.wallpaperFile : ""
            onStatusChanged: if (status === Image.Ready) bd.refreshWall() }
    }
    ShaderEffectSource {
        id: wallSrc
        sourceItem: bd.on ? wallItem : null
        live: false; hideSource: false
        textureSize: bd.on ? Qt.size(Math.max(2, Math.round(bd.sw / 4)), Math.max(2, Math.round(bd.sh / 4))) : Qt.size(1, 1)
        smooth: true
    }
    function refreshWall() { if (on) refreshTimer.restart(); }
    onOnChanged: refreshWall()
    Connections { target: Theme; function onWallChanged() { bd.refreshWall(); } }
    Timer { id: refreshTimer; interval: 120; onTriggered: wallSrc.scheduleUpdate() }

    // ---- windows capture
    onWantWindowsChanged: {
        if (wantWindows) { capState = "pending"; capturing = true; }
        else { capHold.restart(); fadeOut.restart(); }
    }
    Timer { id: capHold; interval: 420; onTriggered: { if (!bd.wantWindows) { bd.capturing = false; bd.capMix = 0; bd.capState = "none"; } } }
    NumberAnimation { id: fadeOut; target: bd; property: "capMix"; to: 0; duration: Theme.dur }
    NumberAnimation { id: fadeIn; target: bd; property: "capMix"; to: 1; duration: Theme.dur * 1.4 }
    Loader {
        id: capLoader
        active: bd.capturing
        sourceComponent: ScreencopyView {
            id: sv
            visible: false
            captureSource: bd.scr
            live: false
            paintCursor: false
            width: bd.sw; height: bd.sh
            onHasContentChanged: if (hasContent) { capSrc.scheduleUpdate(); readyTimer.restart(); }
            onStopped: bd.capState = "failed"
        }
    }
    Timer { id: readyTimer; interval: 140; onTriggered: if (bd.wantWindows && capLoader.item && capLoader.item.hasContent) { bd.capState = "ready"; fadeIn.restart(); } }
    ShaderEffectSource {
        id: capSrc
        sourceItem: capLoader.item
        live: false; hideSource: false
        textureSize: capLoader.item ? Qt.size(Math.max(2, Math.round(bd.sw / 3)), Math.max(2, Math.round(bd.sh / 3))) : Qt.size(1, 1)
        smooth: true
    }
}
