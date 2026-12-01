import QtQuick
import "../core"
import "../components"

// Volume, brightness, mic, charging, connectivity, workspace and theme feedback.
Item {
    id: c
    readonly property var it: Island.osdItem
    readonly property bool valued: it !== null && it.value >= 0
    readonly property string kind: it ? it.kind : ""
    property var last: ({ kind: "", icon: "", text: "", sub: "", value: -1 })
    onItChanged: if (it) last = it
    readonly property var shown: it ? it : last
    function iconFor(k) { return ({ theme: "palette", workspace: "app", focus: "clock", custom: "info", mic: "mic", volume: "volume:2", brightness: "sun", power: "battery:1", network: "wifi:3", bluetooth: "bluetooth" })[k] || "info"; }
    function label() {
        const s = shown;
        if (s.kind === "workspace") return "Workspace " + s.text;
        if (s.kind === "theme") return "Theme  " + s.text;
        return s.text;
    }
    implicitHeight: Theme.sp(valued ? 42 : 38)
    implicitWidth: valued ? Theme.sp(310) : Math.max(Theme.sp(150), plain.implicitWidth + Theme.sp(44))
    // valued: icon, thick bar, number
    Row { id: vrow; visible: c.valued; anchors.fill: parent; anchors.leftMargin: Theme.sp(16); anchors.rightMargin: Theme.sp(16); spacing: Theme.sp(12)
        Item { width: Theme.sp(24); height: Theme.sp(24); anchors.verticalCenter: parent.verticalCenter
            Icon { anchors.centerIn: parent; name: c.shown.icon !== "" ? c.shown.icon : c.iconFor(c.shown.kind); size: Theme.sp(20); check: "box" } }
        Rectangle { id: track; anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.sp(24) - Theme.sp(40) - parent.spacing * 2; height: Theme.sp(10); radius: height / 2; color: Theme.chipHover
            Rectangle { height: parent.height; radius: height / 2; width: Math.max(height, parent.width * Math.min(1, Math.max(0, c.shown.value))); color: c.shown.text === "Muted" ? Theme.muted : (c.shown.kind === "power" && c.shown.value < 0.16 ? Theme.bad : Theme.accent)
                Behavior on width { enabled: Theme.motion; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } } } }
        Label { anchors.verticalCenter: parent.verticalCenter; width: Theme.sp(40); horizontalAlignment: Text.AlignRight; text: Math.round(Math.max(0, c.shown.value) * 100); font.weight: Font.DemiBold; font.pixelSize: Theme.fs + 1; font.features: { "tnum": 1 } }
    }
    // text only
    Row { id: plain; visible: !c.valued; anchors.centerIn: parent; spacing: Theme.sp(10)
        Icon { anchors.verticalCenter: parent.verticalCenter; name: c.shown.icon !== "" ? c.shown.icon : c.iconFor(c.shown.kind); color: Theme.accent; size: Theme.sp(20)}
        Label { anchors.verticalCenter: parent.verticalCenter; text: c.label(); font.weight: Font.DemiBold; elide: Text.ElideNone }
        Label { visible: c.shown.sub !== ""; anchors.verticalCenter: parent.verticalCenter; text: c.shown.sub; color: Theme.muted; elide: Text.ElideNone }
    }
}
