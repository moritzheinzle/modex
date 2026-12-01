import QtQuick
import "../core"
import "../services"
import "../components"

// Minimal status graphics for the bar: rings, bars or a capsule instead of glyph + number.
// Values animate only when they change; nothing moves at rest.
Item {
    id: g
    required property string modId
    required property string sty          // rings | bars | minimal
    readonly property bool bars: sty === "bars"
    readonly property bool arcs: modId === "network"
    readonly property real wifiLevel: !Sys.netUp ? 0 : (Sys.netKind !== "wifi" ? 3 : (Sys.netSignal > 75 ? 3 : Sys.netSignal > 50 ? 2 : 1))
    readonly property real val: {
        switch (modId) {
        case "battery": return Sys.batteryPct / 100;
        case "volume": return Sys.muted ? 0 : Sys.volume;
        case "brightness": return Sys.brightness;
        case "cpu": return Sys.cpu / 100;
        case "ram": return Sys.ram / 100;
        case "disk": return Sys.disk / 100;
        case "temp": return Math.max(0, Math.min(1, (Sys.temp - 30) / 70));
        }
        return 0;
    }
    readonly property color tone: {
        switch (modId) {
        case "battery": return Sys.charging ? Theme.good : (Sys.batteryPct < 15 ? Theme.bad : Sys.batteryPct < 30 ? Theme.warn : Theme.text);
        case "cpu": return Sys.cpu > 85 ? Theme.warn : Theme.accent;
        case "ram": return Sys.ram > 85 ? Theme.warn : Theme.accent;
        case "disk": return Sys.disk > 90 ? Theme.warn : Theme.accent;
        case "temp": return Sys.temp > 85 ? Theme.bad : Sys.temp > 70 ? Theme.warn : Theme.accent;
        case "volume": return Sys.muted ? Theme.muted : Theme.accent;
        case "brightness": return Theme.warn;
        }
        return Theme.text;
    }
    readonly property string glyph: modId === "volume" ? Sys.volGlyph : modId === "brightness" ? "sun" : modId === "cpu" ? "cpu" : modId === "ram" ? "ram" : ""
    readonly property bool capsule: modId === "battery"
    readonly property bool dot: modId === "notifications"
    readonly property real u: Theme.sp(1)
    implicitHeight: Theme.sp(20)
    implicitWidth: capsule ? Theme.sp(27) : dot ? Theme.sp(10) : arcs ? Theme.sp(20) : bars ? (modId === "cpu" || modId === "ram" || modId === "disk" || modId === "temp" ? Theme.sp(7) : Theme.sp(18)) : Theme.sp(20)

    // ---- battery: real geometry (the charge is the fill), bolt over it while charging; rings get a ring with a bolt
    Icon { visible: g.capsule && g.sty !== "rings"; anchors.centerIn: parent; name: "battery"; level: g.val; charging: Sys.charging; size: Theme.sp(24); color: g.tone }
    Ring { visible: g.capsule && g.sty === "rings"; anchors.centerIn: parent; width: Theme.sp(20); height: width; thickness: Theme.sp(2.6); value: g.val; color: g.tone
        Icon { anchors.centerIn: parent; visible: Sys.charging; name: "bolt"; size: Theme.sp(12); color: Theme.good } }

    // ---- value rings (volume, brightness, cpu, ram)
    Ring { visible: g.sty === "rings" && !g.capsule && !g.arcs && !g.dot; anchors.centerIn: parent; width: Theme.sp(20); height: width; thickness: Theme.sp(2.6); value: g.val; color: g.tone
        Icon { anchors.centerIn: parent; name: g.glyph; size: Theme.sp(10); color: g.tone === Theme.accent ? Theme.text : g.tone } }

    // ---- vertical level bars (volume, brightness)
    Row { visible: g.bars && !g.capsule && !g.arcs && !g.dot && g.modId !== "cpu" && g.modId !== "ram" && g.modId !== "disk" && g.modId !== "temp"; anchors.centerIn: parent; spacing: Theme.sp(2); height: Theme.sp(15)
        Repeater { model: 4
            Rectangle { required property int index; width: Theme.sp(3); height: Theme.sp(5 + index * 3.2); radius: width / 2; anchors.bottom: parent.bottom
                color: g.val > index / 4 + 0.001 ? g.tone : Theme.chipHover
                Behavior on color { enabled: Theme.motion; ColorAnimation { duration: 200 } } } } }
    // ---- single vertical capsule (cpu, ram)
    Rectangle { visible: g.bars && (g.modId === "cpu" || g.modId === "ram" || g.modId === "disk" || g.modId === "temp"); anchors.centerIn: parent; width: Theme.sp(5); height: Theme.sp(16); radius: width / 2; color: Theme.chipHover; clip: true
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(width, parent.height * g.val); radius: width / 2; color: g.tone
            Behavior on height { enabled: Theme.motion; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } } }

    // ---- Wi-Fi: three arcs above a dot, the signal is the number of lit arcs
    Icon { visible: g.arcs; anchors.centerIn: parent; name: "wifi"; level: g.wifiLevel; size: Theme.sp(20); color: Sys.netUp ? Theme.text : Theme.muted }

    // ---- notifications as a dot
    Rectangle { visible: g.dot; anchors.centerIn: parent; width: Theme.sp(8); height: width; radius: width / 2
        color: Notifs.unread > 0 ? Theme.accent : "transparent"; border.width: Notifs.unread > 0 ? 0 : 1.5; border.color: Notifs.dnd ? Theme.warn : Theme.muted
        scale: Notifs.unread > 0 ? 1 : 0.9 }
}
