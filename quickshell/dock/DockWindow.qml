import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"
import "../bar"

// Floating bottom dock (namespace modex-dock): pinned and running apps of this output, running dots,
// hover label, gentle magnification, click focus or launch, middle click new window, drag to reorder,
// drop a file on an app to open it (argv only). In the dock layout the status modules are sections.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string name: scr.name
    visible: Settings.dock
    readonly property bool inDock: Settings.layout === "dock"
    readonly property bool frame: Island.frame
    readonly property real iconS: Theme.sp(Math.round(40 * Theme.densK))
    readonly property real dockH: iconS + Theme.sp(14)
    readonly property real headroom: Theme.sp(46)
    readonly property bool hide: Settings.dockAutohide
    property bool revealed: !hide
    readonly property bool shown: !hide || revealed || surf.hovered
    onShownChanged: if (!shown) hold.stop()
    Timer { id: hold; interval: 400; running: win.hide && !surf.hovered && win.revealed; onTriggered: win.revealed = false }

    // apps: pinned first, then running ones that are not pinned
    readonly property var wsIds: Niri.wsFor(name).map(w => w.id)
    readonly property var apps: {
        const out = [], seen = {};
        const wins = Niri.windows.filter(w => wsIds.indexOf(w.workspace_id) >= 0);
        const add = (id, pinned) => {
            if (!id || seen[id.toLowerCase()]) return;
            const e = DesktopEntries.heuristicLookup(id);
            if (pinned && !e) return;
            seen[id.toLowerCase()] = true;
            const mine = wins.filter(w => (w.app_id || "").toLowerCase() === id.toLowerCase() || (e && DesktopEntries.heuristicLookup(w.app_id) === e));
            out.push({ id: id, entry: e, wins: mine, pinned: pinned, name: e ? e.name : id });
        };
        for (const p of Settings.dockPinned) add(p, true);
        for (const w of wins) add(w.app_id, false);
        return out;
    }

    anchors { bottom: true; left: true }
    margins.left: Math.round((scr.width - width) / 2)
    margins.bottom: frame ? Island.frameW : 0
    implicitWidth: surf.width + surf.padM * 2
    implicitHeight: dockH + headroom + (frame ? 0 : Theme.glassMargin)
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: hide ? 0 : Math.round(dockH + (frame ? 0 : Theme.sp(8)))
    WlrLayershell.namespace: "modex-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: maskR }
    BackgroundEffect.blurRegion: Theme.blur ? blurR : null
    Region { id: blurR; item: surf; radius: surf.blurRadius }
    Item { id: maskR; x: surf.x; y: surf.y - (win.hide && !win.shown ? 0 : Theme.sp(24)); width: surf.width; height: win.hide && !win.shown ? Theme.sp(6) : surf.height + Theme.sp(24) }

    Backdrop { id: bd; scr: win.scr; originY: win.scr.height - win.height - margins.bottom }
    GlassSurface {
        id: surf
        backdrop: bd
        width: strip.implicitWidth + Theme.sp(24)
        height: win.dockH
        x: surf.padM
        y: win.implicitHeight - (win.frame ? 0 : Theme.glassMargin) - (win.shown ? height : Theme.sp(5))
        radius: Theme.corner(height)
        bl: win.frame ? 0 : radius
        br: win.frame ? 0 : radius
        attachBL: win.frame && win.shown
        attachBR: win.frame && win.shown
        tint: win.frame ? Theme.surface : Theme.panel
        Behavior on y { enabled: Theme.motion; SpringAnimation { spring: Theme.springK * 1.2; damping: Theme.springDamp; epsilon: 0.3 } }
        HoverHandler { id: hh; onHoveredChanged: if (hovered) win.revealed = true }
        readonly property real px: hh.point.position.x

        Row {
            id: strip
            anchors.centerIn: parent
            spacing: Theme.sp(6)
            ModuleRow { visible: win.inDock; ids: Settings.left; screenObj: win.scr; plain: true; side: "dock"; level: 3; anchors.verticalCenter: parent.verticalCenter }
            Rectangle { visible: win.inDock; width: 1; height: win.iconS * 0.6; color: Theme.rim; anchors.verticalCenter: parent.verticalCenter }
            Repeater {
                model: win.apps
                Item {
                    id: app
                    required property var modelData
                    required property int index
                    readonly property string cid: modelData.id
                    width: win.iconS; height: win.iconS
                    readonly property real cx: x + width / 2 + strip.x
                    readonly property real mag: hh.hovered ? 1 + 0.32 * Math.exp(-Math.pow((surf.px - cx) / (win.iconS * 1.1), 2)) : 1
                    Item { id: ico; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; width: win.iconS * 0.82; height: width
                        scale: app.mag; transformOrigin: Item.Bottom
                        Image { id: im; anchors.fill: parent; sourceSize.width: 64; sourceSize.height: 64; fillMode: Image.PreserveAspectFit; asynchronous: true
                            source: app.modelData.entry && app.modelData.entry.icon ? Quickshell.iconPath(app.modelData.entry.icon, true) : "" }
                        Icon { anchors.centerIn: parent; visible: im.status !== Image.Ready; name: "app"; size: Math.round(win.iconS * 0.5 / 2) * 2; color: Theme.muted; check: "box" } }
                    Rectangle { visible: app.modelData.wins.length > 0; width: Theme.sp(5); height: width; radius: width / 2; color: Theme.accent
                        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: -Theme.sp(5) }
                    HoverHandler { id: ah; cursorShape: Qt.PointingHandCursor }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: {
                        const w = app.modelData.wins;
                        if (w.length > 0) Niri.focusWindow(w[0].id); else if (app.modelData.entry) app.modelData.entry.execute(); } }
                    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: if (app.modelData.entry) app.modelData.entry.execute() }
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: { if (app.modelData.pinned) Settings.dockUnpin(app.cid); else Settings.dockPin(app.cid, ""); } }
                    DragHandler { id: dh; target: null
                        onActiveChanged: { if (active) { ghost.cid = app.cid; ghost.src = im.source; ghost.on = true; } else { ghost.Drag.drop(); ghost.on = false; } }
                        onCentroidChanged: if (active) { const p = surf.mapFromItem(null, centroid.scenePosition.x, centroid.scenePosition.y); ghost.x = p.x - ghost.width / 2; ghost.y = p.y - ghost.height / 2; } }
                    DropArea { anchors.fill: parent; keys: ["modex-dock"]; onDropped: d => { Settings.dockPin(d.source.cid, app.cid); d.acceptProposedAction(); } }
                    DropArea { anchors.fill: parent; keys: ["text/uri-list"]
                        onDropped: d => { if (d.hasUrls && app.modelData.entry) {
                            const files = d.urls.map(u => decodeURIComponent(u.toString().replace(/^file:\/\//, "")));
                            Quickshell.execDetached({ command: app.modelData.entry.command.concat(files) }); d.acceptProposedAction(); } } }
                    property bool tip: ah.hovered
                    Rectangle { visible: app.tip && !dh.active; z: 5; width: tl.implicitWidth + Theme.sp(14); height: tl.implicitHeight + Theme.sp(8)
                        anchors.horizontalCenter: parent.horizontalCenter; y: -Theme.sp(34) - (app.mag - 1) * win.iconS
                        radius: Theme.corner(height); color: Theme.panel; border.width: 1; border.color: Theme.rim
                        Label { id: tl; anchors.centerIn: parent; text: app.modelData.name } }
                }
            }
            Rectangle { visible: win.inDock; width: 1; height: win.iconS * 0.6; color: Theme.rim; anchors.verticalCenter: parent.verticalCenter }
            ModuleRow { visible: win.inDock; ids: Settings.right; screenObj: win.scr; plain: true; side: "dock"; level: 3; anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle { id: ghost; property string cid: ""; property string src: ""; property bool on: false
            visible: on; z: 20; width: win.iconS; height: width; radius: Theme.corner(height); color: "transparent"
            Drag.active: on; Drag.source: ghost; Drag.keys: ["modex-dock"]; Drag.hotSpot.x: width / 2; Drag.hotSpot.y: height / 2
            Image { anchors.fill: parent; source: ghost.src; sourceSize.width: 64; sourceSize.height: 64; opacity: 0.85 } }
    }
    readonly property string frameSpanKeyB: (win.frame && win.visible) ? (Math.round(win.margins.left + surf.x) + "|" + Math.round(surf.width) + "|" + Math.round(surf.y) + "|" + (win.shown ? 1 : 0)) : ""
    onFrameSpanKeyBChanged: {
        if (!win.frame || !win.visible) { Island.setFrameSpan(name, "b", 0, 0, 0, 0); return; }
        const amt = Math.max(0, Math.min(1, (win.implicitHeight - surf.y) / 14));
        Island.setFrameSpan(name, "b", win.margins.left + surf.x, win.margins.left + surf.x + surf.width, amt, surf.filletPx);
    }
}
