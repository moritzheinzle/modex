import QtQuick
import "../core"
import "../services"
import "../components"

// The sub-islands of the split group: one Drop per activity. A drop's rectangle moves from the resting pill to its slot with the shared
// spring `sep` (set by the window), content cross-fades in as the drop frees itself, staggered from the centre. Hovering a drop lifts it
// a little and reveals its controls; a click on the group pins it. The shapes are drawn by SplitShape from the drops' rectangles.
Item {
    id: sc
    property var items: []               // splitLay.items
    property real sep: 0
    property rect pill: Qt.rect(0, 0, 0, 0)
    property real originX: 0             // window x of the group box
    property real originY: 0
    property string scrName: ""
    readonly property int count: items.length
    readonly property var boxes: { const r = []; for (let i = 0; i < drops.count; i++) { const d = drops.itemAt(i); r.push(d ? Qt.vector4d(d.x, d.y, d.width, d.height) : Qt.vector4d(0, 0, 0, 0)); } return r; }
    visible: sep > 0.003
    readonly property bool anyHovered: { for (let i = 0; i < drops.count; i++) { const d = drops.itemAt(i); if (d && d.hov) return true; } return false; }

    function isoWeek(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate())), n = t.getUTCDay() || 7;
        t.setUTCDate(t.getUTCDate() + 4 - n);
        return Math.ceil(((t - new Date(Date.UTC(t.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7);
    }
    Repeater {
        id: drops
        model: sc.items
        Item {
            id: dr
            required property var modelData
            required property int index
            readonly property real fx: sc.originX + modelData.x
            readonly property real fy: sc.originY + modelData.y
            readonly property bool hov: hh.hovered
            property real lift: hov ? Theme.sp(3) : 0
            Behavior on lift { enabled: Theme.motion; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            // stagger from the centre of the group: the drop nearest the middle appears first
            readonly property real dist: Math.abs(index - (sc.count - 1) / 2)
            readonly property real reveal: Math.max(0, Math.min(1, (sc.sep - 0.42 - dist * 0.06) * 3.2))
            x: sc.pill.x + (fx - sc.pill.x) * sc.sep
            y: sc.pill.y + (fy - sc.pill.y) * sc.sep - lift
            width: sc.pill.width + (modelData.w - sc.pill.width) * sc.sep
            height: sc.pill.height + (modelData.h - sc.pill.height) * sc.sep
            HoverHandler { id: hh }
            clip: true
            Item { id: body; x: (dr.width - modelData.w) / 2; y: 0; width: modelData.w; height: modelData.h; opacity: dr.reveal
                Loader { anchors.fill: parent; anchors.margins: Theme.sp(14)
                    sourceComponent: ({ clock: clockC, music: musicC, timer: timerC, focus: focusC, ai: aiC, charging: chargeC, files: filesC, more: moreC })[dr.modelData.a.kind]
                    property var act: dr.modelData.a
                    property bool hovered: dr.hov
                    property real bodyW: dr.modelData.w
                } }
        }
    }

    // ---- the drops
    readonly property color mute: Theme.muted
    Component { id: clockC
        Item {
            readonly property var tm: AiService.runningTimers.length > 0 ? AiService.runningTimers[0] : null
            readonly property var wx: AiService.lastByKind.weather
            Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width; spacing: Theme.sp(2)
                Text { text: Clock.time; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(28); font.weight: Font.Medium; font.features: { "tnum": 1 }; textFormat: Text.PlainText }
                Text { text: Clock.dateLong; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); elide: Text.ElideRight; width: parent.width; textFormat: Text.PlainText }
                Text { color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); elide: Text.ElideRight; width: parent.width; textFormat: Text.PlainText
                    text: tm ? "Timer " + AiService.fmtLeft(AiService.timerLeft(tm)) : (wx ? Math.round(wx.tempC) + "° " + wx.condition : "Week " + sc.isoWeek(Clock.now)) } }
        } }
    Component { id: musicC
        Item { id: m
            readonly property bool demo: !Media.has
            Component.onCompleted: { Media.watchers++; Media.sample(); }
            Component.onDestruction: Media.watchers--
            Rectangle { id: art; width: Theme.sp(56); height: width; radius: Theme.sp(12); color: Theme.chip; clip: true; anchors.verticalCenter: parent.verticalCenter
                Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 128; visible: status === Image.Ready }
                Icon { anchors.centerIn: parent; name: "music"; size: Theme.sp(22); color: Theme.muted; visible: Media.art === "" } }
            Column { x: art.width + Theme.sp(12); width: parent.width - x; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp(2)
                Text { width: parent.width; text: m.demo ? "Sample track" : Media.title; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(14); font.weight: Font.Medium; elide: Text.ElideRight; textFormat: Text.PlainText }
                Text { width: parent.width; text: m.demo ? "Sample artist" : Media.artist; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); elide: Text.ElideRight; textFormat: Text.PlainText }
                Item { width: parent.width; height: Theme.sp(10)
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Theme.sp(2); radius: 1; color: Theme.alpha(Theme.text, 0.14)
                        Rectangle { width: parent.width * (m.demo ? 0.35 : Math.min(1, Media.position / Math.max(1, Media.length))); height: parent.height; radius: 1; color: Theme.text } } }
                Item { width: parent.width; height: Theme.sp(24); opacity: hovered ? 1 : 0
                    Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
                    Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.sp(14)
                        Repeater { model: [{ i: "previous", a: 0 }, { i: Media.playing ? "pause" : "play", a: 1 }, { i: "next", a: 2 }]
                            Item { required property var modelData; width: Theme.sp(24); height: width
                                Icon { anchors.centerIn: parent; name: modelData.i; size: Theme.sp(16); check: "box" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (modelData.a === 0) Media.prev(); else if (modelData.a === 1) Media.toggle(); else Media.next(); } } } } } }
            }
            // wheel on the music drop changes the volume
            WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => Sys.stepVolume(e.angleDelta.y > 0 ? 0.03 : -0.03) }
        } }
    Component { id: timerC
        Item { id: t
            readonly property var tm: act.tid === "" ? null : (AiService.timers.find(x => x.id === act.tid) || null)
            readonly property int secs: tm ? AiService.timerLeft(tm) : 192
            readonly property real frac: tm ? secs / Math.max(1, tm.durationSec) : 0.64
            Ring { id: rg; width: Theme.sp(44); height: width; thickness: Theme.sp(2); track: Theme.alpha(Theme.text, 0.14); value: t.frac; animate: false; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
            Column { x: rg.width + Theme.sp(12); width: parent.width - x; anchors.verticalCenter: parent.verticalCenter
                Text { text: AiService.fmtLeft(t.secs); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(20); font.weight: Font.Light; font.features: { "tnum": 1 }; textFormat: Text.PlainText }
                Text { width: parent.width; text: t.tm ? (t.tm.label !== "" ? t.tm.label : "Timer") : "Pasta"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); elide: Text.ElideRight; textFormat: Text.PlainText } }
            Item { anchors.right: parent.right; anchors.top: parent.top; width: Theme.sp(22); height: width; opacity: hovered ? 1 : 0; visible: t.tm !== null
                Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
                Icon { anchors.centerIn: parent; name: "close"; size: Theme.sp(12); color: Theme.muted; check: "box" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AiService.removeTimer(act.tid) } }
        } }
    Component { id: focusC
        Item {
            Ring { id: fr; width: Theme.sp(44); height: width; thickness: Theme.sp(2); track: Theme.alpha(Theme.text, 0.14); value: Focus.running ? Focus.progress : 0.4; animate: false; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
            Column { x: fr.width + Theme.sp(12); width: parent.width - x; anchors.verticalCenter: parent.verticalCenter
                Text { text: Focus.running ? Focus.text : "25:00"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(20); font.weight: Font.Light; font.features: { "tnum": 1 }; textFormat: Text.PlainText }
                Text { text: "Focus"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText } }
            Item { anchors.right: parent.right; anchors.top: parent.top; width: Theme.sp(22); height: width; opacity: hovered ? 1 : 0
                Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
                Icon { anchors.centerIn: parent; name: Focus.running ? "pause" : "play"; size: Theme.sp(12); color: Theme.muted; check: "box" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Focus.toggle() } }
        } }
    Component { id: aiC
        Item {
            Column { anchors.verticalCenter: parent.verticalCenter; width: parent.width; spacing: Theme.sp(2)
                Text { text: AiService.busy ? "Thinking" : "Answer ready"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(16); font.weight: Font.Medium; textFormat: Text.PlainText }
                Item { width: parent.width; height: Theme.sp(24)
                    AiThread { y: (parent.height - height) / 2; amp: Theme.sp(6); maxLen: Theme.sp(110); lenMin: Theme.sp(48); lenMax: Theme.sp(110); pluckOn: false; state: AiService.busy ? "thinking" : "ready" } }
                Text { width: parent.width; text: AiService.prompt !== "" ? AiService.prompt : "Assistant"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); elide: Text.ElideRight; textFormat: Text.PlainText } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Island.openLauncher(sc.scrName) }
        } }
    Component { id: chargeC
        Item {
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp(2)
                Row { spacing: Theme.sp(6)
                    Icon { name: "bolt"; size: Theme.sp(20); color: Theme.good; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: (Sys.hasBattery ? Math.round(Sys.batteryPct) : 80) + "%"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(24); font.weight: Font.Light; textFormat: Text.PlainText } }
                Text { text: "Charging"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText } }
        } }
    Component { id: filesC
        Item {
            readonly property int cnt: Shelf.items.length > 0 ? Shelf.items.length : 3
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp(6)
                Row { spacing: Theme.sp(6)
                    Repeater { model: Math.min(3, cnt)
                        Rectangle { width: Theme.sp(30); height: Theme.sp(30); radius: Theme.sp(8); color: Theme.chip
                            Icon { anchors.centerIn: parent; name: "file"; size: Theme.sp(16); color: Theme.muted; check: "box" } } } }
                Text { text: cnt + (cnt === 1 ? " file on the shelf" : " files on the shelf"); color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText } }
        } }
    Component { id: moreC
        Item {
            Column { anchors.verticalCenter: parent.verticalCenter
                Text { text: "+" + (act.n || 0); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sp(28); font.weight: Font.Light; textFormat: Text.PlainText }
                Text { text: "more"; color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sp(12); textFormat: Text.PlainText } }
        } }
}
