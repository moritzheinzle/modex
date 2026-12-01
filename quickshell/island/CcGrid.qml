import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../services"
import "../components"
import "../components/kit"

// The control center's tile grid: 4 columns, small = 1, wide = 2 (rich tiles: 2 and 4). In edit mode tiles
// can be dragged to reorder, resized, removed; everything persists in Settings.ccTiles.
Flow {
    id: g
    property var tiles: []                  // [{id, wide}] in order
    property bool editing: false
    required property var host              // the ControlCenter (state and actions)
    spacing: Theme.s2
    readonly property real cell: (width - spacing * 3) / 4
    readonly property var rich: Settings.ccRich
    function spanOf(id, wide) { return rich.indexOf(id) >= 0 ? (wide ? 4 : 2) : (wide ? 2 : 1); }
    function heightOf(id, wide) {
        switch (id) {
        case "media": return wide ? Theme.sp(96) : Theme.sp(64);
        case "calendar": return wide ? Theme.sp(88) : Theme.sp(64);
        default: return Theme.tile;
        }
    }
    function availOf(id) { return id === "night" ? Connect.hasNight : id === "power" ? Connect.hasProfile : id === "awake" ? Connect.hasCaffeine : id === "media" ? (Media.has || editing) : true; }
    readonly property var names: ({ wifi: "Wi-Fi", bt: "Bluetooth", focus: "Focus", theme: "Light and dark", night: "Night light", power: "Power", mic: "Mic", shot: "Screenshot", awake: "Keep awake", display: "Display",
        weather: "Weather", timers: "Timers", calendar: "Calendar", media: "Media" })

    Repeater { model: g.tiles
        Item {
            id: slot
            required property var modelData
            required property int index
            readonly property string tid: modelData.id
            readonly property bool wide: modelData.wide
            readonly property bool avail: g.availOf(tid)
            readonly property var d: g.host.tileDef(tid)
            visible: avail
            width: avail ? g.spanOf(tid, wide) * g.cell + (g.spanOf(tid, wide) - 1) * g.spacing : 0
            height: avail ? g.heightOf(tid, wide) : 0
            property real dx: 0
            property real dy: 0
            z: dh.active ? 20 : 0
            opacity: dh.active ? 0.85 : 1
            transform: Translate { x: slot.dx; y: slot.dy }

            Loader { anchors.fill: parent; enabled: !g.editing
                sourceComponent: slot.tid === "weather" ? weatherC : slot.tid === "timers" ? timersC : slot.tid === "calendar" ? calC : slot.tid === "media" ? mediaC : stdC }
            Component { id: stdC
                Tile { icon: slot.d.icon || ""; label: slot.d.label || ""; sub: slot.d.sub || ""; wide: slot.wide; active: !!slot.d.active; chevron: !!slot.d.chevron && slot.wide; highlighted: !!slot.d.hl
                    onClicked: if (slot.d.click) slot.d.click()
                    onDetail: if (slot.d.detail) slot.d.detail() } }

            // ---- weather: the last AI weather, no network of its own
            Component { id: weatherC
                Rectangle { id: wt
                    readonly property var w: AiService.lastByKind.weather || null
                    readonly property var gl: ({ "clear": "sun", "partly-cloudy": "cloud-sun", "cloudy": "cloud", "fog": "fog", "rain": "rain", "snow": "snow", "thunderstorm": "storm" })
                    radius: Theme.corner(Theme.tile) * 0.7; color: Theme.chip
                    border.width: wtm.activeFocus ? 2 : 0; border.color: Theme.text
                    Row { anchors.fill: parent; anchors.margins: Theme.s3; spacing: Theme.s3
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: wt.w ? (wt.gl[wt.w.icon] || "cloud") : "cloud"; size: Theme.sp(26); color: wt.w ? Theme.accent : Theme.muted }
                        Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.fsXl * 1.6 - Theme.s3
                            Label { width: parent.width; text: wt.w ? Math.round(wt.w.tempC) + "°  " + wt.w.condition : "No weather yet"; font.weight: Font.DemiBold }
                            Label { width: parent.width; text: wt.w ? wt.w.location + "  ·  H " + Math.round(wt.w.highC) + "° L " + Math.round(wt.w.lowC) + "°" : "Ask the assistant for the weather"; color: Theme.muted; font.pixelSize: Theme.fsSmall } } }
                    MouseArea { id: wtm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Island.openAi(g.host.scrName, wt.w ? "weather " + wt.w.location : "weather", false); } } } }

            // ---- timers: running timers from the assistant, live
            Component { id: timersC
                Rectangle { id: tm
                    readonly property var run: AiService.runningTimers
                    radius: Theme.corner(Theme.tile) * 0.7; color: tm.run.length > 0 ? Theme.accent : Theme.chip
                    Column { anchors.centerIn: parent; width: parent.width - Theme.s2; spacing: 0
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "clock"; size: Theme.sp(20); color: tm.run.length > 0 ? Theme.accentText : Theme.text }
                        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: tm.run.length > 0 ? AiService.fmtLeft(AiService.timerLeft(tm.run[0])) : "Timers"; font.pixelSize: Theme.fsSmall; font.features: { "tnum": 1 }
                            color: tm.run.length > 0 ? Theme.accentText : Theme.text; font.weight: Font.DemiBold }
                        Label { visible: tm.run.length > 1; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "+" + (tm.run.length - 1) + " more"; font.pixelSize: Theme.fsXs; color: Theme.accentText } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Island.openAi(g.host.scrName, "timer 5m", false) } } }

            // ---- calendar / agenda mini: today and the week strip (no calendar source is configured, so no events)
            Component { id: calC
                Rectangle { id: cl
                    radius: Theme.corner(Theme.tile) * 0.7; color: Theme.chip
                    readonly property date now: Clock.now
                    Column { anchors.fill: parent; anchors.margins: Theme.s3; spacing: Theme.s1
                        Row { spacing: Theme.s2
                            Label { text: Qt.formatDate(cl.now, "d"); font.pixelSize: Theme.fsXl; font.weight: Font.Light; elide: Text.ElideNone }
                            Column { anchors.verticalCenter: parent.verticalCenter
                                Label { text: Qt.formatDate(cl.now, "dddd"); font.weight: Font.DemiBold; elide: Text.ElideNone }
                                Label { text: Qt.formatDate(cl.now, "MMMM yyyy"); color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } } }
                        Row { visible: slot.wide; spacing: Theme.s1
                            Repeater { model: 7
                                Rectangle { required property int index
                                    readonly property date dd: new Date(cl.now.getFullYear(), cl.now.getMonth(), cl.now.getDate() + index)
                                    width: (cl.width - Theme.s3 * 2 - Theme.s1 * 6) / 7; height: Theme.sp(30); radius: Theme.s2; color: index === 0 ? Theme.accent : Theme.chipHover
                                    Column { anchors.centerIn: parent
                                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(parent.parent.dd, "ddd").slice(0, 2); font.pixelSize: Theme.fsXs; color: index === 0 ? Theme.accentText : Theme.muted; elide: Text.ElideNone }
                                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(parent.parent.dd, "d"); font.pixelSize: Theme.fsSmall; font.weight: Font.DemiBold; color: index === 0 ? Theme.accentText : Theme.text; elide: Text.ElideNone } } } } } } } }

            // ---- media card with seek
            Component { id: mediaC
                Rectangle { id: md
                    radius: Theme.corner(Theme.tile) * 0.7; color: Theme.chip
                    Component.onCompleted: Media.watchers++
                    Component.onDestruction: Media.watchers = Math.max(0, Media.watchers - 1)
                    Column { anchors.fill: parent; anchors.margins: Theme.s3; spacing: Theme.s2
                        Row { width: parent.width; spacing: Theme.s3
                            Rectangle { width: Theme.sp(38); height: width; radius: Theme.s2; color: Theme.chipHover; clip: true
                                Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; sourceSize.width: 80; sourceSize.height: 80; asynchronous: true } }
                            Column { width: parent.width - Theme.sp(38) - (slot.wide ? Theme.sp(96) : 0) - Theme.s3 * (slot.wide ? 2 : 1); anchors.verticalCenter: parent.verticalCenter
                                Label { width: parent.width; text: Media.has ? Media.title : "Nothing playing"; font.weight: Font.DemiBold }
                                Label { width: parent.width; text: Media.artist; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
                            Row { visible: slot.wide; spacing: Theme.s1; anchors.verticalCenter: parent.verticalCenter
                                IconButton { icon: "previous"; onClicked: Media.prev() } IconButton { icon: Media.playing ? "pause" : "play"; active: true; onClicked: Media.toggle() } IconButton { icon: "next"; onClicked: Media.next() } } }
                        Slider { visible: slot.wide && Media.length > 0; width: parent.width; from: 0; to: 1; step: 0.02; value: Media.length > 0 ? Media.position / Media.length : 0; onMoved: v => Media.seek(v) } } } }

            // ---- edit mode: drag to reorder, size and remove badges
            Rectangle { visible: g.editing; anchors.fill: parent; radius: Theme.corner(Theme.tile) * 0.7; color: "transparent"; border.width: 2; border.color: dh.active ? Theme.accent : Theme.muted
                Rectangle { width: Theme.sp(22); height: width; radius: width / 2; color: Theme.bad; x: -Theme.s1; y: -Theme.s1
                    Icon { anchors.centerIn: parent; name: "minus"; size: Theme.sp(12); color: "#FFFFFF" }
                    MouseArea { anchors.fill: parent; anchors.margins: -Theme.s1; cursorShape: Qt.PointingHandCursor; onClicked: Settings.ccRemove(slot.tid) } }
                Rectangle { width: Theme.sp(22); height: width; radius: width / 2; color: Theme.accent; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: -Theme.s1
                    Icon { anchors.centerIn: parent; name: slot.wide ? "collapse" : "expand"; size: Theme.sp(12); color: Theme.accentText }
                    MouseArea { anchors.fill: parent; anchors.margins: -Theme.s1; cursorShape: Qt.PointingHandCursor; onClicked: Settings.ccToggleWide(slot.tid) } } }
            DragHandler { id: dh; enabled: g.editing; target: null; cursorShape: Qt.ClosedHandCursor
                onTranslationChanged: { slot.dx = translation.x; slot.dy = translation.y; }
                onActiveChanged: {
                    if (active) { Ui.dragStart(); return; }
                    Ui.dragEnd();
                    const c = slot.mapToItem(g, slot.width / 2 + slot.dx, slot.height / 2 + slot.dy);
                    const hit = g.childAt(c.x, c.y);
                    slot.dx = 0; slot.dy = 0;
                    if (hit && hit !== slot && hit.tid) {
                        const before = c.x < hit.x + hit.width / 2 || c.y < hit.y ? hit.tid : (g.nextOf(hit.tid));
                        Settings.ccMove(slot.tid, before);
                    }
                }
                Component.onDestruction: if (active) Ui.dragEnd() }
            Keys.onPressed: e => { if (!g.editing) return; if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) { g.moveBy(slot.tid, -1); e.accepted = true; } else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) { g.moveBy(slot.tid, 1); e.accepted = true; }
                else if (e.key === Qt.Key_Delete) { Settings.ccRemove(slot.tid); e.accepted = true; } else if (e.key === Qt.Key_Space) { Settings.ccToggleWide(slot.tid); e.accepted = true; } }
            activeFocusOnTab: g.editing
            Rectangle { visible: g.editing && slot.activeFocus; anchors.fill: parent; anchors.margins: -2; radius: Theme.corner(Theme.tile) * 0.7 + 2; color: "transparent"; border.width: 2; border.color: Theme.text }
        }
    }
    // the tile after `id` in the full order (for dropping on the second half of a tile)
    function nextOf(id) { const l = Settings.ccList; const i = l.findIndex(t => t.id === id); return i >= 0 && i + 1 < l.length ? l[i + 1].id : ""; }
    function moveBy(id, dir) {
        const l = Settings.ccList.map(t => t.id), i = l.indexOf(id), j = i + dir;
        if (i < 0 || j < 0 || j >= l.length) return;
        Settings.ccMove(id, dir < 0 ? l[j] : (j + 1 < l.length ? l[j + 1] : ""));
    }
}
