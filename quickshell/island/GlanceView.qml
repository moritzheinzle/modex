import QtQuick
import "../core"
import "../services"
import "../components"

// One glance (core/Glance.qml) in the resting island; nothing when there is nothing to say.
// A new kind cross-fades; a text that only counts down changes in place.
Item {
    id: v
    readonly property var want: Glance.now_
    property var shown: ({ kind: "", icon: "", text: "" })
    readonly property bool empty: shown.kind === ""
    implicitWidth: empty ? 0 : Math.min(Theme.sp(230), Math.ceil(tm.advanceWidth) + Theme.sp(24))
    implicitHeight: Theme.sp(24)
    onWantChanged: {
        if (want.kind === shown.kind || !Theme.motion) { swap.stop(); body.opacity = 1; shown = want; }
        else swap.restart();
    }
    Component.onCompleted: shown = want
    SequentialAnimation { id: swap
        NumberAnimation { target: body; property: "opacity"; to: 0; duration: 160; easing.type: Easing.InCubic }
        ScriptAction { script: v.shown = v.want }
        NumberAnimation { target: body; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic } }
    TextMetrics { id: tm; font: lbl.font; text: lbl.text }
    Item { id: body; anchors.fill: parent; clip: true
        Row { visible: !v.empty; anchors.centerIn: parent; spacing: Theme.sp(8)
            Icon { anchors.verticalCenter: parent.verticalCenter; name: v.shown.icon === "weather" ? "sun" : (v.shown.icon || "info"); size: Theme.sp(14); color: Theme.accent }
            Label { id: lbl; anchors.verticalCenter: parent.verticalCenter; text: v.shown.text; textFormat: Text.PlainText; font.weight: Font.Medium; elide: Text.ElideRight
                width: Math.max(0, Math.min(Math.ceil(tm.advanceWidth) + 1, v.width - Theme.sp(22))) } }
    }
}
