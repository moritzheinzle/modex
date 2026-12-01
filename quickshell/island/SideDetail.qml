import QtQuick
import "../core"
import "../services"
import "../components"

// The one detail view of a side island, shown in whichever side is open.
//  left : the hub (workspaces and their windows, then the cards), the calendar (clock) or the performance panel
//  right: one focused status view per icon (sound, network, battery, notifications, tray, system) or the full control center.
// Moving to another icon swaps the content in place: it slides in the direction of travel with a short cross-fade while the
// panel morphs to the size of the new view. Closed panels unload their content, so the next opening staggers in again.
Item {
    id: d
    property string side: "left"
    property string pid: ""
    property var screenObj
    property real maxW: 100000             // the panel never grows past its own half of the bar
    property real capH: 100000             // height the body may use (the hub scrolls inside)
    readonly property real footH: side === "right" && viewKey !== "" ? Theme.sp(34) : 0

    readonly property var rightMap: ({ volume: "v-sound", network: "v-net", battery: "v-power", notifications: "v-notifs", tray: "v-tray", cpu: "v-sys", ram: "v-sys", disk: "v-sys", temp: "v-sys" })
    readonly property var files: ({ "v-sound": "views/SoundView.qml", "v-net": "views/NetView.qml", "v-power": "views/PowerView.qml", "v-notifs": "views/NotifsView.qml",
        "v-tray": "views/TrayView.qml", "v-sys": "views/SysView.qml", calendar: "views/ClockView.qml", stats: "views/StatsView.qml", cc: "ControlCenter.qml", hub: "HubContent.qml" })
    readonly property var glyphs: ({ "v-sound": "volume:2", "v-net": "wifi:3", "v-power": "battery:1", "v-notifs": "bell", "v-tray": "menu", "v-sys": "cpu", cc: "grid" })
    function valid(p, sd) {
        if (sd === "left") return p === "hub" || p === "calendar" || p === "stats";
        return sd === "right" && p !== "" && (p === "settings" || Settings.right.indexOf(p) >= 0);
    }
    // which view the panel shows now
    readonly property string viewKey: {
        if (pid === "") return "";
        if (side === "left") return valid(pid, side) ? pid : "";
        const p = Island.ccPage;
        if (p.startsWith("v-")) return p;
        if (p !== "") return "cc";
        return rightMap[pid] || "cc";
    }
    // the pager: one entry per icon with a focused view, in icon order, then the control center
    readonly property var pager: {
        const out = [];
        for (const id of Settings.right) { const k = rightMap[id]; if (k && out.indexOf(k) < 0 && (k !== "v-power" || Sys.hasBattery)) out.push(k); }
        out.push("cc");
        return out;
    }
    function pagerIndex(k) { const i = pager.indexOf(k); return i < 0 ? pager.length : i; }
    function pick(k) { Island.setCcPage(k === "cc" ? "main" : k); Ui.pinned = true; }

    property string shownKey: ""
    property bool useA: true
    readonly property Loader front: useA ? ldA : ldB
    readonly property real wantW: front.width
    readonly property real wantH: front.item ? front.height + footH : 0
    implicitWidth: wantW
    implicitHeight: wantH

    onViewKeyChanged: swap()
    function swap() {
        const key = viewKey;
        if (key === "" || key === shownKey) return;
        const first = shownKey === "";
        const dir = (first || pagerIndex(key) >= pagerIndex(shownKey)) ? 1 : -1;
        const inL = first ? ldA : (useA ? ldB : ldA), outL = (inL === ldA) ? ldB : ldA;
        unload.stop();
        if (first) { Island.panelFresh = true; fresh.restart(); }
        inL.source = files[key];
        if (!first && Theme.motion) {
            xIn.target = inL; xIn.from = dir * Theme.sp(30); xIn.to = 0; opIn.target = inL; opIn.from = 0; opIn.to = 1;
            xOut.target = outL; xOut.from = 0; xOut.to = -dir * Theme.sp(30); opOut.target = outL; opOut.from = 1; opOut.to = 0;
            xIn.restart(); opIn.restart(); xOut.restart(); opOut.restart();
        } else { inL.x = 0; inL.opacity = 1; outL.opacity = 0; }
        useA = (inL === ldA);
        shownKey = key;
    }
    NumberAnimation { id: xIn; property: "x"; duration: Theme.dur * 1.4; easing.type: Easing.OutCubic }
    NumberAnimation { id: opIn; property: "opacity"; duration: Theme.dur * 1.1 }
    NumberAnimation { id: xOut; property: "x"; duration: Theme.dur * 1.4; easing.type: Easing.OutCubic }
    NumberAnimation { id: opOut; property: "opacity"; duration: Theme.dur * 0.6 }
    Timer { id: fresh; interval: 600; onTriggered: Island.panelFresh = false }
    // closed for a moment: drop the content (stops what it polls) so the next opening is a first opening again
    Timer { id: unload; interval: 500; running: d.pid === "" && d.shownKey !== ""
        onTriggered: { ldA.source = ""; ldB.source = ""; d.shownKey = ""; d.useA = true; ldA.x = 0; ldB.x = 0; }
    }

    component Pane: Loader {
        id: pane
        width: Math.min(item ? (item.implicitWidth > 0 ? item.implicitWidth : Theme.sp(340)) : 0, d.maxW); opacity: 0
        onLoaded: {
            if ("screenObj" in item) item.screenObj = d.screenObj;
            if ("capH" in item) item.capH = Qt.binding(() => d.capH - d.footH);
        }
    }
    Pane { id: ldA }
    Pane { id: ldB }

    // footer: page dots (one per focused view) and a button to the full control center
    Item {
        id: foot
        visible: d.footH > 0
        y: d.front.height; width: d.wantW; height: d.footH
        Row { id: dots; x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.sp(2)
            Repeater { model: d.pager
                Item { id: dot; required property string modelData
                    readonly property bool cur: modelData === d.viewKey
                    width: Theme.sp(26); height: Theme.sp(26)
                    Rectangle { anchors.centerIn: parent; width: dot.cur ? Theme.sp(20) : Theme.sp(7); height: Theme.sp(7); radius: height / 2
                        color: dot.cur ? Theme.accent : (dm.containsMouse ? Theme.text : Theme.muted); opacity: dot.cur ? 1 : 0.6
                        Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } } }
                    MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: d.pick(dot.modelData) }
                    Accessible.role: Accessible.Button; Accessible.name: "Page " + (dot.modelData === "cc" ? "control center" : dot.modelData.slice(2)) } } }
        Btn { visible: d.viewKey !== "cc" && d.viewKey !== ""; anchors.right: parent.right; anchors.rightMargin: Theme.s3; anchors.verticalCenter: parent.verticalCenter
            width: cl.implicitWidth + Theme.sp(34); height: Theme.sp(26); onClicked: d.pick("cc")
            Row { anchors.centerIn: parent; spacing: Theme.s1
                Icon { name: "grid"; size: Theme.sp(12); color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                Label { id: cl; text: "Control center"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter } } }
    }
}
