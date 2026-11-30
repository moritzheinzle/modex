pragma Singleton
import QtQuick
import Quickshell
import "../services"

// Shared transient UI state: which popout is open, pins, keyboard grab.
// The island itself is decided in Island.qml.
Singleton {
    id: root

    property string openId: ""        // "hub", "settings", module id ...
    property string openScreen: ""
    property real anchorX: 0
    property string openSide: "centre"   // which island hosts the open detail: left | right | centre
    property bool pinned: false
    property string overScreen: ""    // output whose open side island the pointer is still on
    property int calOffset: 0         // months shown by calendar (wheel on clock)

    // A text entry asked for the keyboard. The grab is tied to the exact surface and island state it
    // was taken in: when any of that changes the grab is gone, so it can never follow the pointer.
    property bool grabbed: false
    property string grabKey: ""
    readonly property bool kbd: grabbed && grabKey === Island.ownerKey
    onKbdChanged: if (!kbd) grabbed = false
    function grab() { grabKey = Island.ownerKey; grabbed = true; }
    function release() { grabbed = false; }

    readonly property bool needsCatcher: pinned || kbd || Island.userState !== ""

    function hover(id, screenName, x, side) {
        if (Island.userState !== "") return;   // a user-opened island owns the pointer
        closeTimer.stop();
        if (openId !== id || openScreen !== screenName) { calOffset = 0; pinned = false; grabbed = false; }
        openId = id; openScreen = screenName; openSide = side || "centre";
        if (x !== undefined) anchorX = x;
    }
    // number of active drags (sliders, dragged tiles). While one runs the pointer may leave the surface
    // and the panel must stay; when the last one ends the normal 250 ms leave timer starts if needed.
    property int dragging: 0
    function dragStart() { dragging++; closeTimer.stop(); }
    function dragEnd() { dragging = Math.max(0, dragging - 1); if (dragging === 0 && overScreen === "" && !pinned && !kbd && openId !== "") closeTimer.restart(); }
    function leave() { if (!pinned && !kbd && dragging === 0) closeTimer.restart(); }
    function keep() { closeTimer.stop(); }
    function toggle(id, screenName, x, side) {
        if (pinned && openId === id && openScreen === screenName) { dismiss(); return; }
        hover(id, screenName, x, side);
        pinned = true;
    }
    function pin(id, screenName, x, side) {
        if (Island.userState !== "") Island.userState = "";
        closeTimer.stop();
        if (openId !== id || openScreen !== screenName) { calOffset = 0; grabbed = false; }
        openId = id; openScreen = screenName; openSide = side || "centre"; anchorX = x === undefined ? anchorX : x; pinned = true;
    }
    function closePanels() { closeTimer.stop(); openId = ""; pinned = false; grabbed = false; calOffset = 0; }
    function dismiss() { closePanels(); Island.reset(); }
    function isOpen(id, screenName) { return openId === id && openScreen === screenName; }

    Timer {
        id: closeTimer
        interval: 250
        // leaving a bar icon for the panel below it in the same island is not leaving the island
        onTriggered: if (!root.pinned && !root.kbd && root.dragging === 0 && !(root.overScreen !== "" && root.overScreen === root.openScreen && root.openSide !== "centre")) { root.openId = ""; root.calOffset = 0; }
    }
}
