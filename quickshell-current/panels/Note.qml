import QtQuick
import "../core"
import "../services"
import "../ui"

// A notification, reached by a wave from the edge. Hover pauses (the field watches it), swipe sideways dismisses,
// actions are real buttons, floods are counted ("+N").
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0
    readonly property var n: Notifs.head
    readonly property int more: Notifs.waiting + Notifs.dropped
    readonly property bool hasActions: !!(n && Array.isArray(n.actions) && n.actions.length > 0)

    Item {
        id: body; anchors.fill: parent
        opacity: 1 - Math.min(1, Math.abs(tx) / 160)
        property real tx: 0; x: tx
        Behavior on tx { enabled: !dh.active && Cfg.motion; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        // Top metadata row: app + time, +N flood badge, and dismiss button (never overlapping)
        Rectangle { visible: !!(p.n && p.n.urgent); x: 16; y: 12; width: 6; height: 6; radius: 3; color: Pal.bad }
        CText {
            x: (p.n && p.n.urgent) ? 28 : 16; y: 6; boxH: 18
            text: p.n ? ((p.n.app !== "" ? p.n.app : "Notification") + (p.n.time ? "  ·  " + p.n.time : "")) : ""
            px: 11; color: (p.n && p.n.urgent) ? Pal.bad : Pal.muted; bold: true
            maxW: Math.max(40, parent.width - x - (moreLbl.visible ? moreLbl.width + 8 : 0) - 38)
        }
        CText {
            id: moreLbl; visible: p.more > 0
            x: parent.width - width - (closeBtn.visible ? 38 : 16); y: 6; boxH: 18
            text: "+" + p.more; px: 11; color: Pal.accent; bold: true
        }
        Item {
            id: closeBtn; x: parent.width - 32; y: 4; width: 24; height: 24; visible: hov.hovered
            Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; visible: closeMa.containsMouse }
            Icon { anchors.centerIn: parent; name: "close"; size: 13; color: Pal.muted }
            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.next() }
        }

        // Summary + body
        CText { x: 16; y: 25; text: p.n ? (p.n.summary || "") : ""; bold: true; px: 14; boxH: 20; maxW: Math.max(40, parent.width - 32) }
        CText {
            visible: p.hasActions
            x: 16; y: 46; text: (p.n && p.n.body) ? String(p.n.body).replace(/\n/g, " ") : ""
            px: 12; color: Pal.muted; boxH: 18; maxW: Math.max(40, parent.width - 32)
        }
        Text {
            visible: !p.hasActions && !!p.n && (p.n.body || "") !== ""
            x: 16; y: 46; width: Math.max(40, parent.width - 32)
            text: (p.n && p.n.body) ? String(p.n.body).replace(/\n/g, " ") : ""
            color: Pal.muted; font.family: "Inter"; font.pixelSize: 12
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText; renderType: Text.NativeRendering
        }

        // Action pills (cleanly below the single-line body)
        Row {
            x: 16; y: Math.max(66, parent.height - 26); spacing: 6; visible: p.hasActions
            Repeater {
                model: p.n ? (p.n.actions || []) : []
                Item {
                    id: ab; required property var modelData
                    width: Math.min(130, at.width + 20); height: 24
                    Rectangle { anchors.fill: parent; radius: 12; color: am.containsMouse ? Pal.chipHover : Pal.chip; border.width: 1; border.color: Pal.hair }
                    CText { id: at; x: 10; y: 2; boxH: 20; text: ab.modelData ? (ab.modelData.text || "Open") : "Open"; px: 11; maxW: 110 }
                    MouseArea {
                        id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { if (p.n && ab.modelData) Notifs.invoke(p.n.id, ab.modelData.id); Notifs.next(); }
                    }
                }
            }
        }
    }
    HoverHandler { id: hov }
    DragHandler {
        id: dh; target: null; xAxis.enabled: true; yAxis.enabled: false
        onTranslationChanged: body.tx = translation.x
        onActiveChanged: { if (!active) { if (Math.abs(body.tx) > 110) Notifs.next(); body.tx = 0; } }
    }
}
