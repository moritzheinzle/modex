import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"
import "../bar"

// All three islands of one output in one window (namespace modex-island): left (workspaces, title),
// centre (the dynamic island) and right (status). Each is a MorphIsland; one reactive layout function
// (Island.layoutFor) places them so they never overlap and make room for each other. The window buffer is
// pre-sized before an island grows and shrinks only after the animation; it never resizes mid-morph.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string name: scr.name
    readonly property string st: Island.stateFor(name)
    readonly property real topY: Island.topY
    readonly property real rowH: Island.restH
    readonly property bool sidesOn: Island.sidesShown
    readonly property bool conn: Settings.layout === "connected"
    readonly property bool hair: Settings.layout === "hairline"
    readonly property bool plateSides: Settings.layout !== "frame" && Settings.layout !== "strip"
    readonly property real padS: Theme.sp(10)
    readonly property real maxIslandH: scr.height - topY - Theme.glassMargin - Theme.sp(8)
    property bool dock: false

    anchors { top: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-island"
    WlrLayershell.layer: WlrLayer.Overlay
    // exclusive only as assistant or launcher (or a clicked field); on-demand for pinned panels so Esc reaches them
    WlrLayershell.keyboardFocus: Island.exclusive(name) ? WlrKeyboardFocus.Exclusive : ((Ui.pinned || st === "settings") ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)

    // ---- buffer: small while all islands are small, big while one is large; never resized mid-morph
    readonly property real compactLimit: Theme.sp(84)
    readonly property real compactH: topY + compactLimit + Theme.glassMargin
    readonly property real tallNeed: Math.min(scr.height, Math.max(isL.th, isC.th, isR.th) + topY + Theme.glassMargin * 2)
    readonly property bool needTall: Math.max(isL.th, isC.th, isR.th) > compactLimit
    readonly property bool settledSmall: Math.max(isL.surf.height, isC.surf.height, isR.surf.height) <= compactLimit + 1
    property real bufH: compactH
    onTallNeedChanged: if (needTall) bufH = Math.max(bufH, Math.min(scr.height, Math.ceil(tallNeed / 80) * 80))
    onNeedTallChanged: { if (needTall) bufH = Math.max(bufH, Math.min(scr.height, Math.ceil(tallNeed / 80) * 80)); else if (settledSmall) bufH = compactH; }
    onSettledSmallChanged: if (settledSmall && !needTall) bufH = compactH
    implicitHeight: bufH
    readonly property bool gate: !needTall || height >= tallNeed - 0.5

    Backdrop { id: bd; scr: win.scr; originY: 0
        wantCapture: win.needTall || win.openSide !== "" || win.st === "hub" || win.st === "media" || win.st === "drop" || win.st === "confirm" }
    mask: Region {
        Region { item: isL.maskItem }
        Region { item: isC.maskItem }
        Region { item: isR.maskItem }
    }
    BackgroundEffect.blurRegion: Theme.blur ? blurReg : null
    Region { id: blurReg
        Region { item: isL.plate && isL.tw > 1 ? isL.surf : null; radius: isL.surf.blurRadius }
        Region { item: isC.surf; radius: isC.surf.blurRadius }
        Region { item: isR.plate && isR.tw > 1 ? isR.surf : null; radius: isR.surf.blurRadius } }

    // ---- centre content size
    readonly property var slotFor: ({ idle: sIdle, activity: sIdle, osd: sOsd, notification: sNotif, media: sMedia, ai: sAi, answer: sAnswer,
                                      launcher: sLauncher, drop: sDrop, confirm: sConfirm, hub: sHub, settings: sSettings })
    readonly property var curItem: { const s = slotFor[st]; return s && s.item ? s.item : null; }
    readonly property real cWant: curItem ? curItem.implicitWidth : Theme.sp(Settings.islandWidth)
    readonly property real cHWant: Math.min(maxIslandH, curItem ? curItem.implicitHeight : rowH) + (conn && (st === "idle" || st === "activity") ? Theme.sp(8) : 0)

    // ---- sides
    readonly property bool userOpen: Island.userState !== "" || st === "settings"
    readonly property string openSide: (!userOpen && Ui.openScreen === name && detail.valid(Ui.openId, Ui.openSide) && sidesOn) ? Ui.openSide : ""
    readonly property real detW: detail.wantW + 2 * padS
    readonly property real detH: detail.wantH
    function padded(a) { return a.map(w => w > 0 ? w + 2 * padS : 0); }
    readonly property var wL: sidesOn ? padded(rowL.widths) : [0, 0, 0, 0, 0]
    readonly property var wR: sidesOn ? padded(rowR.widths) : [0, 0, 0, 0, 0]
    readonly property real gapX: conn ? 0 : Theme.sp(8)
    readonly property real marginX: (Island.islandLike) ? Theme.islandSide : 0
    readonly property var base: ({ W: width, m: marginX, gap: gapX, connected: conn, L: wL, R: wR, C: cWant, cmin: Theme.sp(112), expand: "", ew: 0, lockL: -1, lockR: -1 })
    readonly property var restLay: Island.layoutFor(base)
    readonly property var lay: Island.layoutFor(Object.assign({}, base, { expand: openSide, ew: detW,
        lockL: openSide === "left" ? restLay.ll : -1, lockR: openSide === "right" ? restLay.rl : -1 }))
    readonly property bool dimSides: st === "ai" || st === "launcher" || st === "settings" || st === "hub" || st === "drop" || st === "confirm" || st === "media"

    readonly property string layText: "l:" + Math.round(lay.lx) + "," + Math.round(lay.lw) + "," + lay.ll + "|c:" + Math.round(lay.cx) + "," + Math.round(lay.cw)
        + "|r:" + Math.round(lay.rx) + "," + Math.round(lay.rw) + "," + lay.rl + "|" + Math.round(width) + "|" + st
    onLayTextChanged: Island.setLayoutText(name, layText)
    MorphIsland {
        id: isL
        edge: "left"; backdrop: bd; ty: win.topY; gate: win.gate
        tx: win.lay.lx; tw: win.sidesOn ? win.lay.lw : 0
        th: Math.min(win.maxIslandH, win.openSide === "left" ? win.rowH + win.padS + win.detH + win.padS : (win.hair && !revealL ? Theme.sp(5) : win.rowH))
        plate: win.plateSides || win.openSide === "left"
        flatTL: Island.attached; flatTR: Island.attached && (win.conn || win.hair || Settings.layout === "notch"); flatBL: Island.attached; flatBR: win.conn
        dim: win.dimSides && win.openSide !== "left" ? 0.97 : 1
        visible: win.sidesOn
        readonly property bool revealL: hovered || win.openSide === "left"
        ModuleRow { id: rowL; x: win.padS; y: (win.rowH - Theme.bar) / 2; ids: Settings.left; screenObj: win.scr; side: "left"; level: win.lay.ll
            opacity: win.hair && !isL.revealL ? 0 : 1; Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: Theme.dur } } }
    }
    MorphIsland {
        id: isR
        edge: "right"; backdrop: bd; ty: win.topY; gate: win.gate
        tx: win.lay.rx; tw: win.sidesOn ? win.lay.rw : 0
        th: Math.min(win.maxIslandH, win.openSide === "right" ? win.rowH + win.padS + win.detH + win.padS : (win.hair && !revealR ? Theme.sp(5) : win.rowH))
        plate: win.plateSides || win.openSide === "right"
        flatTL: Island.attached && (win.conn || win.hair || Settings.layout === "notch"); flatTR: Island.attached; flatBR: Island.attached; flatBL: win.conn
        dim: win.dimSides && win.openSide !== "right" ? 0.97 : 1
        visible: win.sidesOn
        readonly property bool revealR: hovered || win.openSide === "right"
        ModuleRow { id: rowR; x: isR.surf.width - width - win.padS; y: (win.rowH - Theme.bar) / 2; ids: Settings.right.concat(["__gear"]); screenObj: win.scr; side: "right"; level: win.lay.rl
            opacity: win.hair && !isR.revealR ? 0 : 1; Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: Theme.dur } } }
    }
    // the one detail view, shown in whichever side island is open
    SideDetail {
        id: detail
        side: win.openSide === "right" ? "right" : "left"
        pid: win.openSide !== "" ? Ui.openId : ""
        screenObj: win.scr
        order: Settings.left.concat(Settings.right)
        parent: win.openSide === "right" ? isR.surf : isL.surf
        x: win.openSide === "right" ? parent.width - width - win.padS : win.padS
        y: win.rowH + win.padS
        opacity: win.openSide !== "" ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: Theme.dur } }
    }

    MorphIsland {
        id: isC
        edge: "centre"; backdrop: bd; ty: win.topY; gate: win.gate
        tx: win.lay.cx; tw: win.lay.cw; th: win.cHWant
        flatTL: Island.attached; flatTR: Island.attached
        tint: win.st === "idle" || win.st === "activity" || win.st === "osd" ? Theme.surface : Theme.panel
        rimAmt: Island.rimActive && win.name === Island.evScreen ? (AiService.busy ? 1 : 0.6) : 0
        Behavior on rimAmt { enabled: Theme.motion; NumberAnimation { duration: 400 } }

        Slot { id: sIdle; st: win.st; sw: isC.surf.width; names: ["idle", "activity"]; sourceComponent: Component { IdleContent { scrName: win.name; screenObj: win.scr } } }
        Slot { id: sOsd; st: win.st; sw: isC.surf.width; names: ["osd"]; sourceComponent: Component { OsdContent {} } }
        Slot { id: sNotif; preload: true; st: win.st; sw: isC.surf.width; names: ["notification"]; sourceComponent: Component { NotifContent {} } }
        Slot { id: sMedia; st: win.st; sw: isC.surf.width; names: ["media"]; sourceComponent: Component { MediaContent {} } }
        Slot { id: sAi; st: win.st; sw: isC.surf.width; names: ["ai"]; sourceComponent: Component { AiContent { scrName: win.name } } }
        Slot { id: sAnswer; st: win.st; sw: isC.surf.width; names: ["answer"]; sourceComponent: Component { AiContent { scrName: win.name; answerOnly: true } } }
        Slot { id: sLauncher; st: win.st; sw: isC.surf.width; names: ["launcher"]; sourceComponent: Component { SpotlightContent { scrName: win.name; maxH: win.maxIslandH } } }
        Slot { id: sDrop; st: win.st; sw: isC.surf.width; names: ["drop"]; sourceComponent: Component { DropContent { scrName: win.name } } }
        Slot { id: sConfirm; st: win.st; sw: isC.surf.width; names: ["confirm"]; sourceComponent: Component { ConfirmContent {} } }
        Slot { id: sHub; st: win.st; sw: isC.surf.width; names: ["hub"]; sourceComponent: Component { HubContent { scrName: win.name } } }
        Slot { id: sSettings; st: win.st; sw: isC.surf.width; names: ["settings"]; sourceComponent: Component { SettingsContent { maxH: win.maxIslandH } } }


        TapHandler {
            enabled: win.st === "idle" || win.st === "activity" || win.st === "osd"
            onTapped: { if (win.st === "osd") Island.osdItem = null; else Ui.toggle("hub", win.name, isC.surf.x + isC.surf.width / 2, "centre"); }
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

    Item { id: keys; focus: true; Keys.onEscapePressed: Ui.dismiss() }

    // ---- pointer: hub opens instantly on hover over the resting centre, closes 250 ms after leaving
    readonly property bool hov: isC.hovered
    onHovChanged: {
        if (hov) Island.hoverScreen = name; else if (Island.hoverScreen === name) Island.hoverScreen = "";
        if (st === "media") { if (hov) Island.mediaIn(name); else Island.mediaOut(); }
    }
    readonly property bool sideHov: isL.hovered || isR.hovered
    onOpenSideChanged: if (openSide === "") { Island.ccPage = ""; Island.ccEditing = false; }
    readonly property bool overOpen: (openSide === "left" && isL.hovered) || (openSide === "right" && isR.hovered)
    // the pointer is over the island that hosts the open detail: keep it; leaving starts the 250 ms close timer.
    // (Hovering the OTHER side island does not keep a detail open, so it can never get stuck.)
    onOverOpenChanged: { if (overOpen) { Ui.overScreen = name; Ui.keep(); } else if (Ui.overScreen === name) { Ui.overScreen = ""; if (openSide !== "") Ui.leave(); } }
    readonly property bool hubWanted: hov && (st === "idle" || st === "activity" || st === "hub")
    onHubWantedChanged: Qt.callLater(() => {
        if (hubWanted) Ui.hover("hub", name, isC.surf.x + isC.surf.width / 2, "centre");
        else if (Ui.isOpen("hub", name)) Ui.leave();
    })
}
