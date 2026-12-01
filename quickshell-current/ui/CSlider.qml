import QtQuick
import "../core"
import "."

// Thin flat slider with an icon box on the left. Dragging tells the output (field.dragging) so the panel stays open.
Item {
    id: s
    property string icon: ""
    property real value: 0
    property var field: null
    property color tone: Pal.accent
    signal moved(real v)
    implicitHeight: 34
    implicitWidth: 200
    readonly property real tx: icon !== "" ? 36 : 4
    readonly property real tw: width - tx - 8
    Icon { x: 8; y: Math.round((s.height - size) / 2); size: 18; name: s.icon; color: Pal.text; visible: s.icon !== "" }
    Rectangle { id: track; x: s.tx; y: Math.round(s.height / 2 - 2); width: s.tw; height: 4; radius: 2; color: Pal.chipHover
        Rectangle { width: Math.max(4, track.width * Math.max(0, Math.min(1, s.value))); height: 4; radius: 2; color: s.tone } }
    Rectangle { x: track.x + track.width * Math.max(0, Math.min(1, s.value)) - 7; y: Math.round(s.height / 2 - 7); width: 14; height: 14; radius: 7; color: Pal.text
        scale: dh.active ? 1.15 : 1; Behavior on scale { enabled: Cfg.motion; NumberAnimation { duration: 120 } } }
    function pick(px) { s.moved(Math.max(0, Math.min(1, (px - s.tx) / s.tw))); }
    MouseArea { id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        onPressed: m => s.pick(m.x)
        onPositionChanged: m => { if (pressed) s.pick(m.x); } }
    DragHandler { id: dh; target: null; onActiveChanged: if (s.field) { if (active) s.field.dragging++; else s.field.dragging = Math.max(0, s.field.dragging - 1); } }
}
