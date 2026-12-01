import QtQuick
import "../core"
import "."

// Thin flat slider with an icon box on the left. Dragging tells the output (field.dragging) so the panel stays open.
Item {
    id: s
    property string icon: ""
    property bool iconClickable: false
    property real value: 0
    property var field: null
    property color tone: Pal.accent
    property color iconColor: Pal.text
    signal moved(real v)
    signal iconClicked()
    signal dragStarted()
    signal dragEnded()
    implicitHeight: 34
    implicitWidth: 200
    readonly property real v: (typeof value === "number" && isFinite(value)) ? Math.max(0, Math.min(1, value)) : 0
    readonly property real tx: icon !== "" ? 36 : 4
    readonly property real tw: Math.max(1, width - tx - 8)
    property bool _held: false
    function setHeld(on) {
        if (on === _held) return;
        _held = on;
        if (s.field) {
            if (on) s.field.dragging++;
            else s.field.dragging = Math.max(0, s.field.dragging - 1);
        }
        if (on) s.dragStarted(); else s.dragEnded();
    }
    Component.onDestruction: setHeld(false)
    Item {
        x: 2; y: 2; width: 30; height: s.height - 4; visible: s.icon !== ""
        Rectangle { anchors.fill: parent; radius: 8; color: Pal.chip; visible: s.iconClickable && icMa.containsMouse }
        Icon { anchors.centerIn: parent; size: 18; name: s.icon; color: s.iconColor }
        MouseArea { id: icMa; anchors.fill: parent; enabled: s.iconClickable; hoverEnabled: s.iconClickable
            cursorShape: s.iconClickable ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: s.iconClicked() }
    }
    Rectangle { id: track; x: s.tx; y: Math.round(s.height / 2 - 2); width: s.tw; height: 4; radius: 2; color: Pal.chipHover
        Rectangle { width: Math.max(4, track.width * s.v); height: 4; radius: 2; color: s.tone } }
    Rectangle { x: track.x + track.width * s.v - 7; y: Math.round(s.height / 2 - 7); width: 14; height: 14; radius: 7; color: Pal.text
        scale: ma.pressed ? 1.15 : 1; Behavior on scale { enabled: Cfg.motion; NumberAnimation { duration: 120 } } }
    function pick(px) { if (s.tw <= 1) return; s.moved(Math.max(0, Math.min(1, (px - s.tx) / s.tw))); }
    MouseArea {
        id: ma
        x: s.iconClickable && s.icon !== "" ? s.tx - 4 : 0
        width: parent.width - x; height: parent.height
        cursorShape: Qt.PointingHandCursor
        onPressed: m => { s.setHeld(true); s.pick(x + m.x); }
        onPositionChanged: m => { if (pressed) s.pick(x + m.x); }
        onReleased: s.setHeld(false)
        onCanceled: s.setHeld(false)
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            if (Math.abs(e.angleDelta.y) < 1) return;
            s.moved(Math.max(0, Math.min(1, s.v + (e.angleDelta.y > 0 ? 0.05 : -0.05))));
        }
    }
}
