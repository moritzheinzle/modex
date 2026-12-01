pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../core"
import "../ui"

// Quick appearance switcher: elevated Style & Border card + elevated 5x2 Theme Gallery card.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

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
        implicitWidth: 200
        implicitHeight: 32
        height: 32

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: Pal.chip
            border.width: 1
            border.color: Pal.hair
        }

        Row {
            x: 2
            y: 2
            width: parent.width - 4
            height: parent.height - 4
            spacing: 2

            Repeater {
                model: seg.options
                Item {
                    id: opt
                    required property var modelData
                    readonly property bool active: seg.current === opt.modelData.id
                    width: (seg.width - 4 - Math.max(0, seg.options.length - 1) * 2) / Math.max(1, seg.options.length)
                    height: parent.height

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: opt.active ? Pal.accent : (oma.containsMouse ? Pal.chipHover : "transparent")
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 120 } }
                    }

                    CText {
                        anchors.centerIn: parent
                        width: parent.width - 8
                        maxW: parent.width - 8
                        boxH: 20
                        hAlign: Text.AlignHCenter
                        text: opt.modelData.label
                        px: 12
                        bold: opt.active
                        color: opt.active ? Pal.accentText : Pal.text
                    }

                    MouseArea {
                        id: oma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: seg.picked(opt.modelData.id)
                    }
                }
            }
        }
    }

    Flickable {
        id: fl
        x: 10
        y: 10
        width: Math.max(40, p.width - 20)
        height: Math.max(40, p.height - 20)
        contentHeight: col.implicitHeight + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 10

            // Card 1: Style mode & border tone
            Card {
                width: col.width
                implicitHeight: modeCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: modeCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Item {
                        width: modeCol.width
                        height: 20
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "STYLE MODE" }

                        Item {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: allLbl.width + 16
                            height: 20

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: allMa.containsMouse ? Pal.chipHover : Pal.chip
                                border.width: 1
                                border.color: allMa.containsMouse ? Pal.accent : Pal.hair
                            }

                            CText {
                                id: allLbl
                                anchors.centerIn: parent
                                boxH: 18
                                text: "All settings"
                                px: 11
                                color: allMa.containsMouse ? Pal.accent : Pal.muted
                            }

                            MouseArea {
                                id: allMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Cur.toggleUser("settings", "")
                            }
                        }
                    }

                    Seg {
                        width: modeCol.width
                        options: [{ id: "clean", label: "Apple Clean" }, { id: "liquid", label: "Liquid Drop" }]
                        current: Cfg.mode
                        onPicked: id => Cfg.set("mode", id)
                    }

                    Item { width: 1; height: 2 }

                    Head { text: "BORDER TONE" }

                    Seg {
                        width: modeCol.width
                        options: [{ id: "theme", label: "Theme" }, { id: "dark", label: "Black" }, { id: "wallpaper", label: "Wallpaper" }]
                        current: Cfg.colors
                        onPicked: id => Cfg.set("colors", id)
                    }
                }
            }

            // Card 2: Theme gallery
            Card {
                width: col.width
                implicitHeight: themeCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: themeCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 8

                    Item {
                        width: themeCol.width
                        height: 18
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "THEMES" }
                        CText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            boxH: 18
                            px: 11
                            bold: true
                            color: Pal.accent
                            text: (p.themeFallbacks[Cfg.themeId] && p.themeFallbacks[Cfg.themeId].name) || Cfg.themeId
                        }
                    }

                    Grid {
                        width: themeCol.width
                        columns: 5
                        columnSpacing: 6
                        rowSpacing: 6
                        readonly property real cellW: Math.floor((width - 24) / 5)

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

                                width: Math.floor((themeCol.width - 24) / 5)
                                height: 50
                                radius: 10
                                border.width: selected ? 2 : 1
                                border.color: selected ? Pal.accent : (tma.containsMouse ? Pal.text : Pal.hair)
                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0; color: sw.pal.wall[0] }
                                    GradientStop { position: 1; color: sw.pal.wall[sw.pal.wall.length - 1] }
                                }

                                Rectangle {
                                    x: 5
                                    y: 5
                                    width: parent.width - 10
                                    height: 20
                                    radius: 6
                                    color: sw.pal.surf
                                    border.width: 1
                                    border.color: "#22FFFFFF"
                                    Rectangle { x: 5; y: 7; width: Math.max(10, parent.width * 0.34); height: 5; radius: 2.5; color: sw.pal.text }
                                    Rectangle { x: parent.width - Math.max(12, parent.width * 0.28) - 5; y: 6; width: Math.max(12, parent.width * 0.28); height: 7; radius: 3.5; color: sw.pal.accent }
                                }

                                Rectangle {
                                    visible: sw.selected
                                    x: parent.width - 9
                                    y: 3
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: Pal.accent
                                }

                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width - 6
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: sw.pal.name
                                    textFormat: Text.PlainText
                                    renderType: Text.NativeRendering
                                    font.family: "Inter"
                                    font.pixelSize: 10
                                    font.weight: sw.selected ? Font.DemiBold : Font.Normal
                                    color: "#FFFFFF"
                                    style: Text.Outline
                                    styleColor: "#C0000000"
                                }

                                MouseArea {
                                    id: tma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Cfg.setTheme(sw.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
