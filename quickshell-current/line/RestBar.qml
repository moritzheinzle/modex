import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../ui"

// The resting content of the "minimal" setting: workspace pips left, the time in the middle, a small status right. Bare text and
// icons with a soft shadow, no boxes. Only these three groups take pointer input; each opens its drop on hover or click.
PanelWindow {
    id: w
    required property var scr
    required property var field
    screen: scr
    visible: Cfg.rest === "minimal"
    anchors { top: true; left: true; right: true }
    implicitHeight: Cfg.restH
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "modex-status"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property var wss: Niri.wsFor(w.scr ? w.scr.name : "")
    readonly property real margin: Math.round(16 * Cfg.scale)
    readonly property real glyph: Math.round(14 * Cfg.scale)
    readonly property real fontPx: Math.round(12 * Cfg.scale)
    // a group steps aside while a drop hangs over it
    function covered(item) {
        if (field.splitOpen) return true;
        const sl = [field.sEdge, field.sUser, field.sNote, field.sDrop];
        return sl.some(s => s.edge === 0 && (s.want || s.pendingOpen || s.dep > 12)
            && item.x + item.width > s.centre - s.len / 2 - field.meniscus && item.x < s.centre + s.len / 2 + field.meniscus);
    }

    mask: Region {
        Region { item: leftG.live ? leftG : null }
        Region { item: midG.live ? midG : null }
        Region { item: rightG.live ? rightG : null }
    }

    Timer { id: openT; property string purpose: ""; property real cx: 0; interval: Math.max(80, Cfg.delay)
        onTriggered: {
            const f = w.field;
            if (Cur.noHover || f.pinned || f.userKind !== "" || f.dragging > 0 || f.kbdSlot >= 0) return;
            f.openEdge(0, purpose, cx);
        } }
    Timer { id: shutT; interval: Math.max(220, Cfg.closeDelay)
        onTriggered: { const f = w.field; if (!f.pinned && !f.overPanel && f.dragging === 0 && f.kbdSlot !== 0 && f.sEdge.want && f.sEdge.edge === 0) f.closeSlot(f.sEdge); } }
    function hover(on, purpose, cx) {
        if (Cur.noHover) return;
        if (on) { shutT.stop(); if (field.pinned || field.userKind !== "") return; openT.purpose = purpose; openT.cx = cx; openT.restart(); }
        else { if (openT.purpose === purpose) openT.stop(); if (!field.pinned && field.sEdge.want && field.sEdge.edge === 0) shutT.restart(); }
    }
    function toggle(purpose, cx) {
        openT.stop(); shutT.stop();
        const same = field.sEdge.want && field.sEdge.kind === purpose && field.pinned;
        for (const o of Cur.fields) o.dismiss();
        if (!same) field.pinEdge(0, purpose, cx);
    }

    // one clickable group of resting content
    component Group: Item {
        id: grp
        default property alias content: row.data
        property string purpose: ""
        property alias spacing: row.spacing
        property bool hidden: false
        readonly property bool live: w.visible && !hidden
        readonly property real cx: x + width / 2
        y: 0
        height: w.height
        width: row.implicitWidth + 16
        opacity: hidden ? 0 : (ma.containsMouse ? 1 : 0.94)
        Behavior on opacity { enabled: Cfg.motion; NumberAnimation { duration: 160 } }
        MouseArea { id: ma; anchors.fill: parent; enabled: grp.live; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: {
                if (grp.purpose === "time" && Cfg.splitOn) { if (!Cur.noHover) w.field.splitHover("rest", containsMouse); }
                else w.hover(containsMouse, grp.purpose, grp.cx);
            }
            onClicked: w.toggle(grp.purpose, grp.cx) }
        Row { id: row; x: 8; height: parent.height; spacing: 10 }
    }
    component Label: CText { y: Math.round((w.height - boxH) / 2); boxH: Math.round(20 * Cfg.scale); px: w.fontPx; bold: true; }
    component Glyph: Icon { y: Math.round((w.height - height) / 2); size: w.glyph; color: Pal.text }

    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Pal.restShadow; shadowBlur: 0.35; blurMax: 16; shadowVerticalOffset: 1 }

        Group {
            id: leftG
            x: w.margin - 8
            purpose: "workspaces"
            spacing: 6
            hidden: w.covered(leftG)
            Repeater {
                model: w.wss
                Rectangle {
                    required property var modelData
                    readonly property bool active: !!modelData.is_active
                    readonly property bool urgent: !!modelData.is_urgent
                    y: Math.round((w.height - height) / 2)
                    width: active ? 18 : 6; height: 6; radius: 3
                    color: urgent ? Pal.warn : Pal.text
                    opacity: active || urgent ? 1 : Niri.winsFor(modelData.id).length > 0 ? 0.7 : 0.38
                    Behavior on width { enabled: Cfg.motion; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                }
            }
            Rectangle { visible: w.wss.length === 0; y: Math.round((w.height - height) / 2); width: 6; height: 6; radius: 3; color: Pal.text; opacity: 0.38 }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property double last: 0
                onWheel: e => { const dy = e.angleDelta.y; if (Math.abs(dy) < 1 || Date.now() - last < 120) return; last = Date.now(); Niri.step(dy < 0 ? 1 : -1); }
            }
        }
        Group {
            id: midG
            x: Math.round((w.width - width) / 2)
            purpose: "time"
            hidden: w.covered(midG)
            Label { text: Clock.timeFull }
            Glyph { visible: Media.playing; name: "music" }
            Label { visible: AiService.runningTimers.length > 0; color: Pal.accent
                text: { const _ = AiService.nowSec; return AiService.runningTimers.length > 0 ? AiService.fmtLeft(AiService.timerLeft(AiService.runningTimers[0])) : ""; } }
        }
        Group {
            id: rightG
            x: Math.round(w.width - width - w.margin + 8)
            purpose: "sound"
            hidden: w.covered(rightG)
            spacing: 12
            Glyph { name: Net.wifiOn ? "wifi" : "wifi-off"; opacity: Net.up ? 1 : 0.6 }
            Glyph { name: (Audio.muted || Audio.volume <= 0) ? "volume-mute" : "volume"; opacity: Audio.muted ? 0.6 : 1
                WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: e => { if (Audio.ready && Math.abs(e.angleDelta.y) >= 1) Audio.step(e.angleDelta.y > 0 ? 0.04 : -0.04); } } }
            Glyph { visible: Power.ready; name: "battery"; level: Power.pct / 100; charging: Power.charging; color: Power.charging ? Pal.good : Power.pct <= 15 ? Pal.bad : Pal.text }
            Label { visible: Power.ready; text: Power.pct + "%" }
        }
    }
}
