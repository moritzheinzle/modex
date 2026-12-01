import QtQuick
import "../core"
import "../services"
import "../components"
import "../shared/ui"

// What happened by itself (network, Bluetooth, power, theme, focus): a small liquid drop that flows down out of the status
// island and back into it. One spring `p` moves the drop and thins the neck; hovering keeps it, a click opens the view.
Item {
    id: d
    property rect source: Qt.rect(0, 0, 0, 0)     // the status island, window coordinates
    property bool allowed: true
    property string scrName: ""
    readonly property var it: Island.notice
    property var last: ({ kind: "", icon: "", text: "", sub: "", value: -1 })
    onItChanged: if (it) last = it
    readonly property bool want: allowed && it !== null && it.screen === scrName && source.width > 1
    property real p: want ? 1 : 0
    Behavior on p { enabled: Theme.motion; SpringAnimation { spring: 2.8; damping: 0.34; epsilon: 0.001 } }
    readonly property bool shown: p > 0.01 && source.width > 1
    readonly property real fullW: Math.min(Theme.sp(340), Math.max(Theme.sp(170), row.implicitWidth + Theme.sp(30)))
    readonly property real fullH: Theme.sp(44)
    readonly property real q: Math.max(0, p)
    readonly property real w: Theme.sp(56) + (fullW - Theme.sp(56)) * q
    readonly property real h: Theme.sp(24) + (fullH - Theme.sp(24)) * q
    readonly property real cx: source.x + source.width - Theme.sp(6) - fullW / 2
    readonly property rect drop: Qt.rect(cx - w / 2, source.y + source.height - h + (h + Theme.sp(8)) * q, w, h)
    readonly property Item box: boxItem
    readonly property int boxRadius: Math.floor(Math.min(shape.radius, boxItem.height / 2))
    readonly property real lowY: shown ? source.y + source.height + Theme.sp(8) + fullH : 0
    onShownChanged: if (!shown) Island.noticeHeld = false
    Item { id: boxItem; x: d.drop.x; y: d.drop.y; width: d.shown ? d.drop.width : 0; height: d.shown ? d.drop.height : 0 }
    SplitShape { id: shape; anchors.fill: parent; shown: d.shown; cut: true; tint: Theme.panel
        boxes: [Qt.vector4d(d.source.x, d.source.y, d.source.width, d.source.height), Qt.vector4d(d.drop.x, d.drop.y, d.drop.width, d.drop.height)]
        blend: Theme.sp(34) * Math.max(0, 1 - Math.pow(Math.min(1, d.q), 4)) }
    Item {
        x: d.drop.x; y: d.drop.y; width: d.drop.width; height: d.drop.height; visible: d.shown
        Row { id: row; anchors.centerIn: parent; spacing: Theme.sp(10)
            scale: Math.min(1, d.q); opacity: Math.max(0, Math.min(1, (d.q - 0.55) / 0.4))
            Icon { anchors.verticalCenter: parent.verticalCenter; size: Theme.sp(18); color: d.last.kind === "power" && d.last.value >= 0 && d.last.value < 0.16 ? Theme.bad : Theme.accent
                name: ({ theme: "palette", focus: "clock", power: "battery:" + Math.max(0, d.last.value), network: "wifi:3", bluetooth: "bluetooth" })[d.last.kind] || "info" }
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp(3)
                Label { id: main; text: d.last.kind === "theme" ? "Theme  " + d.last.text : d.last.text; font.weight: Font.DemiBold; width: Math.min(implicitWidth, Theme.sp(250)) }
                Label { visible: d.last.sub !== ""; text: d.last.sub; color: Theme.muted; font.pixelSize: Theme.fsSmall; width: Math.min(implicitWidth, Theme.sp(250)) }
                Bar { visible: d.last.value >= 0; width: Math.max(Theme.sp(90), main.width); height: Theme.sp(6); value: d.last.value; ink: Theme.text; animate: Theme.motion
                    fill: d.last.value < 0.16 ? Theme.bad : Theme.good } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: Island.noticeHeld = hovered }
        TapHandler { onTapped: {
            const id = ({ network: "network", bluetooth: "bluetooth", power: "battery" })[d.last.kind];
            Island.notice = null;
            if (id && Settings.right.indexOf(id) >= 0) Ui.pin(id, d.scrName, 0, "right");
        } }
    }
}
