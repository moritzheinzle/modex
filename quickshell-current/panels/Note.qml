import QtQuick
import "../core"
import "../services"
import "../ui"

// A notification, reached by a wave from the edge. Hover pauses (the field watches it), swipe sideways dismisses,
// actions are real buttons, floods are counted ("+N").
Item {
    id: p
    property var field; property var slot; property int idx
    readonly property var n: Notifs.head
    readonly property int more: Notifs.waiting + Notifs.dropped
    Item { id: body; anchors.fill: parent; opacity: 1 - Math.min(1, Math.abs(tx) / 160); property real tx: 0; x: tx
        Behavior on tx { enabled: !dh.active && Cfg.motion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        CText { x: 18; y: 12; text: p.n ? (p.n.app !== "" ? p.n.app : "Notification") + "  " + p.n.time : ""; px: 11; color: Pal.muted; bold: true; maxW: parent.width - 100 }
        CText { x: parent.width - width - 18; y: 12; visible: p.more > 0; text: "+" + p.more; px: 12; color: Pal.accent; bold: true }
        CText { x: 18; y: 34; text: p.n ? p.n.summary : ""; bold: true; px: 14; maxW: parent.width - 36 }
        CText { x: 18; y: 56; text: p.n ? p.n.body.replace(/\n/g, " ") : ""; px: 13; color: Pal.muted; maxW: parent.width - 36 }
        Row { x: 18; y: parent.height - 38; spacing: 6; visible: p.n && p.n.actions.length > 0
            Repeater { model: p.n ? p.n.actions : []
                Item { id: ab; required property var modelData; width: at.width + 22; height: 28
                    Rectangle { anchors.fill: parent; radius: 14; color: am.containsMouse ? Pal.chipHover : Pal.chip }
                    CText { id: at; x: 11; y: 4; boxH: 20; text: ab.modelData.text; px: 12; maxW: 120 }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Notifs.invoke(p.n.id, ab.modelData.id); Notifs.next(); } } } } }
        Item { x: parent.width - 34; y: 8; width: 26; height: 26; visible: hov.hovered
            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: Pal.muted }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.next() } }
    }
    HoverHandler { id: hov }
    DragHandler { id: dh; target: null; xAxis.enabled: true; yAxis.enabled: false
        onTranslationChanged: body.tx = translation.x
        onActiveChanged: { if (!active) { if (Math.abs(body.tx) > 110) Notifs.next(); body.tx = 0; } } }
}
