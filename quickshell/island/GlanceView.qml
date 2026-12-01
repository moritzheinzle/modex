import QtQuick
import "../core"
import "../services"
import "../components"

// The resting island's middle: one glance (core/Glance.qml), or the assistant's thread, breathing now and then.
// A new kind cross-fades; a text that only counts down changes in place.
Item {
    id: v
    readonly property var want: Glance.now_
    property var shown: ({ kind: "", icon: "", text: "" })
    readonly property bool line: shown.kind === ""
    implicitWidth: line ? Theme.sp(56) : Math.min(Theme.sp(230), Math.ceil(tm.advanceWidth) + Theme.sp(24))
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
        Row { visible: !v.line; anchors.centerIn: parent; spacing: Theme.sp(8)
            Icon { anchors.verticalCenter: parent.verticalCenter; name: v.shown.icon === "weather" ? "sun" : (v.shown.icon || "info"); size: Theme.sp(14); color: Theme.accent }
            Label { id: lbl; anchors.verticalCenter: parent.verticalCenter; text: v.shown.text; textFormat: Text.PlainText; font.weight: Font.Medium; elide: Text.ElideRight
                width: Math.max(0, Math.min(Math.ceil(tm.advanceWidth) + 1, v.width - Theme.sp(22))) } }
        AiThread { id: th; visible: v.line; anchors.centerIn: parent; amp: Theme.sp(4); maxLen: Theme.sp(48); readyLen: Theme.sp(34); lenMin: Theme.sp(34); lenMax: Theme.sp(48); pluckOn: false; state: "ready" }
    }
    // one slow breath every few seconds, so an idle desktop is not redrawn all the time
    SequentialAnimation { id: breath
        ParallelAnimation { NumberAnimation { target: th; property: "readyLen"; to: Theme.sp(48); duration: 1500; easing.type: Easing.InOutSine }
            NumberAnimation { target: th; property: "opacity"; from: 0.7; to: 1; duration: 1500; easing.type: Easing.InOutSine } }
        ParallelAnimation { NumberAnimation { target: th; property: "readyLen"; to: Theme.sp(34); duration: 1900; easing.type: Easing.InOutSine }
            NumberAnimation { target: th; property: "opacity"; to: 0.7; duration: 1900; easing.type: Easing.InOutSine } } }
    Timer { interval: 9000; repeat: true; triggeredOnStart: true; running: v.line && v.visible && Theme.motion; onTriggered: breath.restart() }
}
