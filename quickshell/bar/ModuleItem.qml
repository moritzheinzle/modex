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
    readonly property bool avail: modId === "battery" ? Sys.hasBattery : modId === "brightness" ? Sys.brightAvail : true
    visible: avail
    height: Theme.bar
    implicitWidth: avail ? loader.implicitWidth : 0
    width: implicitWidth

    function batGlyph() {
        if (Sys.charging) return "";
        const p = Sys.batteryPct;
        return p > 87 ? "" : p > 62 ? "" : p > 37 ? "" : p > 12 ? "" : "";
    }
    function short(s, n) { return s.length > n ? s.substring(0, n - 1) + "…" : s; }
    readonly property var info: {
        switch (modId) {
        case "clock": return { g: "", t: Clock.timeFull, c: Theme.text };
        case "media": return { g: "", t: compact || !Media.has ? "" : short(Media.title, 26), c: Media.playing ? Theme.accent : Theme.muted };
        case "volume": return { g: Sys.volGlyph, t: Math.round(Sys.volume * 100) + "%", c: Sys.muted ? Theme.muted : Theme.text };
        case "brightness": return { g: "", t: Math.round(Sys.brightness * 100) + "%", c: Theme.text };
        case "network": return { g: Sys.netKind === "ethernet" ? "" : "", t: compact || !Sys.netUp ? "" : short(Sys.netName, 14), c: Sys.netUp ? Theme.text : Theme.muted };
        case "bluetooth": return { g: "", t: Sys.btDevices.length > 0 ? String(Sys.btDevices.length) : "", c: Sys.btOn ? Theme.text : Theme.muted };
        case "battery": return { g: batGlyph(), t: Sys.batteryPct + "%", c: Sys.batteryPct < 15 && !Sys.charging ? Theme.bad : Sys.charging ? Theme.good : Theme.text };
        case "cpu": return { g: "", t: Sys.cpu + "%", c: Sys.cpu > 85 ? Theme.warn : Theme.text };
        case "ram": return { g: "", t: Sys.ram + "%", c: Sys.ram > 85 ? Theme.warn : Theme.text };
        case "notifications": return { g: Notifs.dnd ? "" : "", t: Notifs.unread > 0 ? String(Notifs.unread) : "", c: Notifs.unread > 0 ? Theme.accent : Theme.text };
        case "focus": return { g: "", t: (Focus.running || Focus.done || Focus.remaining < Settings.focusMinutes * 60) ? Focus.text : "", c: Focus.running ? Theme.accent : Theme.text };
        case "__gear": return { g: "\uf013", t: "", c: Theme.muted };
        case "ai": return { g: "", t: "", c: AiService.attention ? Theme.warn : AiService.busy ? Theme.accent : Theme.muted };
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
        height: parent.height
        sourceComponent: modId === "workspaces" ? wsC : modId === "title" ? titleC : modId === "tray" ? trayC : genericC
    }

    Component {
        id: genericC
        HoverPopout {
            popId: m.modId === "__gear" ? "settings" : m.modId; screenObj: m.screenObj; interactive: !m.plain
            implicitWidth: row.implicitWidth + Theme.sp(m.modId === "clock" ? 8 : 6) * 2
            onWheel: dy => m.doWheel(dy)
            Row {
                id: row; anchors.centerIn: parent; spacing: Theme.sp(5)
                Pulse { visible: m.modId === "ai" && (AiService.busy || AiService.attention); running: visible; tone: AiService.attention ? Theme.warn : Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                Glyph { visible: m.info.g !== "" && !(m.modId === "ai" && AiService.busy); text: m.info.g; color: m.info.c; font.pixelSize: Theme.sp(13); anchors.verticalCenter: parent.verticalCenter }
                Label { visible: m.info.t !== ""; text: m.info.t; color: m.info.c; anchors.verticalCenter: parent.verticalCenter
                    font.weight: m.modId === "clock" ? Font.DemiBold : Font.Medium; font.pixelSize: m.modId === "clock" ? Theme.fs + 1 : Theme.fs
                    font.features: { "tnum": 1 } }
            }
        }
    }
    Component {
        id: titleC
        HoverPopout {
            id: tpop
            popId: "title"; screenObj: m.screenObj; interactive: !m.plain
            implicitWidth: Math.min(Theme.sp(240), tl.implicitWidth) + Theme.sp(14) + (ti.visible ? Theme.sp(24) : 0)
            readonly property string iconSrc: Niri.focusedWindow ? Niri.iconFor(Niri.focusedWindow.app_id) : ""
            Image { id: ti; visible: status === Image.Ready; anchors.verticalCenter: parent.verticalCenter; x: Theme.sp(6); width: Theme.sp(18); height: width
                source: tpop.iconSrc; sourceSize.width: 36; sourceSize.height: 36; fillMode: Image.PreserveAspectFit; asynchronous: true }
            Label { id: tl; anchors.verticalCenter: parent.verticalCenter; x: Theme.sp(6) + (ti.visible ? Theme.sp(24) : 0); width: Math.min(Theme.sp(240), implicitWidth)
                text: Niri.windowTitle; color: Theme.muted; font.weight: Font.Medium }
        }
    }
    Component {
        id: wsC
        HoverPopout {
            id: wh
            popId: "workspaces"; screenObj: m.screenObj; interactive: !m.plain
            readonly property var list: Niri.wsFor(m.screenObj ? m.screenObj.name : "")
            implicitWidth: dots.implicitWidth + Theme.sp(14)
            onWheel: dy => m.doWheel(dy)
            Row {
                id: dots; anchors.centerIn: parent; spacing: Theme.sp(5)
                Repeater { model: wh.list
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: modelData.is_active ? Theme.sp(20) : Theme.sp(7); height: Theme.sp(7); radius: height / 2
                        color: modelData.is_active ? Theme.accent : (Niri.winsFor(modelData.id).length > 0 ? Theme.text : Theme.muted)
                        opacity: modelData.is_active ? 1 : (Niri.winsFor(modelData.id).length > 0 ? 0.85 : 0.5)
                        Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
                        TapHandler { onTapped: Niri.focusWorkspace(modelData.idx) }
                    } }
            }
        }
    }
    Component {
        id: trayC
        Row {
            spacing: Theme.sp(6); leftPadding: Theme.sp(6); rightPadding: Theme.sp(6)
            Repeater { model: SystemTray.items
                Item {
                    id: ti
                    width: Theme.sp(16); height: Theme.bar
                    Image { anchors.centerIn: parent; width: Theme.sp(16); height: width; source: modelData.icon; sourceSize.width: 32; asynchronous: true }
                    QsMenuAnchor { id: ma; menu: modelData.menu; anchor.item: ti; anchor.edges: Edges.Bottom | Edges.Left; anchor.gravity: Edges.Bottom | Edges.Right }
                    TapHandler { acceptedButtons: Qt.LeftButton; onTapped: { if (modelData.onlyMenu && modelData.hasMenu) ma.open(); else modelData.activate(); } }
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: if (modelData.hasMenu) ma.open() }
                    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: modelData.secondaryActivate() }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                } }
        }
    }
}
