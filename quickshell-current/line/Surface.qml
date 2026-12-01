import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"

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
    readonly property real bt: field.bt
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
    readonly property real o: Math.max(0, Math.min(1, slot.o))
    readonly property real show: Cfg.motion ? Math.max(0, Math.min(1, (o - 0.55) / 0.4)) : (slot.want ? 1 : 0)

    Connections { target: w.contentItem.Window.window; ignoreUnknownSignals: true; function onFrameSwapped() { Cur.tick('surf' + w.idx); } }
    mask: Region { item: inputArea }
    LineFx { anchors.fill: parent; field: w.field; selfIdx: w.idx; origin: Qt.point(slot.rect.x, slot.rect.y) }   // always created: the shader compiles once at start, not at the first open
    // input only on the panel face while it is shown (a zero-size item is an empty region)
    Item { id: inputArea; visible: false; x: hit.x; y: hit.y; width: slot.want && w.show > 0.5 ? hit.width : 0; height: slot.want && w.show > 0.5 ? hit.height : 0 }
    Item { id: hit
        x: w.face.x - slot.rect.x; y: w.face.y - slot.rect.y; width: w.face.width; height: w.face.height }
    HoverHandler { id: hv; target: hit; enabled: slot.want; onHoveredChanged: w.field.panelHover(hovered, w.idx) }

    // warm-up: compile the panels this surface can host while the shell is idle, so the first open does not hitch
    readonly property var kinds: idx === 0 ? ["workspaces", "sound", "time", "apps"] : idx === 1 ? ["ai", "settings"] : idx === 2 ? ["note"] : ["drop"]
    property var warm: []
    Timer { interval: 1500 + 400 * w.idx; running: true
        onTriggered: { const l = []; for (const k of w.kinds) l.push(Qt.createComponent(Qt.resolvedUrl("../panels/" + Cfg.panelFile(k)), Component.Asynchronous)); w.warm = l; } }
    // content: clipped to the bump as it grows, anchored to the screen edge, so it is revealed out of the line
    readonly property real vis: Math.max(0, Math.min(slot.dep, fd))
    // content follows the curved outline: inset from the rounded bottom corners, and carried inward while the body floats free
    readonly property real hhE: Math.min(fd * 0.5, slot.floating ? 1e4 : 130)
    readonly property real inset: 10 + 0.15 * hhE
    readonly property real floatOff: Math.max(0, Math.min(1, slot.detach)) * 9
    Item {
        id: holder
        readonly property bool hz: w.horiz
        x: (hz ? hit.x + w.inset : (slot.edge === 3 ? hit.x : hit.x + hit.width - w.vis + w.inset)) + (slot.edge === 3 ? w.floatOff : slot.edge === 1 ? -w.floatOff : 0)
        y: (hz ? (slot.edge === 0 ? hit.y : hit.y + hit.height - w.vis + w.inset) : hit.y + w.inset) + (slot.edge === 0 ? w.floatOff : slot.edge === 2 ? -w.floatOff : 0)
        width: hz ? hit.width - 2 * w.inset : Math.max(0, w.vis - w.inset)
        height: hz ? Math.max(0, w.vis - w.inset) : hit.height - 2 * w.inset
        clip: true
        opacity: w.show
        visible: w.show > 0.01 && slot.kind !== ""
        Loader {
            id: ld
            width: holder.hz ? hit.width - 2 * w.inset : hit.width - w.inset
            height: holder.hz ? hit.height - w.inset : hit.height - 2 * w.inset
            x: holder.hz ? 0 : (slot.edge === 3 ? 0 : holder.width - width)
            y: holder.hz ? (slot.edge === 0 ? 0 : holder.height - height) : 0
            active: slot.mapped && slot.kind !== ""
            source: slot.kind === "" ? "" : Qt.resolvedUrl("../panels/" + Cfg.panelFile(slot.kind))
            onLoaded: { item.field = w.field; item.slot = w.slot; item.idx = w.idx; }
        }
    }
}
