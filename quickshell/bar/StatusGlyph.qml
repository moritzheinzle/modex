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
    readonly property string glyph: modId === "volume" ? Sys.volGlyph : modId === "brightness" ? "" : modId === "cpu" ? "" : modId === "ram" ? "" : ""
    readonly property bool capsule: modId === "battery"
    readonly property bool dot: modId === "notifications"
    readonly property real u: Theme.sp(1)
    implicitHeight: Theme.sp(20)
    implicitWidth: capsule ? Theme.sp(27) : dot ? Theme.sp(10) : arcs ? Theme.sp(20) : bars ? (modId === "cpu" || modId === "ram" || modId === "disk" || modId === "temp" ? Theme.sp(7) : Theme.sp(18)) : Theme.sp(20)

    // ---- battery capsule (bars, minimal) or ring with a bolt (rings)
    Item {
        visible: g.capsule && g.sty !== "rings"
        anchors.centerIn: parent; width: Theme.sp(25); height: Theme.sp(12)
        Rectangle { id: shell; width: Theme.sp(22); height: parent.height; radius: height / 3.2; color: "transparent"; border.width: 1; border.color: Theme.muted
            Rectangle { x: Theme.sp(2); y: Theme.sp(2); height: parent.height - Theme.sp(4); radius: Math.max(1, height / 3.5); color: g.tone
                width: Math.max(height, (shell.width - Theme.sp(4)) * g.val)
                Behavior on width { enabled: Theme.motion; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }
            Glyph { visible: Sys.charging; anchors.centerIn: parent; text: ""; font.pixelSize: Theme.sp(9); color: Theme.accentText } }
        Rectangle { x: Theme.sp(22) + 1; anchors.verticalCenter: parent.verticalCenter; width: Theme.sp(2); height: Theme.sp(5); radius: 1; color: Theme.muted }
    }
    Ring { visible: g.capsule && g.sty === "rings"; anchors.centerIn: parent; width: Theme.sp(21); height: width; thickness: Theme.sp(2.6); value: g.val; color: g.tone
        Glyph { anchors.centerIn: parent; visible: Sys.charging; text: ""; font.pixelSize: Theme.sp(9); color: Theme.good } }

    // ---- value rings (volume, brightness, cpu, ram)
    Ring { visible: g.sty === "rings" && !g.capsule && !g.arcs && !g.dot; anchors.centerIn: parent; width: Theme.sp(21); height: width; thickness: Theme.sp(2.6); value: g.val; color: g.tone
        Glyph { anchors.centerIn: parent; text: g.glyph; font.pixelSize: Theme.sp(8); color: g.tone === Theme.accent ? Theme.text : g.tone } }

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

    // ---- Wi-Fi as three arc segments around a dot
    Item { visible: g.arcs; anchors.centerIn: parent; width: Theme.sp(20); height: Theme.sp(16)
        Item { id: fan; x: 0; y: 0; width: parent.width; height: parent.height
            Repeater { model: 3
                Ring { required property int index
                    readonly property real d: Theme.sp(8 + index * 8)
                    width: d; height: d; x: (fan.width - d) / 2; y: fan.height - Theme.sp(2) - d / 2; thickness: Theme.sp(2.1)
                    startAngle: -135; sweep: 90; value: g.wifiLevel > index ? 1 : 0; color: Theme.text; track: Theme.chipHover; animate: false
                    opacity: Sys.netUp ? 1 : 0.5 } }
            Rectangle { width: Theme.sp(3.4); height: width; radius: width / 2; x: (fan.width - width) / 2; y: fan.height - Theme.sp(2) - height / 2; color: Sys.netUp ? Theme.text : Theme.muted } } }

    // ---- notifications as a dot
    Rectangle { visible: g.dot; anchors.centerIn: parent; width: Theme.sp(8); height: width; radius: width / 2
        color: Notifs.unread > 0 ? Theme.accent : "transparent"; border.width: Notifs.unread > 0 ? 0 : 1.5; border.color: Notifs.dnd ? Theme.warn : Theme.muted
        scale: Notifs.unread > 0 ? 1 : 0.9 }
}
