import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../ui"

// Hovering the resting time: the activities hang from the top edge as separate liquid drops (clock in the middle, up to three
// beside it). One shared spring `sep` pulls them out of the middle; line.frag draws them from a field of their own. The window
// exists only while they show and takes input only on the drops.
PanelWindow {
    id: w
    required property var scr
    required property var field
    screen: scr
    visible: sep > 0.004
    anchors { top: true; left: true; right: true }
    implicitHeight: Math.ceil(dh * 1.25) + 40
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "modex-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property real k: Cfg.scale
    readonly property real dh: Math.round(118 * k)
    readonly property bool open: field.splitOpen
    property real sep: open ? 1 : 0
    Behavior on sep { enabled: Cfg.motion; SpringAnimation { spring: 3.4; damping: w.open ? 0.34 : 0.6; epsilon: 0.002 } }

    // ---- what is going on; only replaced when the set changes
    readonly property var raw: {
        const on = x => Cfg.splitKinds.indexOf(x) >= 0, t = field.splitTest, has = x => t.indexOf(x) >= 0, o = [];
        if (on("music") && (Media.playing || has("music"))) o.push({ id: "music", kind: "music", w: 320 });
        if (on("timer")) {
            for (const tm of AiService.runningTimers.slice(0, 3)) o.push({ id: "timer:" + tm.id, kind: "timer", tid: tm.id, w: 190 });
            if (has("timer") && AiService.runningTimers.length === 0) o.push({ id: "timer:test", kind: "timer", tid: "", w: 190 });
        }
        if (on("ai") && (AiService.busy || field.answerWaiting || has("ai"))) o.push({ id: "ai", kind: "ai", w: 200 });
        if (on("charging") && ((Power.ready && Power.charging && Power.pct < 100) || has("charging"))) o.push({ id: "charging", kind: "charging", w: 160 });
        if (on("files") && (Pocket.items.length > 0 || has("files"))) o.push({ id: "files", kind: "files", w: 190 });
        return o;
    }
    readonly property string key: raw.map(a => a.id).join("|")
    property var acts: []
    onKeyChanged: acts = raw
    Component.onCompleted: acts = raw
    // at most four drops: clock plus three, the last one counting what does not fit
    readonly property var order: {
        let o = acts.slice();
        if (o.length > 3) o = o.slice(0, 2).concat([{ id: "more", kind: "more", w: 150, n: o.length - 2 }]);
        const l = [], r = [];
        o.forEach((a, i) => (i % 2 === 0 ? r : l).push(a));
        return l.reverse().concat([{ id: "clock", kind: "clock", w: 210 }], r);
    }
    // slot rectangles: the clock stays exactly centred when that fits, else the row is centred; narrowed to fit
    readonly property var slots: {
        const n = order.length, gap = Math.round(Math.max(18, field.meniscus * 0.7));
        const sum = order.reduce((s, a) => s + a.w * k, 0);
        const fit = Math.min(1, (field.ow - 80 - (n - 1) * gap) / Math.max(1, sum));
        const ws = order.map(a => Math.round(a.w * k * fit)), ci = order.findIndex(a => a.kind === "clock");
        const before = ws.slice(0, ci).reduce((s, v) => s + v + gap, 0), total = ws.reduce((s, v) => s + v, 0) + (n - 1) * gap;
        const ext = Math.max(before, total - before - ws[ci]);
        let x = 2 * ext + ws[ci] <= field.ow - 40 ? field.ow / 2 - ws[ci] / 2 - before : field.ow / 2 - total / 2;
        return ws.map((v, i) => { const r = { a: order[i], x: Math.round(x), w: v }; x += v + gap; return r; });
    }
    readonly property real pillW: Math.round(120 * k)
    readonly property real s: Math.max(0, sep)
    function lerp(a, b) { return a + (b - a) * s; }
    readonly property var rects: slots.map(sl => {
        const c = lerp(field.ow / 2, sl.x + sl.w / 2), wd = Math.max(2, lerp(pillW, sl.w));
        return { x: c - wd / 2, w: wd, h: Math.max(0, dh * Math.min(1.15, s)) }; })
    function pv(i) { const r = rects[i]; return r ? Qt.vector4d(r.x + r.w / 2, r.w / 2, r.h, 0) : Qt.vector4d(0, 0, 0, 0); }

    QtObject {
        id: drops
        readonly property vector4d geom: w.field.geom
        readonly property vector4d baseV: Qt.vector4d(-1, -1, -1, -1)
        readonly property vector4d none: Qt.vector4d(0, 0, 0, 0)
        readonly property vector4d swellV: none
        readonly property vector4d waveV: none
        readonly property vector4d edgesV: none
        readonly property vector4d openV: none
        readonly property vector4d pV0: w.pv(0)
        readonly property vector4d pV1: w.pv(1)
        readonly property vector4d pV2: w.pv(2)
        readonly property vector4d pV3: w.pv(3)
        readonly property vector4d gV0: none
        readonly property vector4d gV1: none
        readonly property vector4d gV2: none
        readonly property vector4d gV3: none
        readonly property vector4d gV4: none
        readonly property vector4d cutV0: none
        readonly property vector4d cutV1: none
        readonly property vector4d cutV2: none
        readonly property vector4d cutV3: none
        readonly property vector4d fxV: Qt.vector4d(0, 0, w.field.meniscus * 0.6, w.field.vis)
        readonly property int aiBody: -1
    }

    component Box: Item { property int i: 0; readonly property var r: w.visible && i < w.rects.length ? w.rects[i] : null
        x: r ? r.x : 0; y: 0; width: r ? r.w : 0; height: r ? r.h : 0 }
    Box { id: b0; i: 0 } Box { id: b1; i: 1 } Box { id: b2; i: 2 } Box { id: b3; i: 3 }
    // the middle stays part of the surface while the drops part, so the pointer is never lost
    Item { id: mid; x: (w.width - width) / 2; width: Math.round(220 * w.k); height: Cfg.restH }
    mask: Region { Region { item: w.open ? mid : null } Region { item: b0 } Region { item: b1 } Region { item: b2 } Region { item: b3 } }
    BackgroundEffect.blurRegion: Pal.blur && w.visible && w.s > 0.5 ? blur : null
    Region { id: blur
        Region { item: b0; radius: Math.min(Cfg.corner, w.dh / 2) } Region { item: b1; radius: Math.min(Cfg.corner, w.dh / 2) }
        Region { item: b2; radius: Math.min(Cfg.corner, w.dh / 2) } Region { item: b3; radius: Math.min(Cfg.corner, w.dh / 2) } }

    LineFx { anchors.fill: parent; field: drops; cuts: false }
    Item {
        id: all
        anchors.fill: parent
        HoverHandler { onHoveredChanged: w.field.splitHover("drops", hovered) }
        MouseArea { anchors.fill: parent; onClicked: w.field.splitPinned = true }
        Repeater {
            model: w.slots.length
            Item {
                id: dr
                required property int index
                readonly property var sl: w.slots[index] || null
                readonly property var r: w.rects[index] || null
                x: r ? r.x : 0; width: r ? r.w : 0; height: r ? r.h : 0
                clip: true
                HoverHandler { id: hh }
                Loader {
                    x: (dr.width - width) / 2; y: Math.round(8 * w.k)
                    width: dr.sl ? Math.max(0, dr.sl.w - 2 * Math.round(24 * w.k)) : 0
                    height: Math.round(88 * w.k)
                    opacity: Math.max(0, Math.min(1, (w.sep - 0.55) * 2.6))
                    property var act: dr.sl ? dr.sl.a : ({})
                    property bool hovered: hh.hovered
                    sourceComponent: ({ clock: clockC, music: musicC, timer: timerC, ai: aiC, charging: chargeC, files: filesC, more: moreC })[act.kind] || null
                }
            }
        }
    }

    component T: CText { px: Math.round(12 * w.k); boxH: Math.round(18 * w.k); color: Pal.muted; maxW: parent ? parent.width : 100 }
    component Big: CText { px: Math.round(24 * w.k); boxH: Math.round(34 * w.k); maxW: parent ? parent.width : 100 }
    component Tap: Item {
        property string icon: ""
        signal tapped()
        width: Math.round(26 * w.k); height: width
        Icon { anchors.centerIn: parent; name: parent.icon; size: Math.round(16 * w.k) }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.tapped() }
    }
    function week(d) { const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate())), n = t.getUTCDay() || 7; t.setUTCDate(t.getUTCDate() + 4 - n);
        return Math.ceil(((t - new Date(Date.UTC(t.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7); }

    Component { id: clockC
        Item { Column { anchors.centerIn: parent; width: parent.width
            readonly property var wx: AiService.lastByKind.weather
            CText { anchors.horizontalCenter: parent.horizontalCenter; text: Clock.time; px: Math.round(40 * w.k); boxH: Math.round(48 * w.k) }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: Clock.dateShort }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: parent.wx ? Math.round(parent.wx.tempC) + "° " + parent.wx.condition : "Week " + w.week(Clock.now) } } } }
    Component { id: musicC
        Item { id: m
            Timer { interval: 1000; repeat: true; running: w.visible && Media.playing; triggeredOnStart: true; onTriggered: Media.sample() }
            Rectangle { id: art; width: Math.round(52 * w.k); height: width; radius: 12; color: Pal.chip; clip: true; y: Math.round(6 * w.k)
                Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 128; visible: status === Image.Ready }
                Icon { anchors.centerIn: parent; name: "music"; size: Math.round(20 * w.k); color: Pal.muted; visible: Media.art === "" } }
            Column { x: art.width + 12; width: parent.width - x; y: Math.round(8 * w.k)
                T { text: Media.ready ? Media.title : "Sample track"; color: Pal.text; px: Math.round(14 * w.k); boxH: Math.round(22 * w.k) }
                T { text: Media.ready ? Media.artist : "Sample artist" }
                Item { width: parent.width; height: Math.round(12 * w.k)
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: Pal.chip
                        Rectangle { width: parent.width * (Media.length > 0 ? Math.min(1, Media.position / Media.length) : 0.35); height: 2; radius: 1; color: Pal.text } } } }
            Row { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; spacing: 16
                Tap { icon: "previous"; onTapped: Media.prev() }
                Tap { icon: Media.playing ? "pause" : "play"; onTapped: Media.toggle() }
                Tap { icon: "next"; onTapped: Media.next() } } } }
    Component { id: timerC
        Item { id: t
            readonly property var tm: AiService.timers.find(x => x.id === act.tid) || null
            readonly property int secs: tm ? AiService.timerLeft(tm) : 192
            Column { anchors.centerIn: parent; width: parent.width
                Big { anchors.horizontalCenter: parent.horizontalCenter; text: AiService.fmtLeft(t.secs) }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: t.tm && t.tm.label !== "" ? t.tm.label : "Timer" }
                Item { width: parent.width; height: Math.round(10 * w.k)
                    Rectangle { anchors.centerIn: parent; width: parent.width * 0.7; height: 3; radius: 2; color: Pal.chip
                        Rectangle { width: parent.width * (t.tm ? Math.max(0, Math.min(1, t.secs / Math.max(1, t.tm.durationSec))) : 0.6); height: 3; radius: 2; color: Pal.accent } } }
                Item { width: parent.width; height: Math.round(22 * w.k)
                    Tap { anchors.centerIn: parent; icon: "close"; visible: t.tm !== null; onTapped: AiService.removeTimer(act.tid) } } } } }
    Component { id: aiC
        Item {
            Column { anchors.centerIn: parent; width: parent.width
                T { anchors.horizontalCenter: parent.horizontalCenter; text: AiService.busy ? "Working" : "Answer ready"; color: Pal.text; px: Math.round(16 * w.k); boxH: Math.round(26 * w.k) }
                T { anchors.horizontalCenter: parent.horizontalCenter; text: AiService.busy && AiService.status !== "" ? AiService.status : (AiService.prompt || "Assistant") } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { w.field.splitClose(); Cur.toggleUser("ai", "", false); } } } }
    Component { id: chargeC
        Item { Column { anchors.centerIn: parent; width: parent.width
            Big { anchors.horizontalCenter: parent.horizontalCenter; text: (Power.ready ? Power.pct : 80) + " %" }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: "Charging" } } } }
    Component { id: filesC
        Item { id: fi
            readonly property var list: Pocket.items.slice(-3)
            Column { anchors.centerIn: parent; width: parent.width
                T { visible: fi.list.length === 0; anchors.horizontalCenter: parent.horizontalCenter; text: "Files on the shelf" }
                Repeater { model: fi.list
                    T { required property string modelData; anchors.horizontalCenter: parent.horizontalCenter; text: Pocket.name(modelData); color: Pal.text
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Pocket.open(modelData) } } } } } }
    Component { id: moreC
        Item { Column { anchors.centerIn: parent; width: parent.width
            Big { anchors.horizontalCenter: parent.horizontalCenter; text: "+" + (act.n || 0) }
            T { anchors.horizontalCenter: parent.horizontalCenter; text: "more" } } } }
}
