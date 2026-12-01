pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"

// Bottom layer: the wallpaper file everywhere, plus narrow frame dividers only down seams between touching tiled columns.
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
    readonly property real topBt: Cfg.topReserve
    readonly property var activeWs: {
        const wss = Niri.wsFor(win.scr ? win.scr.name : "");
        for (const ws of wss) if (ws && ws.is_active) return ws;
        return null;
    }
    readonly property var seamXs: {
        if (!Cfg.fillGaps || !activeWs) return [];
        const wins = Niri.winsFor(activeWs.id);
        const byCol = ({});
        for (const w of wins) {
            if (!w || w.is_floating || !w.layout) continue;
            const pos = w.layout.pos_in_scrolling_layout;
            const size = w.layout.tile_size;
            if (!Array.isArray(pos) || pos.length < 1 || !Array.isArray(size) || size.length < 1) continue;
            const col = Number(pos[0]);
            const tw = Number(size[0]);
            if (!isFinite(col) || !isFinite(tw) || tw <= 0) continue;
            if (byCol[col] === undefined) byCol[col] = tw;
        }
        const cols = Object.keys(byCol).map(Number).sort((a, b) => a - b);
        if (cols.length < 2) return [];
        const gap = Cfg.thickness;
        const outW = win.width > 0 ? win.width : (win.scr ? win.scr.width : 0);
        const seams = [];
        let x = gap;
        for (let i = 0; i < cols.length - 1; i++) {
            x += byCol[cols[i]];
            const seamX = x + gap * 0.5;
            if (cols[i + 1] === cols[i] + 1 && seamX > gap && seamX < outW - gap) {
                seams.push(seamX);
            }
            x += gap;
        }
        return seams;
    }
    Image { anchors.fill: parent; asynchronous: true; cache: false; fillMode: Image.PreserveAspectCrop
        sourceSize.width: win.scr.width; sourceSize.height: win.scr.height
        source: Cfg.wallpaperFile !== "" ? "file://" + Cfg.wallpaperFile : "" }
    Repeater {
        model: win.seamXs
        Rectangle {
            required property real modelData
            readonly property real divW: Cfg.thickness + 4
            x: modelData - divW * 0.5
            y: win.topBt
            width: divW
            height: Math.max(0, win.height - win.topBt - Cfg.thickness)
            color: Pal.line
        }
    }
}
