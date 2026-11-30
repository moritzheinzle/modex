import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"

// The dynamic island of one output (namespace modex-island). One glass surface morphs between states
// with a spring; state content cross-fades. Overlays windows, never moves them. Input and blur follow
// the visible shape only.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string name: scr.name
    readonly property string st: Island.stateFor(name)
    readonly property real topY: Settings.barStyle === "islands" ? Theme.islandTop : 0

    // A small buffer while the island is small (cheap to repaint, e.g. animated media bars), the big one
    // while it is large. The switch back happens only once the surface has finished shrinking.
    readonly property bool smallState: st === "idle" || st === "activity" || st === "osd" || st === "settings"
    readonly property bool compactWin: smallState && surf.height <= Theme.sp(64) && surf.width <= Theme.sp(380)
    anchors { top: true; left: true }
    margins.left: Math.round((scr.width - implicitWidth) / 2)   // centred explicitly, whatever the width
    implicitWidth: Math.min(scr.width, compactWin ? Theme.sp(440) : Theme.sp(940))
    implicitHeight: Math.min(scr.height, compactWin ? topY + Theme.sp(64) + Theme.glassMargin : Theme.sp(860))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-island"
    WlrLayershell.layer: WlrLayer.Overlay
    // exclusive only while the island is the assistant, the launcher or a clicked text field in the hub
    WlrLayershell.keyboardFocus: Island.exclusive(name) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region { item: surf; radius: surf.blurRadius }
    BackgroundEffect.blurRegion: Theme.blur ? blurReg : null
    Region { id: blurReg; item: surf; radius: surf.blurRadius }

    // ---- state content
    readonly property var slotFor: ({ idle: sIdle, activity: sIdle, osd: sOsd, notification: sNotif, media: sMedia, ai: sAi, answer: sAnswer,
                                      launcher: sLauncher, drop: sDrop, confirm: sConfirm, hub: sHub, settings: sTag })
    readonly property var curItem: { const s = slotFor[st]; return s && s.item ? s.item : null; }
    readonly property real tw: curItem ? curItem.implicitWidth : Theme.sp(Settings.islandWidth)
    readonly property real th: curItem ? curItem.implicitHeight : Island.restH

    GlassSurface {
        id: surf
        x: Math.round((win.width - width) / 2)
        y: win.topY
        width: win.tw
        height: win.th
        radius: Math.min(height / 2, Theme.sp(26))
        tl: Island.attached ? 0 : radius
        tr: Island.attached ? 0 : radius
        tint: win.st === "idle" || win.st === "activity" || win.st === "osd" || win.st === "settings" ? Theme.surface : Theme.panel
        rimAmt: Island.rimActive && win.name === Island.evScreen ? (AiService.busy ? 1 : 0.6) : 0
        Behavior on rimAmt { enabled: Theme.motion; NumberAnimation { duration: 400 } }
        Behavior on width { enabled: Theme.motion; SpringAnimation { spring: Theme.springK * 1.3; damping: 0.3; epsilon: 0.3 } }
        Behavior on height { enabled: Theme.motion; SpringAnimation { spring: Theme.springK * 1.3; damping: 0.3; epsilon: 0.3 } }
        Behavior on tint { enabled: Theme.motion; ColorAnimation { duration: Theme.dur } }

        Slot { id: sIdle; st: win.st; sw: surf.width; names: ["idle", "activity"]; sourceComponent: Component { IdleContent { scrName: win.name; screenObj: win.scr } } }
        Slot { id: sOsd; st: win.st; sw: surf.width; names: ["osd"]; sourceComponent: Component { OsdContent {} } }
        Slot { id: sNotif; st: win.st; sw: surf.width; names: ["notification"]; sourceComponent: Component { NotifContent {} } }
        Slot { id: sMedia; st: win.st; sw: surf.width; names: ["media"]; sourceComponent: Component { MediaContent {} } }
        Slot { id: sAi; st: win.st; sw: surf.width; names: ["ai"]; sourceComponent: Component { AiContent { scrName: win.name } } }
        Slot { id: sAnswer; st: win.st; sw: surf.width; names: ["answer"]; sourceComponent: Component { AiContent { scrName: win.name; answerOnly: true } } }
        Slot { id: sLauncher; st: win.st; sw: surf.width; names: ["launcher"]; sourceComponent: Component { LauncherContent { scrName: win.name } } }
        Slot { id: sDrop; st: win.st; sw: surf.width; names: ["drop"]; sourceComponent: Component { DropContent { scrName: win.name } } }
        Slot { id: sConfirm; st: win.st; sw: surf.width; names: ["confirm"]; sourceComponent: Component { ConfirmContent {} } }
        Slot { id: sHub; st: win.st; sw: surf.width; names: ["hub"]; sourceComponent: Component { HubContent { scrName: win.name } } }
        Slot { id: sTag; st: win.st; sw: surf.width; names: ["settings"]; sourceComponent: Component { TagContent {} } }

        TapHandler {
            enabled: win.st === "idle" || win.st === "activity" || win.st === "osd" || win.st === "settings"
            onTapped: { if (win.st === "osd") Island.osdItem = null; else if (win.st === "settings") Ui.dismiss(); else Ui.toggle("hub", win.name, surf.x + surf.width / 2); }
        }
        DropArea {
            id: dropArea
            anchors.fill: parent
            keys: ["text/uri-list"]
            function zone(d) { const it = sDrop.item; if (!it) return -1; const p = dropArea.mapToItem(null, d.x, d.y); return it.zoneAt(p.x, p.y); }
            onEntered: d => Island.dragEnter(win.name)
            onExited: Island.dragLeave(win.name)
            onPositionChanged: d => { const it = sDrop.item; if (it) it.hot = dropArea.zone(d); }
            onDropped: d => {
                if (!d.hasUrls) { Island.dragLeave(win.name); return; }
                d.acceptProposedAction();
                const it = sDrop.item;
                if (it) it.act(dropArea.zone(d), d.urls); else { Shelf.add(d.urls); Island.dropped(win.name); }
            }
        }
    }

    // ---- pointer: hub opens instantly on hover over the resting island, closes 250 ms after leaving
    readonly property bool hov: surf.hovered
    onHovChanged: {
        if (hov) Island.hoverScreen = name; else if (Island.hoverScreen === name) Island.hoverScreen = "";
        if (st === "media") { if (hov) Island.mediaIn(name); else Island.mediaOut(); }
    }
    readonly property bool hubWanted: hov && (st === "idle" || st === "activity" || st === "hub")
    // deferred: opening the hub changes the very state this binding comes from
    onHubWantedChanged: Qt.callLater(() => {
        if (hubWanted) Ui.hover("hub", name, surf.x + surf.width / 2);
        else if (Ui.isOpen("hub", name)) Ui.leave();
    })
}
