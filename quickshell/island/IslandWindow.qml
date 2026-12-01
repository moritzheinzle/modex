import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"
import "../bar"
import "../shared/ui"
import "views"

// All three islands of one output in one window (namespace modex-island): left (workspaces, title; opens the hub),
// centre (the dynamic island) and right (status; opens one focused view per icon). Each is a MorphIsland; one reactive
// layout function (Island.layoutFor) places them: the centre is ALWAYS centred, the sides adapt to their half and an
// expanded side overlays downwards without ever moving the centre. The window buffer is pre-sized before an island grows
// and shrinks only after the animation; it never resizes mid-morph.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string name: scr.name
    readonly property string st: Island.stateFor(name)
    readonly property real topY: Island.topY
    readonly property real rowH: Island.restH
    readonly property bool sidesOn: Island.sidesShown
    readonly property bool frame: Island.frame
    readonly property bool conn: Settings.layout === "connected"
    readonly property bool hair: Settings.layout === "hairline"
    readonly property bool plateSides: !frame && Settings.layout !== "strip"
    readonly property bool cRest: st === "idle" || st === "activity" || st === "split"
    readonly property real padS: Theme.sp(10)
    readonly property real maxIslandH: scr.height - (frame ? Theme.bar + Island.frameW : topY) - Theme.glassMargin - Theme.sp(8)
    property bool dock: false

    anchors { top: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-island"
    WlrLayershell.layer: WlrLayer.Overlay
    // exclusive only as assistant or launcher (or a clicked field); on-demand for pinned panels so Esc reaches them
    WlrLayershell.keyboardFocus: Island.exclusive(name) ? WlrKeyboardFocus.Exclusive : ((Ui.pinned || st === "settings") ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)

    // ---- buffer: small while all islands are small, big while one is large; never resized mid-morph
    readonly property real glowM: Theme.sp(60)
    readonly property real compactLimit: Theme.sp(112)      // holds the one-row split and the notice drop: no resize for them
    readonly property real compactH: topY + compactLimit + Theme.glassMargin
    readonly property real splitBottom: st === "split" || splitShown ? topY + splitLay.ch : 0
    readonly property real lowest: Math.max(isL.ty + isL.th, isC.ty + isC.th, isR.ty + isR.th, splitBottom, notice.lowY, aiOn ? isC.ty + isC.th + glowM - Theme.glassMargin : 0)
    readonly property real tallNeed: Math.min(scr.height, lowest + Theme.glassMargin * 2)
    readonly property bool needTall: lowest > topY + compactLimit
    readonly property bool settledSmall: Math.max(isL.surf.y + isL.surf.height, isC.surf.y + isC.surf.height, isR.surf.y + isR.surf.height) <= topY + compactLimit + 1 && !splitShown && !notice.shown && !glow.visible
    property real bufH: compactH
    onTallNeedChanged: if (needTall) bufH = Math.max(bufH, Math.min(scr.height, Math.ceil(tallNeed / 80) * 80))
    onNeedTallChanged: { if (needTall) bufH = Math.max(bufH, Math.min(scr.height, Math.ceil(tallNeed / 80) * 80)); else if (settledSmall) bufH = compactH; }
    onSettledSmallChanged: if (settledSmall && !needTall) bufH = compactH
    implicitHeight: bufH
    readonly property bool gate: !needTall || height >= tallNeed - 0.5

    Backdrop { id: bd; scr: win.scr; originY: 0
        wantCapture: win.needTall || win.openSide !== "" || win.st === "media" || win.st === "drop" || win.st === "confirm" }
    mask: Region {
        Region { item: isL.maskItem }
        Region { item: win.splitShown ? null : isC.maskItem }
        Region { item: isR.maskItem }
        // split: the drops only, plus the resting pill's place so the pointer never falls into a gap as they part
        Region { item: win.st === "split" ? pillMask : null }
        Region { item: notice.box }
        Region { item: m0 } Region { item: m1 } Region { item: m2 } Region { item: m3 } Region { item: m4 }
    }
    BackgroundEffect.blurRegion: Theme.blur ? blurReg : null
    Region { id: blurReg
        Region { item: isL.plate && isL.tw > 1 ? isL.surf : null; radius: isL.surf.blurRadius }
        Region { item: isC.plate && isC.tw > 1 && !win.splitShown ? isC.surf : null; radius: isC.surf.blurRadius }
        Region { item: notice.shown ? notice.box : null; radius: notice.boxRadius }
        // the drops' own rounded shapes (never a bounding box): same corner radius as the shader
        Region { item: win.splitShown ? m0 : null; radius: m0.r } Region { item: win.splitShown ? m1 : null; radius: m1.r }
        Region { item: win.splitShown ? m2 : null; radius: m2.r } Region { item: win.splitShown ? m3 : null; radius: m3.r }
        Region { item: win.splitShown ? m4 : null; radius: m4.r }
        Region { item: isR.plate && isR.tw > 1 ? isR.surf : null; radius: isR.surf.blurRadius } }

    // ---- hover split: one shared spring `sep` moves every drop from the resting pill to its slot
    readonly property real splitK: Theme.sp(100) / 100
    readonly property var splitLay: Island.splitLayout(Island.splitOrder(Island.activities),
        cMax, Theme.sp(8), Theme.sp(96), splitK)
    property real sepWant: st === "split" && gate ? 1 : 0
    property real testSep: Island.testSep           // test only: freeze the morph at one point
    property real sep: testSep >= 0 && st === "split" ? testSep : sepWant
    Behavior on sep { enabled: Theme.motion && win.cRest && win.testSep < 0; SpringAnimation { spring: 3.2; damping: 0.36; epsilon: 0.001 } }
    readonly property bool splitShown: cRest && sep > 0.004 && splitLay.items.length > 0
    readonly property real restW: sIdle.item ? sIdle.item.implicitWidth : Theme.sp(Settings.islandWidth)
    readonly property rect pill: Qt.rect((width - restW) / 2, topY, restW, rowH)
    readonly property bool splitHov: st === "split" ? (splitArea.hovered || split.anyHovered || isC.hovered) : (cRest && isC.hovered)
    onSplitHovChanged: if (Settings.splitOn) Island.splitHover(name, splitHov)
    component DropBox: Item { property int i: 0
        readonly property var b: win.splitShown && i < split.boxes.length ? split.boxes[i] : Qt.vector4d(0, 0, 0, 0)
        x: b.x; y: b.y; width: b.z; height: b.w
        readonly property int r: Math.floor(Math.max(0, Math.min(split_.radius, width / 2, height / 2))) }
    DropBox { id: m0; i: 0 } DropBox { id: m1; i: 1 } DropBox { id: m2; i: 2 } DropBox { id: m3; i: 3 } DropBox { id: m4; i: 4 }
    Item { id: pillMask; x: win.pill.x; y: win.pill.y; width: win.pill.width; height: win.pill.height }

    // ---- centre content size
    readonly property var slotFor: ({ idle: sIdle, activity: sIdle, osd: sOsd, notification: sNotif, media: sMedia, ai: sAi, answer: sAnswer,
                                      launcher: sLauncher, drop: sDrop, confirm: sConfirm, timer: sTimer, settings: sSettings, suggest: sSuggest, calendar: sCalendar })
    readonly property var curItem: { const s = slotFor[st]; return s && s.item ? s.item : null; }
    readonly property real cWant: st === "split" ? splitLay.cw : curItem ? curItem.implicitWidth : Theme.sp(Settings.islandWidth)
    readonly property real cHWant: Math.min(maxIslandH, curItem ? curItem.implicitHeight : rowH) + (conn && (st === "idle" || st === "activity") ? Theme.sp(8) : 0)

    // widest the centre may become without covering the sides' smallest form
    readonly property real cMax: width - 2 * (marginX + gapX + Math.max(wL[wL.length - 1] || 0, wR[wR.length - 1] || 0))

    // ---- calendar: resting on the clock opens it. Without a split that is the resting island (only its clock while there
    // are activities), in the split it is the clock drop (SplitContent). After Esc it stays shut until the pointer has left.
    readonly property bool calOpen: st === "calendar"
    readonly property bool centreHov: isC.hovered || splitHh.hovered || split.anyHovered
    property bool calBlock: false
    readonly property bool calWanted: Ui.openId === "calendar" && Ui.openSide === "centre" && Ui.openScreen === name
    onCalWantedChanged: if (!calWanted && centreHov) calBlock = true
    Timer { interval: 200; running: win.calBlock && !win.centreHov; onTriggered: win.calBlock = false }
    readonly property bool clockHot: !calBlock && isC.hovered && !(Settings.splitOn && Island.activities.length > 0)
        && (st === "idle" || (st === "activity" && sIdle.item !== null && sIdle.item.clockHovered))
    onClockHotChanged: if (clockHot) Ui.hoverIntent("calendar", name, 0, "centre"); else Ui.cancelIntent("calendar")
    // opened from a drop: the pointer may have left while the island was still growing under it
    Timer { id: calGuard; interval: 600; onTriggered: if (win.calOpen && !isC.hovered) Ui.leave() }

    // ---- sides
    readonly property bool userOpen: Island.userState !== "" || st === "settings"
    readonly property string openSide: (!userOpen && Ui.openScreen === name && detail.valid(Ui.openId, Ui.openSide) && sidesOn) ? Ui.openSide : ""
    readonly property real padR: Theme.sp(8)                 // the right island hugs its tight icon row
    readonly property real detW: detail.wantW + 2 * (openSide === "right" ? padR : padS)
    readonly property real detH: detail.wantH
    function padded(a, pad) { return a.map(w => w > 0 ? w + 2 * pad : 0); }
    readonly property var wL: sidesOn ? padded(rowL.widths, padS) : [0, 0, 0, 0, 0]
    readonly property var wR: sidesOn ? padded(rowR.widths, padR) : [0, 0, 0, 0, 0]
    readonly property real gapX: conn ? 0 : Theme.sp(8)
    readonly property real marginX: Island.islandLike ? Theme.islandSide : (frame ? Island.frameW : 0)
    readonly property var base: ({ W: width, m: marginX, gap: gapX, connected: conn, L: wL, R: wR, C: cWant, cmin: Theme.sp(112), expand: "", ew: 0, lockL: -1, lockR: -1 })
    readonly property var restLay: Island.layoutFor(base)
    readonly property var lay: Island.layoutFor(Object.assign({}, base, { expand: openSide, ew: detW,
        lockL: openSide === "left" ? restLay.ll : -1, lockR: openSide === "right" ? restLay.rl : -1 }))
    readonly property bool dimSides: st === "ai" || st === "launcher" || st === "settings" || st === "drop" || st === "confirm" || st === "media"

    readonly property string layText: "l:" + Math.round(lay.lx) + "," + Math.round(lay.lw) + "," + lay.ll + "|c:" + Math.round(lay.cx) + "," + Math.round(lay.cw)
        + "|r:" + Math.round(lay.rx) + "," + Math.round(lay.rw) + "," + lay.rl + "|" + Math.round(width) + "|" + st
    onLayTextChanged: Island.setLayoutText(name, layText)
    // panel body limits: the hub may use 70 % of the output (it scrolls inside), status views the whole free height
    readonly property real bodyCap: maxIslandH - rowH - 2 * padS
    MorphIsland {
        id: isL
        edge: "left"; backdrop: bd; ty: win.topY; gate: win.gate
        tx: win.lay.lx; tw: win.sidesOn ? win.lay.lw : 0
        th: Math.min(win.maxIslandH, win.openSide === "left" ? win.rowH + win.padS + win.detH + win.padS : (win.hair && !revealL ? Theme.sp(5) : win.rowH))
        readonly property bool emerged: win.frame && surf.height > Theme.bar + 1
        plate: win.plateSides || win.openSide === "left" || emerged
        cutTop: win.frame ? Theme.bar : 0
        flatTL: Island.attached; flatTR: Island.attached && (win.conn || win.hair || Settings.layout === "notch" || win.frame); flatBL: Island.attached; flatBR: win.conn
        attachTL: win.frame ? false : flatTL
        attachTR: win.frame ? emerged : flatTR
        tint: Theme.surface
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
        readonly property bool emerged: win.frame && surf.height > Theme.bar + 1
        plate: win.plateSides || win.openSide === "right" || emerged
        cutTop: win.frame ? Theme.bar : 0
        flatTL: Island.attached && (win.conn || win.hair || Settings.layout === "notch" || win.frame); flatTR: Island.attached; flatBR: Island.attached; flatBL: win.conn
        attachTL: win.frame ? emerged : flatTL
        attachTR: win.frame ? false : flatTR
        tint: Theme.surface
        dim: win.dimSides && win.openSide !== "right" ? 0.97 : 1
        visible: win.sidesOn
        readonly property bool revealR: hovered || win.openSide === "right"
        // the icon row and the one soft pill that slides (spring) under it to the hovered icon; both live in a holder that
        // is pinned to the right edge, so the pill never lags behind the row while the island widens
        Item { id: rowHolderR; x: isR.surf.width - width - win.padR; y: (win.rowH - Theme.bar) / 2; width: rowR.width; height: Theme.bar
            opacity: win.hair && !isR.revealR ? 0 : 1; Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: Theme.dur } }
            Rectangle { id: hl
                readonly property Item hot: rowR.hotItem
                readonly property bool lit: hot !== null && win.openSide === "right"
                readonly property bool warm: opacity > 0.05
                y: Theme.sp(3); height: parent.height - Theme.sp(6); radius: height / 2
                color: Theme.chipHover; opacity: lit ? 1 : 0; border.width: 1; border.color: Theme.alpha(Theme.text, 0.09)
                Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
                Behavior on x { enabled: Theme.motion && hl.warm; SpringAnimation { spring: 4.2; damping: 0.32; epsilon: 0.4 } }
                Behavior on width { enabled: Theme.motion && hl.warm; SpringAnimation { spring: 4.2; damping: 0.32; epsilon: 0.4 } }
                // follows the hovered icon while there is one; when none is hovered it stays where it was and fades out
                Binding { target: hl; property: "x"; value: hl.hot ? hl.hot.x + Theme.sp(1) : 0; when: hl.hot !== null; restoreMode: Binding.RestoreNone }
                Binding { target: hl; property: "width"; value: hl.hot ? hl.hot.width - Theme.sp(2) : 0; when: hl.hot !== null; restoreMode: Binding.RestoreNone } }
            ModuleRow { id: rowR; ids: Settings.right.concat(["__gear"]); screenObj: win.scr; side: "right"; level: win.lay.rl
                hotId: win.openSide === "right" ? Ui.openId : "" } }
    }
    // the one detail view, shown in whichever side island is open
    SideDetail {
        id: detail
        side: win.openSide === "right" ? "right" : "left"
        pid: win.openSide !== "" ? Ui.openId : ""
        screenObj: win.scr
        maxW: Math.max(0, win.restLay.avail - 2 * (win.openSide === "right" ? win.padR : win.padS))
        capH: win.openSide === "left" ? Math.min(win.bodyCap, win.scr.height * (Ui.openId === "hub" ? 0.7 : 0.85) - win.rowH - 2 * win.padS) : win.bodyCap
        parent: win.openSide === "right" ? isR.inner : isL.inner
        x: win.openSide === "right" ? parent.width - width - win.padR : win.padS
        y: win.rowH + win.padS
        opacity: win.openSide !== "" ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: Theme.dur } }
    }

    Item { id: splitArea
        readonly property alias hovered: splitHh.hovered
        visible: win.st === "split" || win.splitShown
        x: Math.min((win.width - win.splitLay.cw) / 2, win.pill.x); y: win.topY
        width: Math.max(win.splitLay.cw, win.pill.width); height: win.splitLay.ch
        HoverHandler { id: splitHh }
        MouseArea { anchors.fill: parent; onClicked: Island.splitPinned = true } }
    SplitShape { id: split_; anchors.fill: parent; shown: win.splitShown; boxes: split.boxes; attach: Island.attached
        // leaves with the resting pill's own tint and arrives at the panel tint, so nothing jumps
        readonly property real mix: Math.max(0, Math.min(1, win.sep))
        tint: Qt.rgba(Theme.surface.r + (Theme.panel.r - Theme.surface.r) * mix, Theme.surface.g + (Theme.panel.g - Theme.surface.g) * mix,
                      Theme.surface.b + (Theme.panel.b - Theme.surface.b) * mix, Theme.surface.a + (Theme.panel.a - Theme.surface.a) * mix)
        // almost no blend while the drops overlap (a wide one swells the outline past its blur region, which shows as a
        // plate behind it); necks only in the short stretch where the drops pinch off (they part at about 0.93)
        blend: Theme.sp(3) + Theme.sp(26) * Math.max(0, Math.min(1, (win.sep - 0.8) / 0.12, (1.04 - win.sep) / 0.08)) }
    SplitContent { id: split; anchors.fill: parent; scrName: win.name; items: win.splitLay.items; sep: win.splitShown ? win.sep : 0
        pill: win.pill; originX: (win.width - win.splitLay.cw) / 2; originY: win.topY; enabled: win.st === "split"
        onClockRested: if (!win.calBlock) { Island.openCalendar(win.name, false); calGuard.restart(); }
        onClockTapped: Island.openCalendar(win.name, true) }

    MorphIsland {
        id: isC
        contentOpacity: win.splitShown ? Math.max(0, 1 - win.sep * 3.2) : 1
        edge: "centre"; backdrop: bd; ty: win.frame && !win.cRest ? Theme.bar : win.topY; gate: win.gate
        tx: win.st === "split" ? win.pill.x : win.lay.cx; tw: win.st === "split" ? win.pill.width : win.lay.cw; th: win.cHWant
        plate: (!win.frame || !win.cRest) && !win.splitShown
        flatTL: Island.attached; flatTR: Island.attached
        attachTL: win.frame ? !win.cRest : flatTL
        attachTR: win.frame ? !win.cRest : flatTR
        // at rest the only hover feedback is a faint brightening (and the glass glow that follows the pointer)
        tint: win.frame ? Theme.surface : (win.restHover ? Qt.tint(Theme.surface, "#1CFFFFFF") : (win.cRest || win.st === "osd" ? Theme.surface : Theme.panel))
        // the coloured rim belongs to the assistant states; each content says how bright and how fast (see Light.qml)
        rimAmt: !win.aiOn && win.curItem && win.curItem.rimAmtWant !== undefined ? win.curItem.rimAmtWant : 0
        Behavior on rimAmt { enabled: Theme.motion; NumberAnimation { duration: 500; easing.type: Easing.InOutSine } }
        Binding { target: isC.surf; property: "rimSpeed"; value: win.curItem && win.curItem.rimSpeedWant !== undefined ? win.curItem.rimSpeedWant : 0 }

        Slot { id: sIdle; st: win.st; sw: isC.surf.width; names: ["idle", "activity", "split"]; sourceComponent: Component { IdleContent { scrName: win.name; screenObj: win.scr; maxW: win.cMax; surfW: isC.surf.width } } }
        Slot { id: sOsd; st: win.st; sw: isC.surf.width; names: ["osd"]; sourceComponent: Component { OsdContent {} } }
        Slot { id: sNotif; preload: true; st: win.st; sw: isC.surf.width; names: ["notification"]; sourceComponent: Component { NotifContent {} } }
        Slot { id: sMedia; st: win.st; sw: isC.surf.width; names: ["media"]; sourceComponent: Component { MediaContent {} } }
        Slot { id: sAi; st: win.st; sw: isC.surf.width; names: ["ai"]; sourceComponent: Component { AiContent { scrName: win.name } } }
        Slot { id: sAnswer; st: win.st; sw: isC.surf.width; names: ["answer"]; sourceComponent: Component { AiContent { scrName: win.name; answerOnly: true } } }
        Slot { id: sLauncher; st: win.st; sw: isC.surf.width; names: ["launcher"]; sourceComponent: Component { SpotlightContent { scrName: win.name; maxH: win.maxIslandH } } }
        Slot { id: sDrop; st: win.st; sw: isC.surf.width; names: ["drop"]; sourceComponent: Component { DropContent { scrName: win.name } } }
        Slot { id: sConfirm; st: win.st; sw: isC.surf.width; names: ["confirm"]; sourceComponent: Component { ConfirmContent {} } }
        Slot { id: sSuggest; st: win.st; sw: isC.surf.width; names: ["suggest"]; sourceComponent: Component { SuggestContent {} } }
        Slot { id: sTimer; st: win.st; sw: isC.surf.width; names: ["timer"]; sourceComponent: Component { TimerContent {} } }
        Slot { id: sCalendar; st: win.st; sw: isC.surf.width; names: ["calendar"]; sourceComponent: Component { ClockView { screenObj: win.scr; capH: win.maxIslandH; maxW: win.cMax } } }
        Slot { id: sSettings; st: win.st; sw: isC.surf.width; names: ["settings"]; sourceComponent: Component { SettingsContent { maxH: win.maxIslandH } } }


        TapHandler { enabled: win.st === "osd"; onTapped: Island.osdItem = null }
        // a click on the resting island (or on the hover-opened calendar) keeps the calendar open
        TapHandler { enabled: win.st === "idle" || win.st === "activity" || win.calOpen; onTapped: Island.openCalendar(win.name, true) }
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

    // the assistant's glow, around whichever shape the centre has while it is the assistant
    readonly property bool aiOn: st === "ai" || st === "answer" || (st === "launcher" && (Island.spotView === "answer" || Island.spotAssistant))
    AiGlow { id: glow; x: isC.surf.x; y: isC.surf.y; width: isC.surf.width; height: isC.surf.height; radius: isC.surf.radius
        on: win.aiOn; margin: win.glowM; motion: Theme.motion; light: Theme.light; level: AiInput.level
        mood: AiInput.recording ? "listening" : AiService.busy ? "thinking" : AiService.response !== "" ? "answer" : "idle" }

    NoticeDrop { id: notice; anchors.fill: parent; scrName: win.name; allowed: win.sidesOn && win.openSide !== "right"
        source: Qt.rect(isR.surf.x, isR.surf.y, isR.surf.width, isR.surf.height) }

    Item { id: keys; focus: true; Keys.onEscapePressed: Ui.dismiss() }

    // ---- pointer: the centre opens the calendar from its clock (above; media from its art, see IdleContent); the left island opens the hub
    // and each right icon its view, via Ui.hoverIntent (60 ms from rest, instant between icons); all close 250 ms after leaving
    readonly property bool hov: isC.hovered
    readonly property bool restHover: hov && (st === "idle" || st === "activity")
    onHovChanged: {
        if (hov) Island.hoverScreen = name; else if (Island.hoverScreen === name) Island.hoverScreen = "";
        if (st === "media") { if (hov) Island.mediaIn(name); else Island.mediaOut(); }
    }
    readonly property bool leftWanted: isL.hovered && sidesOn && Island.userState === "" && st !== "settings"
    // which left panel the pointer asks for: the clock opens the calendar, the performance module its panel, anything else
    // the hub. Over the open panel's body, or an empty stretch of the row beside it, the answer is "keep what is open".
    readonly property string leftHot: {
        if (!leftWanted) return "";
        const p = isL.surf.ptr;
        if (p.y > rowH) return "";
        rowL.rev;
        const it = rowL.childAt(p.x - padS - rowL.x, rowL.height / 2);
        if (!it || !it.modId) return openSide === "left" ? "" : "hub";
        return it.modId === "clock" ? "calendar" : it.modId === "stats" ? "stats" : "hub";
    }
    property string leftPend: ""
    onLeftHotChanged: if (leftHot !== "") { leftPend = leftHot; Ui.hoverIntent(leftHot, name, isL.surf.x + isL.surf.ptr.x, "left"); }
    onLeftWantedChanged: if (!leftWanted) { Ui.cancelIntent(leftPend); if (Ui.openSide === "left" && Ui.openScreen === name && Ui.openId !== "") Ui.leave(); }
    Connections { target: isL.surf; function onPtrChanged() { if (win.leftWanted) Ui.notePtr(isL.surf.ptr.y + win.topY); } }
    readonly property bool sideHov: isL.hovered || isR.hovered
    onOpenSideChanged: if (openSide === "") { Island.setCcPage(""); Island.ccEditing = false; Island.hoverWs = -1; }
    readonly property bool overOpen: (openSide === "left" && isL.hovered) || (openSide === "right" && isR.hovered) || (calOpen && isC.hovered)
    // the pointer is over the island that hosts the open detail: keep it; leaving starts the 250 ms close timer.
    // (Hovering the OTHER side island does not keep a detail open, so it can never get stuck.)
    onOverOpenChanged: { if (overOpen) { Ui.overScreen = name; Ui.keep(); } else if (Ui.overScreen === name) { Ui.overScreen = ""; if (openSide !== "" || calWanted) Ui.leave(); } }

    // report live emerging spans to FrameEdges so the inner frame rim/shadow parts seamlessly
    readonly property string frameSpanKeyL: win.frame ? (Math.round(isL.surf.x) + "|" + Math.round(isL.surf.width) + "|" + Math.round(isL.surf.height)) : ""
    readonly property string frameSpanKeyC: win.frame ? (Math.round(isC.surf.x) + "|" + Math.round(isC.surf.width) + "|" + Math.round(isC.surf.height) + "|" + (win.cRest ? 0 : 1)) : ""
    readonly property string frameSpanKeyR: win.frame ? (Math.round(isR.surf.x) + "|" + Math.round(isR.surf.width) + "|" + Math.round(isR.surf.height)) : ""
    onFrameSpanKeyLChanged: {
        if (!win.frame) { Island.setFrameSpan(name, "l", 0, 0, 0, 0); return; }
        const amt = Math.max(0, Math.min(1, (isL.surf.height - Theme.bar) / 14));
        Island.setFrameSpan(name, "l", isL.surf.x, isL.surf.x + isL.surf.width, amt, isL.surf.y + isL.surf.height);
    }
    onFrameSpanKeyCChanged: {
        if (!win.frame || win.cRest) { Island.setFrameSpan(name, "c", 0, 0, 0, 0); return; }
        const amt = Math.max(0, Math.min(1, isC.surf.height / 14));
        Island.setFrameSpan(name, "c", isC.surf.x, isC.surf.x + isC.surf.width, amt, isC.surf.filletPx);
    }
    onFrameSpanKeyRChanged: {
        if (!win.frame) { Island.setFrameSpan(name, "r", 0, 0, 0, 0); return; }
        const amt = Math.max(0, Math.min(1, (isR.surf.height - Theme.bar) / 14));
        Island.setFrameSpan(name, "r", isR.surf.x, isR.surf.x + isR.surf.width, amt, isR.surf.y + isR.surf.height);
    }
}
