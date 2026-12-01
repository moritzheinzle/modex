import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../core"
import "../services"
import "../components"
// One bar module. Same component for every style and for the centre island.
Item {
    id: m
    required property string modId
    property var screenObj
    property bool compact: false
    property bool plain: false      // inside the centre island: no hover popouts of its own
    property int level: 0            // 0 full, 1 short title, 2 no title, 3 icons only, 4 one pill (pips / battery)
    property string side: "left"
    readonly property string popKey: modId === "__gear" ? "settings" : modId          // the id the open panel is known by
    readonly property bool tight: side === "right"                       // right island: ~22 px pitch, no labels at rest
    readonly property bool hov: !plain && side !== "left"                 // the left island opens its one panel as a whole
    // modules that go first when a side has to get smaller (level 3 = fewer modules, level 4 = one pill)
    readonly property var optional: ["tray", "cpu", "ram", "disk", "temp", "brightness", "bluetooth", "focus", "ai"]
    readonly property bool avail: modId === "battery" ? Sys.hasBattery : modId === "brightness" ? Sys.brightAvail : modId === "temp" ? Sys.hasTemp : true
    // minimal status graphics (Settings.statusStyle): rings, bars or a capsule instead of glyph + number
    // graphics only for the load modules; in the status island everything else is a plain, evenly spaced icon
    readonly property var styledIds: tight ? ["cpu", "ram", "disk", "temp"] : ["battery", "volume", "brightness", "network", "cpu", "ram", "disk", "temp", "notifications"]
    readonly property bool iconOnly: tight && ["volume", "brightness", "network", "bluetooth", "notifications", "ai"].indexOf(modId) >= 0
    readonly property bool styled: Settings.statusStyle !== "icons" && styledIds.indexOf(modId) >= 0
    readonly property bool hiddenByStyle: Settings.statusStyle === "minimal" && ["volume", "brightness", "network_", "cpu", "ram", "disk", "temp", "bluetooth", "notifications"].indexOf(modId) >= 0
    TextMetrics { id: tm; text: m.info.t; font.family: Theme.font; font.pixelSize: Theme.fs; font.weight: Font.Medium }
    TextMetrics { id: tmT; text: Niri.windowTitle; font.family: Theme.font; font.pixelSize: Theme.fs; font.weight: Font.Medium }
    TextMetrics { id: tmC; text: Clock.timeFull; font.family: Theme.font; font.pixelSize: Theme.fs + 1; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
    TextMetrics { id: tmD; text: Clock.dateShort; font.family: Theme.font; font.pixelSize: Theme.fsSmall }
    TextMetrics { id: tmS; text: "·"; font.family: Theme.font; font.pixelSize: Theme.fsSmall }
    readonly property int wsCount: Niri.wsFor(screenObj ? screenObj.name : "").length
    // width this module needs at compaction level l (0 = hidden at that level)
    function widthAt(l) {
        if (!avail || hiddenByStyle) return 0;
        if (tight && l >= 3 && optional.indexOf(modId) >= 0) return 0;
        const pad = tight ? Theme.sp(6) : Theme.sp(12), gw = Theme.sp(16), s5 = Theme.sp(8);
        if (modId === "__gear") return l >= 4 ? 0 : Theme.sp(26);
        if (iconOnly) return l >= 4 ? 0 : Theme.sp(28);
        if (styled) return (l >= 4 && modId !== "battery") ? 0 : (tight ? Math.max(Theme.sp(22), glyphW() + Theme.sp(2)) : pad + glyphW());
        if (modId === "clock") return pad + Math.ceil(tmC.width) + (l === 0 && Settings.clockDate ? Theme.sp(7) + Math.ceil(tmD.width) + (plain ? Theme.sp(7) + Math.ceil(tmS.width) : 0) : 0);
        switch (modId) {
        case "stats": return l >= 4 ? 0 : l >= 2 ? pad + Theme.sp(Sys.hasTemp ? 27 : 16) : l === 1 ? pad + Theme.sp(83) : pad + Theme.sp(Sys.hasTemp ? 166 : 130);
        case "workspaces": return pad + (wsCount > 0 ? Theme.sp(20) + (wsCount - 1) * Theme.sp(7) + (wsCount - 1) * s5 : 0);
        case "title": return l >= 3 || Niri.windowTitle === "" ? 0 : (l === 2 ? Theme.sp(30) : pad + Theme.sp(24) + Math.min(Theme.sp(l === 0 ? 170 : 80), tmT.width));
        case "tray": return (l >= 4 || SystemTray.items.values.length === 0) ? 0 : SystemTray.items.values.length * Theme.sp(tight ? 24 : 22) + (tight ? Theme.sp(9) : pad);
        default: {
            if (l >= 4 && modId !== "battery") return 0;
            const hasG = info.g !== "", showT = info.t !== "" && (l < 3 || modId === "battery");
            const g = tight && modId === "battery" ? Theme.sp(22) : gw, sg = tight ? Theme.sp(5) : s5;
            return (tight ? Theme.sp(12) : pad) + (hasG ? g : 0) + (showT ? (hasG ? sg : 0) + Math.ceil(tm.width) : 0);
        }
        }
    }
    visible: width > 0
    height: Theme.bar
    implicitWidth: widthAt(level)
    width: implicitWidth

    function glyphW() {
        const bars = Settings.statusStyle !== "rings";
        switch (modId) {
        case "battery": return Theme.sp(27);
        case "notifications": return tight ? Theme.sp(20) : Theme.sp(10);
        case "network": return Theme.sp(20);
        case "cpu": case "ram": case "disk": case "temp": return bars ? Theme.sp(7) : Theme.sp(20);
        default: return bars ? Theme.sp(18) : Theme.sp(20);
        }
    }
    function batGlyph() { return "battery:" + (Math.max(0, Math.min(100, Sys.batteryPct)) / 100); }
    function short(s, n) { return s.length > n ? s.substring(0, n - 1) + "…" : s; }
    readonly property var info: {
        switch (modId) {
        case "clock": return { g: "", t: Clock.timeFull, c: Theme.text };
        case "media": return { g: "music", t: compact || !Media.has ? "" : short(Media.title, 26), c: Media.playing ? Theme.accent : Theme.muted };
        case "volume": return { g: Sys.volGlyph, t: Math.round(Sys.volume * 100) + "%", c: Sys.muted ? Theme.muted : Theme.text };
        case "brightness": return { g: "sun", t: Math.round(Sys.brightness * 100) + "%", c: Theme.text };
        case "network": return { g: Sys.netKind === "ethernet" ? "ethernet" : "wifi:" + (!Sys.netUp ? 0 : Sys.netKind !== "wifi" ? 3 : Sys.netSignal > 75 ? 3 : Sys.netSignal > 50 ? 2 : 1), t: compact || !Sys.netUp ? "" : short(Sys.netName, 14), c: Sys.netUp ? Theme.text : Theme.muted };
        case "bluetooth": return { g: "bluetooth", t: Sys.btDevices.length > 0 ? String(Sys.btDevices.length) : "", c: Sys.btOn ? Theme.text : Theme.muted };
        case "battery": return { g: batGlyph(), t: Sys.batteryPct + "%", c: Sys.batteryPct < 15 && !Sys.charging ? Theme.bad : Sys.charging ? Theme.good : Theme.text };
        case "cpu": return { g: "cpu", t: Sys.cpu + "%", c: Sys.cpu > 85 ? Theme.warn : Theme.text };
        case "ram": return { g: "ram", t: Sys.ram + "%", c: Sys.ram > 85 ? Theme.warn : Theme.text };
        case "disk": return { g: "disk", t: Sys.disk + "%", c: Sys.disk > 90 ? Theme.warn : Theme.text };
        case "temp": return { g: "temp", t: Sys.temp + "\u00b0", c: Sys.temp > 85 ? Theme.bad : Sys.temp > 70 ? Theme.warn : Theme.text };
        case "notifications": return { g: Notifs.dnd ? "bell-off" : "bell", t: Notifs.unread > 0 ? String(Notifs.unread) : "", c: Notifs.unread > 0 && !tight ? Theme.accent : Theme.text };
        case "focus": return { g: "hourglass", t: (Focus.running || Focus.done || Focus.remaining < Settings.focusMinutes * 60) ? Focus.text : "", c: Focus.running ? Theme.accent : Theme.text };
        case "__gear": return { g: "settings", t: "", c: Theme.muted };
        case "ai": return { g: "sparkle", t: "", c: AiService.attention ? Theme.warn : AiService.busy ? Theme.accent : Theme.muted };
        }
        return { g: "", t: "", c: Theme.text };
    }
    property real wheelAcc: 0
    function doWheel(dy) {
        switch (modId) {
        case "volume": Sys.stepVolume(dy > 0 ? 0.03 : -0.03); break;
        case "brightness": Sys.stepBrightness(dy > 0 ? 0.05 : -0.05); break;
        case "clock": Ui.calOffset += dy > 0 ? -1 : 1; break;
        case "workspaces":
            wheelAcc += dy;
            if (Math.abs(wheelAcc) >= 120) { Niri.wsStep(wheelAcc < 0 ? 1 : -1); wheelAcc = 0; }
            break;
        }
    }

    Loader {
        id: loader
        width: m.width; height: m.height
        sourceComponent: modId === "workspaces" ? wsC : modId === "stats" ? statsC : modId === "clock" ? clockC : modId === "title" ? titleC : modId === "tray" ? trayC : genericC
    }

    Component {
        id: genericC
        HoverPopout {
            popId: m.modId === "__gear" ? "settings" : m.modId; screenObj: m.screenObj; side: m.side; interactive: m.hov
            onWheel: dy => m.doWheel(dy)
            Loader { visible: m.styled; active: m.styled; anchors.centerIn: parent
                sourceComponent: StatusGlyph { modId: m.modId; sty: Settings.statusStyle === "minimal" ? "bars" : Settings.statusStyle } }
            Row {
                id: row; visible: !m.styled; anchors.centerIn: parent; spacing: Theme.sp(m.tight ? 5 : 8)
                Pulse { visible: m.modId === "ai" && (AiService.busy || AiService.attention); running: visible; tone: AiService.attention ? Theme.warn : Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                Icon { visible: m.info.g !== "" && !(m.modId === "ai" && AiService.busy); name: m.info.g; charging: m.modId === "battery" && Sys.charging; color: m.info.c; size: Theme.sp(m.tight && m.modId === "battery" ? 22 : 16); anchors.verticalCenter: parent.verticalCenter }
                Label { visible: m.info.t !== "" && (m.level < 3 || m.modId === "battery") && !m.iconOnly; text: m.info.t; color: m.info.c; anchors.verticalCenter: parent.verticalCenter
                    font.weight: Font.Medium; font.pixelSize: Theme.fs; font.features: { "tnum": 1 } }
            }
            // unread notifications: a small counted badge on the bell
            Rectangle { visible: m.iconOnly && m.modId === "notifications" && Notifs.unread > 0
                x: parent.width / 2 + Theme.sp(1); y: parent.height / 2 - Theme.sp(13)
                width: Math.max(height, bn.implicitWidth + Theme.sp(6)); height: Theme.sp(13); radius: height / 2; color: Theme.accent
                Text { id: bn; anchors.centerIn: parent; text: Notifs.unread > 9 ? "9+" : String(Notifs.unread); color: Theme.accentText; font.family: Theme.font; font.pixelSize: Theme.sp(9); font.weight: Font.Bold; textFormat: Text.PlainText } }
        }
    }
    Component {
        id: clockC
        HoverPopout {
            popId: "calendar"; screenObj: m.screenObj; side: m.side; interactive: m.hov
            onWheel: dy => m.doWheel(dy)
            Row { anchors.centerIn: parent; spacing: Theme.sp(7)
                Label { id: ct; text: Clock.timeFull; font.pixelSize: Theme.fs + 1; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter }
                // the centre island reads "16:48 · Tue 1 Dec"
                Label { visible: m.plain && m.level === 0 && Settings.clockDate; text: "·"; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter }
                Label { visible: m.level === 0 && Settings.clockDate; text: Clock.dateShort; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter } }
        }
    }
    Component {
        id: statsC
        HoverPopout {
            popId: "stats"; screenObj: m.screenObj; side: m.side; interactive: m.hov
            StatsGlance { anchors.centerIn: parent; level: m.level }
        }
    }
    Component {
        id: titleC
        HoverPopout {
            id: tpop
            popId: "title"; screenObj: m.screenObj; side: m.side; interactive: m.hov
            readonly property string iconSrc: Niri.focusedWindow ? Niri.iconFor(Niri.focusedWindow.app_id) : ""
            Image { id: ti; visible: status === Image.Ready; anchors.verticalCenter: parent.verticalCenter; x: Theme.sp(6); width: Theme.sp(18); height: width
                source: tpop.iconSrc; sourceSize.width: 36; sourceSize.height: 36; fillMode: Image.PreserveAspectFit; asynchronous: true }
            Label { visible: m.level < 2; anchors.verticalCenter: parent.verticalCenter; x: Theme.sp(6) + Theme.sp(24); width: Math.max(0, m.width - Theme.sp(6) - Theme.sp(24) - Theme.sp(6))
                text: Niri.windowTitle; color: Theme.muted; font.weight: Font.Medium; elide: Text.ElideRight }
        }
    }
    Component {
        id: wsC
        HoverPopout {
            id: wh
            popId: "workspaces"; screenObj: m.screenObj; side: m.side; interactive: m.hov
            readonly property var list: Niri.wsFor(m.screenObj ? m.screenObj.name : "")
            onWheel: dy => m.doWheel(dy)
            Row {
                id: dots; anchors.centerIn: parent; spacing: Theme.sp(5)
                Repeater { model: wh.list
                    Rectangle {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        width: modelData.is_active ? Theme.sp(20) : Theme.sp(7); height: Theme.sp(7); radius: height / 2
                        color: modelData.is_active ? Theme.accent : (Niri.winsFor(modelData.id).length > 0 ? Theme.text : Theme.muted)
                        opacity: modelData.is_active ? 1 : (Niri.winsFor(modelData.id).length > 0 ? 0.85 : 0.5)
                        Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
                        TapHandler { onTapped: Niri.focusWorkspace(modelData.idx) }
                        HoverHandler { id: dotHover; cursorShape: Qt.PointingHandCursor
                            onHoveredChanged: { if (hovered) Island.hoverWs = modelData.id; else if (Island.hoverWs === modelData.id) Island.hoverWs = -1; } }
                    } }
            }
        }
    }
    Component {
        id: trayC
        Item {
            Rectangle { visible: m.tight; anchors.right: parent.right; anchors.rightMargin: Theme.sp(3); anchors.verticalCenter: parent.verticalCenter; width: 1; height: Theme.sp(16); color: Theme.alpha(Theme.text, 0.16) }
            Row {
            spacing: m.tight ? 0 : Theme.sp(6); x: m.tight ? Theme.sp(1) : Theme.sp(6); height: parent.height
            Repeater { model: SystemTray.items
                Item {
                    id: ti
                    required property var modelData
                    width: Theme.sp(m.tight ? 24 : 16); height: Theme.bar
                    Image { anchors.centerIn: parent; width: Theme.sp(15); height: width; source: modelData.icon; sourceSize.width: 32; sourceSize.height: 32; asynchronous: true; smooth: true; opacity: th.hovered ? 1 : 0.88 }
                    QsMenuAnchor { id: ma; menu: modelData.menu; anchor.item: ti; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: { if (modelData.onlyMenu && modelData.hasMenu) ma.open(); else modelData.activate(); } }
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: if (modelData.hasMenu) ma.open() }
                    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: modelData.secondaryActivate() }
                    HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                } }
            }
        }
    }
}
