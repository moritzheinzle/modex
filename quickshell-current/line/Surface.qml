import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../shared/ui"

// The surface of one panel slot: pre-sized to the largest the panel will be, 1x1 while idle. It draws the same line field as
// the strips (they step aside in its area while it is live) and hosts the panel content, which appears only when the bump
// has formed. Input only on the panel face.
PanelWindow {
    id: w
    required property var scr
    required property var field
    required property var slot
    required property int idx
    screen: scr
    anchors { top: true; left: true }
    margins { left: slot.rect.x; top: slot.rect.y }
    implicitWidth: slot.mapped ? slot.rect.width : 1
    implicitHeight: slot.mapped ? slot.rect.height : 1
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: field.kbdSlot === idx ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    readonly property real bt: Math.max(0, field.base(slot.edge))
    readonly property bool horiz: slot.edge === 0 || slot.edge === 2
    // the panel face in screen coordinates (final size)
    readonly property real fl: slot.len
    readonly property real fd: slot.depthWant
    readonly property rect face: {
        const c = slot.centre, B0 = bt;
        switch (slot.edge) {
        case 0: return Qt.rect(c - fl / 2, B0, fl, fd);
        case 2: return Qt.rect(c - fl / 2, field.oh - B0 - fd, fl, fd);
        case 3: return Qt.rect(B0, c - fl / 2, fd, fl);
        default: return Qt.rect(field.ow - B0 - fd, c - fl / 2, fd, fl);
        }
    }
    property bool warming: true
    Timer { interval: 1000; running: true; onTriggered: w.warming = false }
    property bool revealed: false
    readonly property real o: Math.max(0, Math.min(1, slot.o))
    onOChanged: if (slot.want && o >= 0.95) revealed = true
    Connections {
        target: w.slot
        function onWantChanged() { if (!w.slot.want) w.revealed = false; }
    }
    readonly property real show: Cfg.motion
        ? (slot.want && revealed ? 1 : Math.max(0, Math.min(1, (o - 0.55) / 0.4)))
        : (slot.want ? 1 : 0)

    Connections { target: w.contentItem ? w.contentItem.Window.window : null; ignoreUnknownSignals: true; function onFrameSwapped() { Cur.tick('surf' + w.idx); } }
    mask: Region { item: inputArea }
    // glass: the compositor blurs behind the drop (reaching past the screen edge so only the free corners are rounded)
    BackgroundEffect.blurRegion: Pal.blur && w.slot.mapped && w.vis > 8 ? blurR : null
    Region { id: blurR; Region { item: blurBox; radius: Math.min(Cfg.corner, w.vis / 2) } }
    Item {
        id: blurBox
        visible: false
        // follows the drop as it grows (not its final size), a little inside so no blur shows past the contour
        readonly property bool free: w.slot.floating && w.slot.detach > 0.5
        readonly property real off: free ? -w.floatOff : Cfg.corner
        readonly property real d: Math.max(0, w.vis - 3 + (free ? 0 : off))
        readonly property real half: Math.max(0, Math.min(w.fl / 2, w.slot.hw) - 2)
        x: w.horiz ? hit.x + hit.width / 2 - half : slot.edge === 3 ? w.face.x - slot.rect.x - off : w.face.x - slot.rect.x + w.face.width + off - d
        y: !w.horiz ? hit.y + hit.height / 2 - half : slot.edge === 0 ? w.face.y - slot.rect.y - off : w.face.y - slot.rect.y + w.face.height + off - d
        width: w.horiz ? 2 * half : d
        height: w.horiz ? d : 2 * half
    }
    LineFx { anchors.fill: parent; visible: slot.mapped || w.warming; field: w.field; selfIdx: w.idx; origin: Qt.point(slot.rect.x, slot.rect.y) }   // always created: the shader compiles once at start, not at the first open
    // content: clipped to the bump as it grows, anchored to the screen edge, so it is revealed out of the line
    readonly property real vis: Math.max(0, Math.min(slot.dep, fd))
    // content follows the curved outline: inset from the rounded bottom corners, and carried inward while the body floats free
    // generous padding; the far end (the rounded lower end of the drop) gets a little more
    readonly property real pad: Math.round(Math.max(6, Math.min(18 * Cfg.densK, (fd - 66) / 2)))
    readonly property real farPad: Math.max(pad, Math.min(Cfg.corner * 0.35, pad + 8))
    readonly property real padL: slot.edge === 1 ? farPad : pad
    readonly property real padR: slot.edge === 3 ? farPad : pad
    readonly property real padT: slot.edge === 2 ? farPad : pad
    readonly property real padB: slot.edge === 0 ? farPad : pad
    readonly property real floatOff: Math.max(0, Math.min(1, slot.detach)) * 9
    // input only on the visible panel face while it is shown (a zero-size item is an empty region)
    Item {
        id: hit
        x: (w.face.x - slot.rect.x) + (slot.edge === 3 ? w.floatOff : slot.edge === 1 ? -w.floatOff : 0)
        y: (w.face.y - slot.rect.y) + (slot.edge === 0 ? w.floatOff : slot.edge === 2 ? -w.floatOff : 0)
        width: w.face.width
        height: w.face.height
        HoverHandler {
            id: hv
            enabled: slot.want
            onHoveredChanged: w.field.panelHover(hovered, w.idx)
            onEnabledChanged: if (!enabled) w.field.panelHover(false, w.idx)
        }
    }
    Item {
        id: inputArea
        visible: false
        x: w.horiz ? hit.x : (slot.edge === 3 ? hit.x : hit.x + hit.width - w.vis)
        y: !w.horiz ? hit.y : (slot.edge === 0 ? hit.y : hit.y + hit.height - w.vis)
        width: slot.want && w.show > 0.5 ? (w.horiz ? hit.width : w.vis) : 0
        height: slot.want && w.show > 0.5 ? (w.horiz ? w.vis : hit.height) : 0
    }

    // the assistant's glow follows the bump as it grows; the surface's own margins leave room for it
    AiGlow {
        x: holder.x; y: holder.y; width: holder.width; height: holder.height
        on: w.slot.kind === "ai" && w.slot.want; radius: Cfg.corner; margin: Math.round(52 * Cfg.scale)
        motion: Cfg.motion; light: Pal.light; level: AiInput.level
        mood: AiInput.recording ? "listening" : AiService.busy ? "thinking" : AiService.response !== "" ? "answer" : "idle"
    }

    // warm-up: compile the panels this surface can host while the shell is idle, so the first open does not hitch
    readonly property var kinds: idx === 0 ? ["workspaces", "sound", "time", "apps"] : idx === 1 ? ["ai", "settings"] : idx === 2 ? ["note"] : ["drop", "suggest"]
    property var warm: []
    Timer { interval: 1500 + 400 * w.idx; running: true
        onTriggered: { const l = []; for (const k of w.kinds) l.push(Qt.createComponent(Qt.resolvedUrl("../panels/" + Cfg.panelFile(k)), Component.Asynchronous)); w.warm = l; } }
    Item {
        id: holder
        x: w.horiz || slot.edge === 3 ? hit.x : hit.x + hit.width - w.vis
        y: !w.horiz || slot.edge === 0 ? hit.y : hit.y + hit.height - w.vis
        width: w.horiz ? hit.width : w.vis
        height: w.horiz ? w.vis : hit.height
        clip: true
        opacity: w.show
        visible: w.show > 0.01 && slot.kind !== ""
        Loader {
            id: ld
            // content is laid out at the shared scale
            readonly property real k: Cfg.scale
            width: Math.max(0, w.face.width - w.padL - w.padR) / k
            height: Math.max(0, w.face.height - w.padT - w.padB) / k
            scale: k
            transformOrigin: Item.TopLeft
            x: hit.x - holder.x + w.padL
            y: hit.y - holder.y + w.padT
            active: slot.mapped && slot.kind !== ""
            source: slot.kind === "" ? "" : Qt.resolvedUrl("../panels/" + Cfg.panelFile(slot.kind))
            onLoaded: { item.field = w.field; item.slot = w.slot; item.idx = w.idx; }
        }
    }
}
