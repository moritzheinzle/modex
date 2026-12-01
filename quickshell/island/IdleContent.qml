import QtQuick
import "../core"
import "../services"
import "../components"
import "../shared/ui"
import "../bar"

// Resting island: compact live activity on both sides; in the middle the clock (or whatever the user placed here), exactly
// centred (both sides are equally wide). Without activity the glance (the most useful thing right now) joins it, and the two
// are centred as one group. Without a module in the middle it shows the track title or the glance there.
Item {
    id: c
    property string scrName: ""
    property var screenObj
    readonly property bool playing: Media.has && Media.playing
    property real maxW: 100000
    readonly property real side: Math.max(left.implicitWidth, right.implicitWidth)
    readonly property bool clockHovered: midHh.hovered && midIds.indexOf("clock") >= 0
    property real surfW: 100000          // the island's width right now, while it springs to implicitWidth
    readonly property real glanceGap: Theme.sp(16)
    readonly property real glanceRoom: Math.min(Theme.sp(230), maxW - midW - glanceGap - Theme.sp(40))
    readonly property bool beside: midIds.length > 0 && !Island.hasActivity && Glance.now_.kind !== "" && glanceRoom >= Theme.sp(60)
    implicitHeight: Island.restH
    // without side islands the clock has nowhere else to be
    readonly property var midIds: {
        const o = Settings.center.filter(i => i !== "media");
        if (!Island.sidesShown && o.indexOf("clock") < 0) o.push("clock");
        return o;
    }
    readonly property bool titled: midIds.length === 0 && playing && Media.title !== ""
    // with no music, timer or running work in the middle's place, it shows the glance
    readonly property bool glancing: midIds.length === 0 && !titled && !AiService.busy && AiService.runningTimers.length === 0 && !Focus.running
    readonly property real midW: titled ? trk.width : glancing ? glance.implicitWidth : mid.implicitWidth
    // what the glance adds to the group; "grown" is how much of it the island has room for in this frame
    readonly property real extra: beside && side2.implicitWidth > 0 ? glanceGap + side2.width : 0
    property real extraEased: extra
    Behavior on extraEased { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
    // with activity the side rows need the room at once, so the clock does not travel through them
    readonly property real grown: Island.hasActivity ? 0 : Math.max(0, Math.min(extraEased, surfW - midW - Theme.sp(40)))
    implicitWidth: Math.max(Theme.sp(Settings.islandWidth * 0.75), midW + 2 * side + extra + Theme.sp(40))

    property bool _watchingMedia: false
    function syncWatch() {
        const want = c.playing && Media.length > 0 && c.visible;
        if (want === _watchingMedia) return;
        _watchingMedia = want;
        if (want) { Media.watchers++; Media.sample(); }
        else Media.watchers = Math.max(0, Media.watchers - 1);
    }
    onPlayingChanged: syncWatch()
    onVisibleChanged: syncWatch()
    Connections { target: Media; function onLengthChanged() { c.syncWatch(); } }
    Component.onCompleted: syncWatch()
    Component.onDestruction: if (_watchingMedia) { _watchingMedia = false; Media.watchers = Math.max(0, Media.watchers - 1); }

    ModuleRow { id: mid; anchors.centerIn: parent; anchors.horizontalCenterOffset: -c.grown / 2; ids: c.midIds; screenObj: c.screenObj; compact: true; plain: true
        HoverHandler { id: midHh } }
    Label { id: trk; visible: c.titled; anchors.centerIn: parent; text: Media.title; font.weight: Font.Medium; elide: Text.ElideRight
        width: Math.min(Theme.sp(150), Math.ceil(trkM.advanceWidth) + 1)
        TextMetrics { id: trkM; font: trk.font; text: trk.text } }
    GlanceView { id: glance; visible: c.glancing; anchors.centerIn: parent; width: implicitWidth }
    // fades in only once it lies wholly inside the island, so no frame shows it cut off
    GlanceView { id: side2; visible: c.beside && opacity > 0; width: Math.max(0, Math.min(implicitWidth, c.glanceRoom))
        x: mid.x + mid.width + c.glanceGap; anchors.verticalCenter: parent.verticalCenter
        opacity: c.extra > 0 ? Math.max(0, Math.min(1, (c.grown - c.extra) / Theme.sp(16) + 1)) : 0 }
    Row {
        id: left
        anchors.left: parent.left; anchors.leftMargin: Theme.sp(10); anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.sp(6)
        Rectangle { id: art; visible: c.playing; width: Theme.sp(22); height: width; radius: Theme.sp(6); color: Theme.chip
            anchors.verticalCenter: parent.verticalCenter
            RoundImage { anchors.fill: parent; source: Media.art; radius: parent.radius; pixels: 64 }
            Icon { anchors.centerIn: parent; name: "music"; size: Theme.sp(12); color: Theme.muted; visible: Media.art === "" }
            Bar { visible: c.playing && Media.length > 0; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                anchors.margins: 2; height: Math.max(3, Theme.sp(3)); value: Media.position / Math.max(1, Media.length); ink: "#ffffff"; fill: Theme.accent; animate: false }
            HoverHandler { enabled: Settings.mediaHover && !Settings.splitOn; onHoveredChanged: if (hovered) Island.mediaIn(c.scrName) } }
        // assistant timers: a small progress ring and the live countdown (the end date drives it, so it cannot drift)
        Row { id: tmr; visible: AiService.runningTimers.length > 0; spacing: Theme.sp(5); anchors.verticalCenter: parent.verticalCenter
            readonly property var t: AiService.runningTimers.length > 0 ? AiService.runningTimers[0] : null
            // the last 10 seconds pulse softly (the only animation here, and only while it counts down)
            readonly property bool urgent: t !== null && AiService.timerLeft(t) <= 10 && AiService.timerLeft(t) > 0
            SequentialAnimation on opacity { running: tmr.urgent && tmr.visible && c.visible && Theme.motion; loops: Animation.Infinite
                NumberAnimation { to: 0.45; duration: 420; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 420; easing.type: Easing.InOutSine } }
            onUrgentChanged: if (!urgent) opacity = 1
            Ring { width: Theme.sp(18); height: width; thickness: Theme.sp(2.4); anchors.verticalCenter: parent.verticalCenter; animate: false
                value: tmr.t ? AiService.timerLeft(tmr.t) / tmr.t.durationSec : 0; color: Theme.accent }
            Label { text: tmr.t ? AiService.fmtLeft(AiService.timerLeft(tmr.t)) : ""; color: Theme.accent; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone }
            Label { visible: AiService.runningTimers.length > 1; text: "+" + (AiService.runningTimers.length - 1); color: Theme.muted; font.pixelSize: Theme.fsSmall; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone } }
        Label { visible: Focus.running; text: Focus.text; color: Theme.accent; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
            anchors.verticalCenter: parent.verticalCenter }
    }
    Row {
        id: right
        anchors.right: parent.right; anchors.rightMargin: Theme.sp(10); anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.sp(7)
        layoutDirection: Qt.RightToLeft
        Item { id: bars; visible: c.playing; width: Theme.sp(18); height: Theme.sp(16); anchors.verticalCenter: parent.verticalCenter
            // The equaliser only moves for a few seconds after the track or play state changes and while the pointer is on it.
            // A permanently running animation keeps the render thread at 60 fps for as long as music plays.
            property bool recent: false
            readonly property string trackKey: Media.title + "|" + c.playing
            onTrackKeyChanged: { recent = true; calm.restart(); }
            Timer { id: calm; interval: 4000; onTriggered: bars.recent = false }
            HoverHandler { id: barsHover; enabled: Settings.mediaHover && !Settings.splitOn; onHoveredChanged: if (hovered) Island.mediaIn(c.scrName) }
            // bars slide inside a clipped cell with render-thread animators: no per-frame JS on the GUI thread
            Repeater { model: 4
                Item { required property int index
                    x: index * Theme.sp(5); width: Theme.sp(3); height: bars.height; clip: true
                    Rectangle { id: bar; width: parent.width; height: parent.height; radius: width / 2; color: Theme.accent; y: parent.height - Theme.sp(4)
                        SequentialAnimation { running: bars.visible && c.visible && Theme.motion && (bars.recent || barsHover.hovered); loops: Animation.Infinite
                            YAnimator { target: bar; from: bars.height - Theme.sp(4); to: 0; duration: 380 + index * 90; easing.type: Easing.InOutSine }
                            YAnimator { target: bar; from: 0; to: bars.height - Theme.sp(4); duration: 420 + index * 70; easing.type: Easing.InOutSine } } } } } }
        AiThread { visible: AiService.busy; maxLen: Theme.sp(28); readyLen: Theme.sp(28); lenMin: Theme.sp(28); lenMax: Theme.sp(28); amp: Theme.sp(5); pluckOn: false
            state: AiService.attention ? "confirm" : "thinking"; anchors.verticalCenter: parent.verticalCenter }
        Label { id: aiStatus; visible: AiService.busy && AiService.status !== ""; text: AiService.status; color: Theme.muted
            font.pixelSize: Theme.fsSmall; opacity: 0.85; elide: Text.ElideRight
            width: Math.min(Math.ceil(aiStatusMetrics.advanceWidth), Theme.sp(88)); anchors.verticalCenter: parent.verticalCenter
            TextMetrics { id: aiStatusMetrics; font: aiStatus.font; text: aiStatus.text } }
        Rectangle { visible: Shelf.items.length > 0; width: Math.max(Theme.sp(20), dc.implicitWidth + Theme.sp(10)); height: Theme.sp(20); radius: height / 2; color: Theme.chipHover
            anchors.verticalCenter: parent.verticalCenter
            Row { anchors.centerIn: parent; spacing: Theme.sp(3)
                Icon { name: "tray"; size: Theme.sp(12); anchors.verticalCenter: parent.verticalCenter }
                Label { id: dc; text: Shelf.items.length; font.pixelSize: Theme.fsSmall; anchors.verticalCenter: parent.verticalCenter } } }
        Icon { visible: Sys.hasBattery && Sys.charging && Sys.batteryPct < 100; name: "bolt"; color: Theme.good; size: Theme.sp(14); anchors.verticalCenter: parent.verticalCenter }
    }
}
