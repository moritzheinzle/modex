import QtQuick
import "../core"
import "../services"
import "../components"

// Detail view of the hovered bar module inside a side island. Moving to another module swaps the
// content in place with a directional cross-fade; the content is created once at its own size.
Item {
    id: d
    property string side: "left"
    property string pid: ""
    property var screenObj
    property var order: []                 // module ids in row order, for the swap direction
    readonly property var views: ({ workspaces: "../panels/WorkspacesView.qml", title: "../panels/TitleView.qml", clock: "../panels/CalendarView.qml",
        media: "../panels/MediaView.qml", cpu: "../panels/SystemView.qml", ram: "../panels/SystemView.qml", disk: "../panels/SystemView.qml", temp: "../panels/SystemView.qml", ai: "../panels/AskView.qml" })
    readonly property var widths: ({ workspaces: 320, title: 280, clock: 290, media: 310, cpu: 270, ram: 270, disk: 270, temp: 270, ai: 380 })
    function valid(p, sd) { return sd === "right" ? (p !== "" && p !== "settings" && p !== "tray" && Settings.right.indexOf(p) >= 0) : views[p] !== undefined; }
    function viewFor(p) { return side === "right" ? "ControlCenter.qml" : views[p]; }
    property string shown: ""
    property string shownSrc: ""
    property bool useA: true
    readonly property Loader front: useA ? ldA : ldB
    readonly property real wantW: side === "right" ? (Island.twoCol(screenObj) && Island.ccPage === "" ? Theme.sp(784) : Theme.sp(392)) : Theme.sp(widths[shown] || 280)
    readonly property real wantH: front.item ? front.height : 0
    implicitWidth: wantW
    implicitHeight: wantH

    onPidChanged: {
        if (pid === "" || !valid(pid, side) || pid === shown) return;
        if (shown !== "" && viewFor(pid) === shownSrc) { shown = pid; return; }   // same view: only the highlight moves
        const oldI = order.indexOf(shown), newI = order.indexOf(pid);
        const dir = (oldI < 0 || newI < 0 || newI >= oldI) ? 1 : -1;
        const inL = shown === "" ? ldA : (useA ? ldB : ldA), outL = (inL === ldA) ? ldB : ldA;
        inL.source = viewFor(pid);
        if (shown !== "" && Theme.motion) {
            xIn.target = inL; xIn.from = dir * Theme.sp(26); xIn.to = 0; opIn.target = inL; opIn.from = 0; opIn.to = 1;
            xOut.target = outL; xOut.from = 0; xOut.to = -dir * Theme.sp(26); opOut.target = outL; opOut.from = 1; opOut.to = 0;
            xIn.restart(); opIn.restart(); xOut.restart(); opOut.restart();
        } else { inL.x = 0; inL.opacity = 1; outL.opacity = 0; }
        useA = (inL === ldA);
        shown = pid; shownSrc = viewFor(pid);
    }
    NumberAnimation { id: xIn; property: "x"; duration: Theme.dur * 1.3; easing.type: Easing.OutCubic }
    NumberAnimation { id: opIn; property: "opacity"; duration: Theme.dur * 1.1 }
    NumberAnimation { id: xOut; property: "x"; duration: Theme.dur * 1.3; easing.type: Easing.OutCubic }
    NumberAnimation { id: opOut; property: "opacity"; duration: Theme.dur * 0.6 }
    component Pane: Loader {
        width: d.wantW; opacity: 0
        onLoaded: if (item && "screenObj" in item) item.screenObj = d.screenObj
    }
    Pane { id: ldA }
    Pane { id: ldB }
}
