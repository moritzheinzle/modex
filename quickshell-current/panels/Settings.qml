pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "../services"
import "../ui"

// Overview settings panel grouped into elevated Caelestia / Apple-style cards.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    function switchToIslands() {
        if (Cfg.test) return;
        Cur.dismiss();
        Quickshell.execDetached([
            "sh", "-c",
            "command -v modex-ctl >/dev/null 2>&1 && exec modex-ctl shell islands; [ -x \"$1\" ] && exec \"$1\" shell islands; [ -x \"$2\" ] && exec \"$2\" shell islands",
            "sh", Cfg.home + "/.local/bin/modex-ctl", Cfg.modexDir + "/scripts/modex-ctl"
        ]);
    }

    readonly property var themeFallbacks: ({
        "glass":          { name: "Glass",          wall: ["#243b44", "#b08a62"], surf: "#7A1A2226", text: "#FFFFFF", accent: "#FFFFFF" },
        "glass-light":    { name: "Glass Light",    wall: ["#c6d3dc", "#f1e6d6"], surf: "#99F5F7F8", text: "#101214", accent: "#083F94" },
        "obsidian":       { name: "Obsidian",       wall: ["#0b0d0e", "#1f2528"], surf: "#08090A",   text: "#F4F5F5", accent: "#F4F5F5" },
        "midnight":       { name: "Midnight",       wall: ["#000000", "#050606"], surf: "#000000",   text: "#F4F5F5", accent: "#D8DEDE" },
        "paper":          { name: "Paper",          wall: ["#cfd6d2", "#e8e2d6"], surf: "#F3F1EC",   text: "#1C1B19", accent: "#1C1B19" },
        "sand":           { name: "Sand",           wall: ["#c9a77c", "#e7d3b1"], surf: "#E9DFCE",   text: "#2B251C", accent: "#7A4F25" },
        "wallpaper":      { name: "Wallpaper",      wall: ["#142221", "#4d6a63"], surf: "#1C302F",   text: "#E6F0EA", accent: "#E2B585" },
        "slate":          { name: "Slate",          wall: ["#18202a", "#3d4c5e"], surf: "#1B2128",   text: "#EEF2F6", accent: "#8FB8E8" },
        "retro-blue":     { name: "Retro Blue",     wall: ["#3A78C8", "#6C9AD8"], surf: "#1F5FBF",   text: "#FFFFFF", accent: "#9CFF9C" },
        "retro-platinum": { name: "Retro Platinum", wall: ["#7A8CA3", "#A9B6C6"], surf: "#D8D8D8",   text: "#000000", accent: "#000080" }
    })

    component Card: Rectangle {
        radius: 14
        color: Pal.card
        border.width: 1
        border.color: Pal.cardBorder
    }

    component Seg: Item {
        id: seg
        property var options: []
        property string current: ""
        signal picked(string id)
        implicitWidth: 200; implicitHeight: 32; height: 32
        Rectangle { anchors.fill: parent; radius: 10; color: Pal.chip; border.width: 1; border.color: Pal.hair }
        Row {
            x: 2; y: 2; width: parent.width - 4; height: parent.height - 4; spacing: 2
            Repeater {
                model: seg.options
                Item {
                    id: opt; required property var modelData
                    readonly property bool active: seg.current === opt.modelData.id
                    width: (seg.width - 4 - Math.max(0, seg.options.length - 1) * 2) / Math.max(1, seg.options.length)
                    height: parent.height
                    Rectangle {
                        anchors.fill: parent; radius: 8
                        color: opt.active ? Pal.accent : (oma.containsMouse ? Pal.chipHover : "transparent")
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
                    }
                    CText {
                        anchors.centerIn: parent; width: parent.width - 8; maxW: parent.width - 8; boxH: 20
                        hAlign: Text.AlignHCenter; text: opt.modelData.label; px: 12; bold: opt.active
                        color: opt.active ? Pal.accentText : Pal.text
                    }
                    MouseArea { id: oma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: seg.picked(opt.modelData.id) }
                }
            }
        }
    }

    component Val: Item {
        id: valItem
        property string label: ""
        property string key: ""
        property real lo: 0
        property real hi: 1
        property real step: 1
        property string unit: ""
        readonly property real cur: (Cfg.cur && typeof Cfg.cur[key] === "number") ? Cfg.cur[key] : lo
        implicitWidth: 200; implicitHeight: 46; height: 46
        CText { x: 4; y: 0; text: valItem.label; px: 13; maxW: Math.max(40, valItem.width - 80) }
        CText { x: valItem.width - width - 4; y: 0; text: (Math.round(valItem.cur / valItem.step) * valItem.step).toFixed(valItem.step < 1 ? 1 : 0) + valItem.unit; px: 12; bold: true; color: Pal.accent }
        CSlider {
            y: 18; width: valItem.width; height: 26; field: p.field
            value: (valItem.cur - valItem.lo) / Math.max(0.0001, valItem.hi - valItem.lo)
            onDragStarted: Cfg.begin()
            onMoved: x => {
                const raw = Math.round((valItem.lo + x * (valItem.hi - valItem.lo)) / valItem.step) * valItem.step;
                const clamped = Number(raw.toFixed(valItem.step < 1 ? 1 : 0));
                Cfg.live(valItem.key, Math.max(valItem.lo, Math.min(valItem.hi, clamped)));
            }
        }
    }

    // Header
    Item {
        x: 14
        y: 10
        width: Math.max(40, p.width - 28)
        height: 30

        CText {
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            text: "Settings"
            bold: true
            px: 16
            boxH: 24
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Item {
                width: undoT.width + 36
                height: 26
                opacity: Cfg.canUndo ? 1 : 0.4
                Rectangle {
                    anchors.fill: parent
                    radius: 13
                    color: undoMa.containsMouse && Cfg.canUndo ? Pal.chipHover : Pal.card
                    border.width: 1
                    border.color: Pal.cardBorder
                }
                Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; size: 15; name: "undo"; color: Pal.text }
                CText { id: undoT; x: 27; anchors.verticalCenter: parent.verticalCenter; boxH: 18; text: "Undo"; px: 12; maxW: 60 }
                MouseArea { id: undoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Cfg.canUndo ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: Cfg.undo() }
            }

            Item {
                width: editT.width + 22
                height: 26
                Rectangle {
                    anchors.fill: parent
                    radius: 13
                    color: (p.field && p.field.editing) ? Pal.accent : (editMa.containsMouse ? Pal.chipHover : Pal.card)
                    border.width: 1
                    border.color: (p.field && p.field.editing) ? Pal.accent : Pal.cardBorder
                }
                CText {
                    id: editT
                    anchors.centerIn: parent
                    boxH: 18
                    text: "Edit the line"
                    px: 12
                    bold: !!(p.field && p.field.editing)
                    color: (p.field && p.field.editing) ? Pal.accentText : Pal.text
                    maxW: 120
                }
                MouseArea { id: editMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (p.field) Cur.setEditing(!p.field.editing) }
            }
        }
    }

    Flickable {
        id: fl
        x: 10
        y: 48
        width: Math.max(40, p.width - 20)
        height: Math.max(40, p.height - 58)
        contentHeight: col.implicitHeight + 10
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 10

            // Card 1: Style Mode, Status Bar, Border Tone
            Card {
                width: col.width
                implicitHeight: lookCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: lookCol
                    x: 12; y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 8

                    Head { x: 4; text: "STYLE MODE" }
                    Seg {
                        width: lookCol.width
                        options: [{ id: "clean", label: "Apple Clean" }, { id: "liquid", label: "Liquid Drop" }]
                        current: Cfg.mode
                        onPicked: id => Cfg.set("mode", id)
                    }

                    Rectangle { width: lookCol.width; height: 1; color: Pal.hair }

                    Head { x: 4; text: "STATUS BAR" }
                    Seg {
                        width: lookCol.width
                        options: [{ id: "notches", label: "Drops" }, { id: "bezel", label: "Bezel" }, { id: "hidden", label: "Hidden" }]
                        current: Cfg.statusStyle
                        onPicked: id => Cfg.set("statusStyle", id)
                    }
                    Row1 {
                        width: lookCol.width; icon: "layers"; label: "Fill window gaps"
                        sub: Cfg.fillGaps ? "on" : "off"; active: Cfg.fillGaps
                        onClicked: Cfg.set("fillGaps", !Cfg.fillGaps)
                    }

                    Rectangle { width: lookCol.width; height: 1; color: Pal.hair }

                    Head { x: 4; text: "BORDER" }
                    Seg {
                        width: lookCol.width
                        options: [{ id: "theme", label: "Theme" }, { id: "dark", label: "Black" }, { id: "wallpaper", label: "Wallpaper" }]
                        current: Cfg.colors
                        onPicked: id => Cfg.set("colors", id)
                    }
                }
            }

            // Card 2: Theme Gallery & Accent Colours
            Card {
                width: col.width
                implicitHeight: themeCardCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: themeCardCol
                    x: 12; y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 8

                    Item {
                        width: themeCardCol.width
                        height: 18
                        Head { x: 4; anchors.verticalCenter: parent.verticalCenter; text: "THEMES" }
                        CText {
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            boxH: 18
                            px: 11
                            bold: true
                            color: Pal.accent
                            text: (p.themeFallbacks[Cfg.themeId] && p.themeFallbacks[Cfg.themeId].name) || Cfg.themeId
                        }
                    }

                    Grid {
                        columns: 5; columnSpacing: 6; rowSpacing: 6; width: themeCardCol.width
                        Repeater {
                            model: Cfg.themeIds
                            Rectangle {
                                id: sw
                                required property string modelData
                                readonly property var fb: p.themeFallbacks[modelData] || p.themeFallbacks["obsidian"]
                                property var loadedPal: null
                                readonly property var basePal: loadedPal || fb
                                readonly property var pal: (modelData === "wallpaper" && Pal.wall && Pal.wall.surface)
                                    ? {
                                        name: basePal.name,
                                        wall: (Array.isArray(Pal.wall.wall) && Pal.wall.wall.length >= 2) ? Pal.wall.wall : basePal.wall,
                                        surf: Pal.wall.surface,
                                        text: Pal.wall.text || basePal.text,
                                        accent: Pal.wall.accent || basePal.accent
                                    }
                                    : basePal
                                readonly property bool selected: Cfg.themeId === modelData

                                FileView {
                                    path: Cfg.modexDir + "/themes/" + sw.modelData + ".json"
                                    printErrors: false
                                    onLoaded: {
                                        try {
                                            const o = JSON.parse(text());
                                            if (o && o.surface && o.text && o.accent) {
                                                sw.loadedPal = {
                                                    name: String(o.name || sw.fb.name).replace(/\s*\(fallback\)\s*$/i, ""),
                                                    wall: (Array.isArray(o.wall) && o.wall.length >= 2) ? o.wall : sw.fb.wall,
                                                    surf: o.surface,
                                                    text: o.text,
                                                    accent: o.accent
                                                };
                                            }
                                        } catch (e) {}
                                    }
                                }

                                width: Math.floor((themeCardCol.width - 24) / 5); height: 56; radius: 10
                                border.width: selected ? 2 : 1
                                border.color: selected ? Pal.accent : (tma.containsMouse ? Pal.text : Pal.hair)
                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0; color: sw.pal.wall[0] }
                                    GradientStop { position: 1; color: sw.pal.wall[sw.pal.wall.length - 1] }
                                }

                                Rectangle {
                                    x: 5; y: 5; width: parent.width - 10; height: 22; radius: 6; color: sw.pal.surf
                                    border.width: 1; border.color: "#22FFFFFF"
                                    Rectangle { x: 5; y: 8; width: Math.max(10, parent.width * 0.36); height: 5; radius: 2.5; color: sw.pal.text }
                                    Rectangle { x: parent.width - Math.max(12, parent.width * 0.28) - 5; y: 7; width: Math.max(12, parent.width * 0.28); height: 7; radius: 3.5; color: sw.pal.accent }
                                }

                                Rectangle {
                                    visible: sw.selected
                                    x: parent.width - 9; y: 3; width: 6; height: 6; radius: 3
                                    color: Pal.accent
                                }

                                Text {
                                    anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width - 6; horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight; text: sw.pal.name
                                    textFormat: Text.PlainText; renderType: Text.NativeRendering
                                    font.family: "Inter"; font.pixelSize: 10
                                    font.weight: sw.selected ? Font.DemiBold : Font.Normal
                                    color: "#FFFFFF"; style: Text.Outline; styleColor: "#C0000000"
                                }

                                MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.setTheme(sw.modelData) }
                            }
                        }
                    }

                    Rectangle { width: themeCardCol.width; height: 1; color: Pal.hair }

                    Head { x: 4; text: "COLOURS" }
                    Row {
                        x: 4; spacing: 8; height: 32
                        Repeater {
                            model: [Pal.accent, Pal.cool, Pal.good, Pal.warn, Pal.bad]
                            Item {
                                id: ac; required property color modelData; width: 28; height: 32
                                Rectangle {
                                    anchors.centerIn: parent; width: 24; height: 24; radius: 12; color: ac.modelData
                                    border.width: Cfg.accent.toLowerCase() === Qt.color(ac.modelData).toString().toLowerCase() ? 2 : 0
                                    border.color: Pal.text
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.set("accent", String(Qt.color(ac.modelData)).slice(0, 7)) }
                            }
                        }
                        Item {
                            width: rt.width + 18; height: 26; anchors.verticalCenter: parent.verticalCenter
                            Rectangle { anchors.fill: parent; radius: 13; color: rstMa.containsMouse ? Pal.chipHover : Pal.chip }
                            CText { id: rt; anchors.centerIn: parent; text: "Reset"; px: 12; color: Pal.muted; maxW: 60; boxH: 18 }
                            MouseArea { id: rstMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.set("accent", "") }
                        }
                    }
                }
            }

            // Card 3: Feel & Motion
            Card {
                width: col.width
                implicitHeight: feelCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: feelCol
                    x: 12; y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Head { x: 4; text: "FEEL" }
                    Val { width: feelCol.width; label: "Line thickness"; key: "thickness"; lo: 3; hi: 10; unit: " px" }
                    Val { width: feelCol.width; label: "Swell towards the pointer"; key: "swell"; lo: 0; hi: 24; unit: " px" }
                    Val { width: feelCol.width; label: "Fluidity"; key: "fluidity"; lo: 0.5; hi: 1.6; step: 0.1 }
                    Val { width: feelCol.width; label: "Hover delay"; key: "delay"; lo: 0; hi: 300; step: 10; unit: " ms" }
                    Val { width: feelCol.width; label: "Space kept free on every edge"; key: "reserve"; lo: 0; hi: 24; unit: " px" }
                    Row1 { width: feelCol.width; icon: "play"; label: "Animations"; active: Cfg.motion; sub: Cfg.motion ? "on" : "off"; onClicked: Cfg.set("motion", !Cfg.motion) }
                }
            }

            // Card 4: Edges
            Card {
                width: col.width
                implicitHeight: edgesCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: edgesCol
                    x: 12; y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Head { x: 4; text: "EDGES" }
                    Repeater {
                        model: Cfg.edgeNames
                        Row1 {
                            id: edgeRow
                            required property string modelData; width: edgesCol.width; icon: "chevron"
                            label: edgeRow.modelData.charAt(0).toUpperCase() + edgeRow.modelData.slice(1)
                            sub: Cfg.purposeNames[Cfg.edges[edgeRow.modelData]] || "Nothing"
                            onClicked: { const l = Cfg.purposes, i = l.indexOf(Cfg.edges[edgeRow.modelData]); Cfg.setEdge(edgeRow.modelData, l[(i + 1) % l.length]); }
                        }
                    }
                }
            }

            // Card 5: Notifications & Time
            Card {
                width: col.width
                implicitHeight: ntCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: ntCol
                    x: 12; y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Head { x: 4; text: "NOTIFICATIONS" }
                    Val { width: ntCol.width; label: "Stay for"; key: "notifSeconds"; lo: 2; hi: 20; unit: " s" }
                    Row1 { width: ntCol.width; icon: "bell"; label: "Quiet (only urgent ones)"; active: Notifs.dnd; onClicked: Notifs.dnd = !Notifs.dnd }

                    Rectangle { width: ntCol.width; height: 1; color: Pal.hair }

                    Head { x: 4; text: "TIME" }
                    Row1 { width: ntCol.width; icon: "clock"; label: "24 hour clock"; active: Cfg.clock24; onClicked: Cfg.set("clock24", !Cfg.clock24) }
                    Row1 { width: ntCol.width; icon: "clock"; label: "Show seconds"; active: Cfg.seconds; onClicked: Cfg.set("seconds", !Cfg.seconds) }
                }
            }

            // Card 6: Assistant, Shell & Screens
            Card {
                width: col.width
                implicitHeight: miscCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: miscCol
                    x: 12; y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Head { x: 4; text: "ASSISTANT" }
                    CText {
                        x: 4
                        text: Cfg.ai.perMinute + " questions a minute, " + Cfg.ai.perDay + " a day" + (AiService.dayLeft >= 0 ? "  (" + AiService.dayLeft + " left today)" : "")
                        px: 12; color: Pal.muted; maxW: Math.max(40, miscCol.width - 8)
                    }

                    Rectangle { width: miscCol.width; height: 1; color: Pal.hair }

                    Head { x: 4; text: "SHELL" }
                    Row1 { width: miscCol.width; icon: "layers"; label: "Switch to Islands shell"; sub: "islands"; onClicked: p.switchToIslands() }

                    Rectangle { width: miscCol.width; height: 1; color: Pal.hair }

                    Head { x: 4; text: "SCREENS" }
                    Repeater {
                        model: Quickshell.screens
                        CText {
                            id: scrTxt
                            required property var modelData; x: 4
                            text: scrTxt.modelData ? (scrTxt.modelData.name + "  " + scrTxt.modelData.width + " x " + scrTxt.modelData.height) : ""
                            px: 12; color: Pal.muted; maxW: Math.max(40, miscCol.width - 8)
                        }
                    }
                    Row1 { width: miscCol.width; icon: "undo"; label: "Back to the defaults"; onClicked: Cfg.reset() }
                }
            }
        }
    }
}
