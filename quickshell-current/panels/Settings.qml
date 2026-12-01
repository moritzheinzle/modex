import QtQuick
import Quickshell
import "../core"
import "../services"
import "../ui"

// One compact overview, grouped by intent. Every change is live and can be undone. (The same options can be typed into the
// assistant field: "thickness 8", "24 hour clock"; and edit mode changes the line itself by dragging it.)
Item {
    id: p
    property var field; property var slot; property int idx
    component Val: Item {
        id: v
        property string label: ""
        property string key: ""
        property real lo: 0
        property real hi: 1
        property real step: 1
        property string unit: ""
        readonly property real cur: Cfg.cur[key]
        width: col.width; height: 46
        CText { x: 8; y: 0; text: v.label; px: 13 }
        CText { x: v.width - width - 8; y: 0; text: (Math.round(v.cur / v.step) * v.step).toFixed(v.step < 1 ? 1 : 0) + v.unit; px: 12; color: Pal.muted }
        CSlider { y: 18; width: v.width; height: 26; field: p.field; value: (v.cur - v.lo) / (v.hi - v.lo)
            onMoved: x => Cfg.set(v.key, Math.round((v.lo + x * (v.hi - v.lo)) / v.step) * v.step) }
    }
    CText { x: 18; y: 14; text: "Settings"; bold: true; px: 15; boxH: 22 }
    Row { x: parent.width - width - 14; y: 12; spacing: 6
        Item { width: undoT.width + 20; height: 26; opacity: Cfg.canUndo ? 1 : 0.4
            Rectangle { anchors.fill: parent; radius: 13; color: Pal.chip }
            Icon { x: 8; y: 5; size: 16; name: "undo"; color: Pal.text }
            CText { id: undoT; x: 28; y: 3; boxH: 20; text: "Undo"; px: 12; maxW: 60 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.undo() } }
        Item { width: editT.width + 20; height: 26
            Rectangle { anchors.fill: parent; radius: 13; color: p.field && p.field.editing ? Pal.accent : Pal.chip }
            CText { id: editT; x: 10; y: 3; boxH: 20; text: "Edit the line"; px: 12; color: p.field && p.field.editing ? Pal.accentText : Pal.text; maxW: 120 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (p.field) Cur.setEditing(!p.field.editing) } } }
    Flickable { id: fl; x: 8; y: 46; width: parent.width - 16; height: parent.height - 56; contentHeight: col.implicitHeight + 8; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: col; width: fl.width - 8; spacing: 3
            Head { x: 8; text: "FEEL" }
            Val { label: "Line thickness"; key: "thickness"; lo: 3; hi: 10; unit: " px" }
            Val { label: "Swell towards the pointer"; key: "swell"; lo: 0; hi: 24; unit: " px" }
            Val { label: "Fluidity"; key: "fluidity"; lo: 0.5; hi: 1.6; step: 0.1 }
            Val { label: "Hover delay"; key: "delay"; lo: 0; hi: 300; step: 10; unit: " ms" }
            Val { label: "Space kept free on every edge"; key: "reserve"; lo: 0; hi: 24; unit: " px" }
            Row1 { width: col.width; icon: "play"; label: "Animations"; active: Cfg.motion; sub: Cfg.motion ? "on" : "off"; onClicked: Cfg.set("motion", !Cfg.motion) }
            Item { width: 1; height: 6 }
            Head { x: 8; text: "COLOURS" }
            Row1 { width: col.width; icon: "sun"; label: "From the wallpaper"; sub: Pal.wall ? "ready" : "using the theme"; active: Cfg.colors === "wallpaper"; onClicked: Cfg.set("colors", Cfg.colors === "wallpaper" ? "theme" : "wallpaper") }
            Row { x: 8; spacing: 8; height: 34
                Repeater { model: [Pal.accent, Pal.cool, Pal.good, Pal.warn, Pal.bad]
                    Item { required property color modelData; width: 28; height: 34
                        Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: 12; color: modelData; border.width: Cfg.accent.toLowerCase() === Qt.color(modelData).toString().toLowerCase() ? 2 : 0; border.color: Pal.text }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.set("accent", String(Qt.color(modelData)).slice(0, 7)) } } }
                Item { width: rt.width + 16; height: 34; CText { id: rt; x: 8; y: 7; text: "Reset"; px: 12; color: Pal.muted; maxW: 60 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.set("accent", "") } } }
            Item { width: 1; height: 6 }
            Head { x: 8; text: "EDGES" }
            Repeater { model: Cfg.edgeNames
                Row1 { required property string modelData; width: col.width; icon: "chevron"; label: modelData.charAt(0).toUpperCase() + modelData.slice(1); sub: Cfg.purposeNames[Cfg.edges[modelData]]
                    onClicked: { const l = Cfg.purposes, i = l.indexOf(Cfg.edges[modelData]); Cfg.setEdge(modelData, l[(i + 1) % l.length]); } } }
            Item { width: 1; height: 6 }
            Head { x: 8; text: "NOTIFICATIONS" }
            Val { label: "Stay for"; key: "notifSeconds"; lo: 2; hi: 20; unit: " s" }
            Row1 { width: col.width; icon: "bell"; label: "Quiet (only urgent ones)"; active: Notifs.dnd; onClicked: Notifs.dnd = !Notifs.dnd }
            Item { width: 1; height: 6 }
            Head { x: 8; text: "TIME" }
            Row1 { width: col.width; icon: "clock"; label: "24 hour clock"; active: Cfg.clock24; onClicked: Cfg.set("clock24", !Cfg.clock24) }
            Row1 { width: col.width; icon: "clock"; label: "Show seconds"; active: Cfg.seconds; onClicked: Cfg.set("seconds", !Cfg.seconds) }
            Item { width: 1; height: 6 }
            Head { x: 8; text: "ASSISTANT" }
            CText { x: 8; text: Cfg.ai.perMinute + " questions a minute, " + Cfg.ai.perDay + " a day" + (AiService.dayLeft >= 0 ? "  (" + AiService.dayLeft + " left today)" : ""); px: 12; color: Pal.muted; maxW: col.width - 16 }
            Item { width: 1; height: 6 }
            Head { x: 8; text: "SCREENS" }
            Repeater { model: Quickshell.screens
                CText { required property var modelData; x: 8; text: modelData.name + "  " + modelData.width + " x " + modelData.height; px: 12; color: Pal.muted; maxW: col.width - 16 } }
            Row1 { width: col.width; icon: "undo"; label: "Back to the defaults"; onClicked: Cfg.reset() }
        }
    }
}
