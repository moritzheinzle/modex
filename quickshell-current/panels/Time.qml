pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../core"
import "../services"
import "../ui"

// Top edge: bold hero clock + date header, elevated rounded calendar card, and compact timer / now-playing / weather cards.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0
    property int monthOffset: 0
    readonly property date base: new Date(Clock.now.getFullYear(), Clock.now.getMonth() + monthOffset, 1)
    readonly property int first: (base.getDay() + 6) % 7
    readonly property int days: new Date(base.getFullYear(), base.getMonth() + 1, 0).getDate()
    readonly property var weather: (AiService.lastByKind && AiService.lastByKind.weather) ? AiService.lastByKind.weather : null

    Component.onCompleted: Bus.wantPosition = true
    Component.onDestruction: Bus.wantPosition = false

    component Card: Rectangle {
        radius: 14
        color: Pal.card
        border.width: 1
        border.color: Pal.cardBorder
    }

    // Left: hero clock & date header on top, rounded calendar card below
    Item {
        id: leftCol
        x: 12
        y: 12
        width: 268
        height: Math.max(80, parent.height - 24)

        // Hero clock + date header
        Item {
            id: heroHdr
            x: 4
            y: 0
            width: leftCol.width - 8
            height: 74

            CText {
                y: 0
                text: Clock.timeFull
                px: 40
                boxH: 48
                bold: true
                maxW: heroHdr.width
            }

            CText {
                y: 50
                text: Clock.dateLong
                px: 13
                color: Pal.muted
                boxH: 20
                maxW: heroHdr.width
            }
        }

        // Elevated calendar card
        Card {
            x: 0
            y: 84
            width: leftCol.width
            implicitHeight: calCol.implicitHeight + 24
            height: implicitHeight

            Column {
                id: calCol
                x: 12
                y: 12
                width: Math.max(40, parent.width - 24)
                spacing: 6

                readonly property real cellW: Math.floor(width / 7)

                Item {
                    width: calCol.width
                    height: 24

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        CText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Qt.formatDate(p.base, "MMMM yyyy")
                            px: 13
                            bold: true
                            boxH: 22
                            color: p.monthOffset === 0 ? Pal.text : Pal.accent
                            MouseArea {
                                anchors.fill: parent
                                enabled: p.monthOffset !== 0
                                cursorShape: p.monthOffset !== 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: p.monthOffset = 0
                            }
                        }

                        Item {
                            visible: p.monthOffset !== 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: todayLbl.width + 12
                            height: 18
                            Rectangle {
                                anchors.fill: parent
                                radius: 9
                                color: todayMa.containsMouse ? Pal.chipHover : Pal.chip
                            }
                            CText {
                                id: todayLbl
                                anchors.centerIn: parent
                                text: "Today"
                                px: 10
                                bold: true
                                color: Pal.accent
                                boxH: 16
                            }
                            MouseArea {
                                id: todayMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: p.monthOffset = 0
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Item {
                            width: 24
                            height: 24
                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: prevCalMa.containsMouse ? Pal.chipHover : Pal.chip
                            }
                            Icon { anchors.centerIn: parent; size: 13; name: "chevron"; color: Pal.text; rotation: 180 }
                            MouseArea {
                                id: prevCalMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: p.monthOffset--
                            }
                        }

                        Item {
                            width: 24
                            height: 24
                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: nextCalMa.containsMouse ? Pal.chipHover : Pal.chip
                            }
                            Icon { anchors.centerIn: parent; size: 13; name: "chevron"; color: Pal.text }
                            MouseArea {
                                id: nextCalMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: p.monthOffset++
                            }
                        }
                    }
                }

                Grid {
                    x: Math.round((calCol.width - calCol.cellW * 7) / 2)
                    columns: 7
                    columnSpacing: 0
                    rowSpacing: 0

                    Repeater {
                        model: ["M", "T", "W", "T", "F", "S", "S"]
                        Item {
                            id: dow
                            required property string modelData
                            required property int index
                            width: calCol.cellW
                            height: 20
                            CText {
                                anchors.centerIn: parent
                                boxH: 20
                                width: calCol.cellW
                                hAlign: Text.AlignHCenter
                                maxW: calCol.cellW
                                text: dow.modelData
                                px: 11
                                bold: true
                                color: Pal.muted
                            }
                        }
                    }

                    Repeater {
                        model: 42
                        Item {
                            id: cell
                            required property int index
                            width: calCol.cellW
                            height: 28
                            readonly property int dn: cell.index - p.first + 1
                            readonly property bool inMonth: dn >= 1 && dn <= p.days
                            readonly property bool today: inMonth && p.monthOffset === 0 && dn === Clock.now.getDate()
                            readonly property bool weekend: (cell.index % 7) >= 5

                            Rectangle {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                radius: 13
                                color: Pal.accent
                                visible: cell.today
                            }

                            CText {
                                anchors.centerIn: parent
                                boxH: 26
                                width: calCol.cellW
                                maxW: calCol.cellW
                                hAlign: Text.AlignHCenter
                                text: cell.inMonth ? String(cell.dn) : ""
                                px: 12
                                color: cell.today ? Pal.accentText : (cell.weekend ? Pal.muted : Pal.text)
                                bold: cell.today
                            }
                        }
                    }
                }
            }
        }
    }

    // Right: timers, now playing, and weather cards
    Flickable {
        id: rf
        x: 290
        y: 12
        width: Math.max(80, parent.width - 302)
        height: Math.max(40, parent.height - 24)
        contentHeight: rc.implicitHeight + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: rc
            width: rf.width
            spacing: 10

            // Compact active timers strip/card
            Card {
                width: rc.width
                implicitHeight: timerCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: timerCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Item {
                        width: timerCol.width
                        height: 18
                        Head { anchors.verticalCenter: parent.verticalCenter; text: "TIMERS" }
                        CText {
                            visible: AiService.runningTimers.length > 0
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: AiService.runningTimers.length + " active"
                            px: 11
                            bold: true
                            color: Pal.accent
                            boxH: 18
                        }
                    }

                    Repeater {
                        model: (AiService.runningTimers || []).slice(0, 3)
                        Item {
                            id: tRow
                            required property var modelData
                            width: timerCol.width
                            height: 32

                            Rectangle {
                                anchors.fill: parent
                                radius: 9
                                color: tMa.containsMouse ? Pal.chipHover : Pal.chip
                            }

                            Icon {
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                size: 15
                                name: "timer"
                                color: Pal.accent
                            }

                            CText {
                                x: 32
                                anchors.verticalCenter: parent.verticalCenter
                                boxH: 18
                                text: tRow.modelData.label !== "" ? tRow.modelData.label : "Timer"
                                px: 12
                                bold: true
                                maxW: Math.max(30, timerCol.width - 96)
                            }

                            CText {
                                anchors.right: closeTmr.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                boxH: 18
                                text: { const _ = AiService.nowSec; return AiService.fmtLeft(AiService.timerLeft(tRow.modelData)); }
                                px: 12
                                bold: true
                                color: Pal.accent
                            }

                            Item {
                                id: closeTmr
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                Icon {
                                    anchors.centerIn: parent
                                    size: 13
                                    name: "close"
                                    color: tMa.containsMouse ? Pal.bad : Pal.muted
                                }
                            }

                            MouseArea {
                                id: tMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AiService.removeTimer(tRow.modelData.id)
                            }
                        }
                    }

                    CText {
                        visible: AiService.runningTimers.length === 0
                        text: "No timer running · Ask: timer 5m"
                        px: 12
                        color: Pal.muted
                        maxW: timerCol.width
                    }
                }
            }

            // Compact now-playing card
            Card {
                width: rc.width
                implicitHeight: mediaCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: mediaCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 8

                    Item {
                        width: mediaCol.width
                        height: 18
                        Head { anchors.verticalCenter: parent.verticalCenter; text: Media.ready ? "NOW PLAYING" : "MEDIA" }
                        CText {
                            visible: Media.ready
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: Media.playing ? "Playing" : "Paused"
                            px: 11
                            bold: true
                            color: Media.playing ? Pal.accent : Pal.muted
                            boxH: 18
                        }
                    }

                    CText {
                        visible: !Media.ready
                        text: Media.reason || "Nothing is playing"
                        px: 12
                        color: Pal.muted
                        maxW: mediaCol.width
                    }

                    Item {
                        visible: Media.ready
                        width: mediaCol.width
                        height: 40

                        Rectangle {
                            id: artBox
                            x: 0
                            y: 0
                            width: 40
                            height: 40
                            radius: 9
                            color: Pal.chip
                            border.width: 1
                            border.color: Pal.hair
                            clip: true

                            Image {
                                id: artImg
                                anchors.fill: parent
                                source: Media.art
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 80
                                sourceSize.height: 80
                                visible: status === Image.Ready
                            }

                            Item {
                                anchors.fill: parent
                                visible: artImg.status !== Image.Ready
                                Icon { id: mFallbackIc; anchors.centerIn: parent; size: 17; name: "music"; color: Pal.muted }
                                Item {
                                    visible: !mFallbackIc.visible
                                    anchors.centerIn: parent
                                    width: 18
                                    height: 18
                                    Shape {
                                        width: 24
                                        height: 24
                                        scale: 18 / 24
                                        transformOrigin: Item.TopLeft
                                        preferredRendererType: Shape.CurveRenderer
                                        ShapePath {
                                            strokeColor: Pal.muted
                                            strokeWidth: 1.8
                                            fillColor: "transparent"
                                            capStyle: ShapePath.RoundCap
                                            joinStyle: ShapePath.RoundJoin
                                            PathSvg { path: "M9 17.5V5.5l11-2v12 M4 17.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0 M15 15.5a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0" }
                                        }
                                    }
                                }
                            }
                        }

                        CText {
                            x: 50
                            y: 2
                            text: Media.title || "Playing"
                            maxW: Math.max(40, mediaCol.width - 50 - 94)
                            bold: true
                            px: 13
                            boxH: 18
                        }

                        CText {
                            x: 50
                            y: 21
                            visible: Media.artist !== ""
                            text: Media.artist
                            px: 11
                            color: Pal.muted
                            maxW: Math.max(40, mediaCol.width - 50 - 94)
                            boxH: 16
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Item {
                                width: 26
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle { anchors.fill: parent; radius: 13; color: prevMa.containsMouse ? Pal.chipHover : Pal.chip }
                                Icon { anchors.centerIn: parent; name: "prev"; size: 13; color: Pal.text }
                                MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Media.prev() }
                            }

                            Item {
                                width: 30
                                height: 30
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle { anchors.fill: parent; radius: 15; color: Pal.accent; opacity: playMa.containsMouse ? 0.9 : 1 }
                                Icon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; size: 14; color: Pal.accentText }
                                MouseArea { id: playMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() }
                            }

                            Item {
                                width: 26
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle { anchors.fill: parent; radius: 13; color: nextMa.containsMouse ? Pal.chipHover : Pal.chip }
                                Icon { anchors.centerIn: parent; name: "next"; size: 13; color: Pal.text }
                                MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Media.next() }
                            }
                        }
                    }

                    Rectangle {
                        visible: Media.ready && Media.length > 0
                        width: mediaCol.width
                        height: 4
                        radius: 2
                        color: Pal.chipHover

                        Rectangle {
                            width: Math.max(4, Math.min(1, Media.position / Math.max(1, Media.length)) * parent.width)
                            height: 4
                            radius: 2
                            color: Pal.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.topMargin: -5
                            anchors.bottomMargin: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: m => Media.seek(m.x / Math.max(1, width))
                        }
                    }
                }
            }

            // Weather card
            Card {
                width: rc.width
                implicitHeight: weatherCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: weatherCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 6

                    Head { text: "WEATHER" }

                    Item {
                        visible: p.weather !== null
                        width: weatherCol.width
                        height: 36

                        CText {
                            id: tempTx
                            x: 0
                            anchors.verticalCenter: parent.verticalCenter
                            boxH: 30
                            text: p.weather ? (Math.round(p.weather.tempC || 0) + "°") : ""
                            px: 24
                            bold: true
                            color: Pal.text
                        }

                        Column {
                            x: tempTx.width + 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(40, parent.width - x - 36)
                            spacing: 1
                            CText {
                                text: p.weather ? (p.weather.location || "Weather") : ""
                                px: 12
                                bold: true
                                maxW: parent.width
                                boxH: 16
                            }
                            CText {
                                text: p.weather ? (p.weather.condition || "") : ""
                                px: 11
                                color: Pal.muted
                                maxW: parent.width
                                boxH: 16
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 30
                            radius: 10
                            color: Pal.chip
                            Icon { anchors.centerIn: parent; size: 16; name: "cloud"; color: Pal.accent }
                        }
                    }

                    CText {
                        visible: p.weather === null
                        text: "Ask the assistant about the weather"
                        px: 12
                        color: Pal.muted
                        maxW: weatherCol.width
                    }
                }
            }
        }
    }
}
