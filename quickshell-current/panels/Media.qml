pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../core"
import "../services"
import "../ui"

// Media control panel: elevated card with album art, status badge, track info, inline transport controls, and seekable progress.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    property bool _scrubbing: false
    property real _scrubFrac: 0

    function syncWatch() {
        Bus.wantPosition = p.visible;
        if (p.visible) Media.sample();
    }

    function setScrubHeld(on) {
        if (on === _scrubbing) return;
        _scrubbing = on;
        if (p.field) {
            if (on) p.field.dragging++;
            else p.field.dragging = Math.max(0, p.field.dragging - 1);
        }
    }

    function fmtTime(sec) {
        if (typeof sec !== "number" || !isFinite(sec) || sec < 0) return "0:00";
        const s = Math.floor(sec);
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const x = s % 60;
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (x < 10 ? "0" : "") + x;
    }

    Component.onCompleted: syncWatch()
    onVisibleChanged: syncWatch()
    Component.onDestruction: {
        setScrubHeld(false);
        Bus.wantPosition = false;
    }

    readonly property real progressFrac: {
        if (_scrubbing) return _scrubFrac;
        if (!Media.ready || Media.length <= 0) return 0;
        return Math.max(0, Math.min(1, Media.position / Media.length));
    }

    component Card: Rectangle {
        radius: 14
        color: Pal.card
        border.width: 1
        border.color: Pal.cardBorder
    }

    Flickable {
        id: fl
        x: 10
        y: 10
        width: Math.max(40, p.width - 20)
        height: Math.max(40, p.height - 20)
        contentHeight: col.implicitHeight + 4
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 10

            // Empty state card when no MPRIS player is active
            Card {
                visible: !Media.ready
                width: col.width
                height: Math.max(96, fl.height - 4)

                Row {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 28, emptyBadge.width + 14 + emptyTextCol.implicitWidth)
                    spacing: 14

                    Rectangle {
                        id: emptyBadge
                        anchors.verticalCenter: parent.verticalCenter
                        width: 46
                        height: 46
                        radius: 13
                        color: Pal.chip
                        border.width: 1
                        border.color: Pal.hair

                        Icon { id: emptyMusicIc; anchors.centerIn: parent; size: 22; name: "music"; color: Pal.muted }
                        Item {
                            visible: !emptyMusicIc.visible
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            Shape {
                                width: 24
                                height: 24
                                scale: 22 / 24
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

                    Column {
                        id: emptyTextCol
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(260, Math.max(80, col.width - 96))
                        spacing: 3

                        CText {
                            text: Media.reason || "Nothing is playing"
                            bold: true
                            px: 13
                            maxW: parent.width
                        }
                        CText {
                            text: "Start a media player to control playback"
                            px: 11
                            color: Pal.muted
                            maxW: parent.width
                        }
                    }
                }
            }

            // Active elevated player card
            Card {
                visible: Media.ready
                width: col.width
                implicitHeight: playerCol.implicitHeight + 24
                height: implicitHeight

                Column {
                    id: playerCol
                    x: 12
                    y: 12
                    width: Math.max(40, parent.width - 24)
                    spacing: 10

                    // Album art + track info + inline transport buttons
                    Item {
                        width: playerCol.width
                        height: 56

                        Rectangle {
                            id: artBox
                            x: 0
                            y: 0
                            width: 56
                            height: 56
                            radius: 11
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
                                sourceSize.width: 112
                                sourceSize.height: 112
                                visible: status === Image.Ready
                            }

                            Item {
                                anchors.fill: parent
                                visible: artImg.status !== Image.Ready
                                Icon { id: artMusicIc; anchors.centerIn: parent; size: 22; name: "music"; color: Pal.muted }
                                Item {
                                    visible: !artMusicIc.visible
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    Shape {
                                        width: 24
                                        height: 24
                                        scale: 22 / 24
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

                        Column {
                            id: metaCol
                            x: 68
                            anchors.verticalCenter: artBox.verticalCenter
                            width: Math.max(40, parent.width - 68 - transportRow.width - 10)
                            spacing: 2

                            Row {
                                spacing: 5
                                height: 14
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: Media.playing ? Pal.accent : Pal.muted
                                }
                                CText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    boxH: 14
                                    text: Media.playing ? "PLAYING" : "PAUSED"
                                    px: 10
                                    bold: true
                                    color: Media.playing ? Pal.accent : Pal.muted
                                }
                            }

                            Text {
                                width: parent.width
                                text: Media.title !== "" ? Media.title : "Playing"
                                color: Pal.text
                                font.family: "Inter"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                renderType: Text.NativeRendering
                            }

                            CText {
                                width: parent.width
                                maxW: parent.width
                                text: Media.artist !== "" ? Media.artist : "Unknown artist"
                                px: 12
                                color: Pal.muted
                                boxH: 16
                            }
                        }

                        Row {
                            id: transportRow
                            anchors.right: parent.right
                            anchors.verticalCenter: artBox.verticalCenter
                            spacing: 6

                            Item {
                                width: 32
                                height: 32
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 16
                                    color: prevMa.containsMouse ? Pal.chipHover : Pal.chip
                                    border.width: 1
                                    border.color: Pal.hair
                                }
                                Icon { anchors.centerIn: parent; size: 15; name: "prev"; color: Pal.text }
                                MouseArea {
                                    id: prevMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Media.prev()
                                }
                            }

                            Item {
                                width: 38
                                height: 38
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 19
                                    color: Pal.accent
                                    opacity: playMa.pressed ? 0.85 : (playMa.containsMouse ? 0.94 : 1)
                                    scale: playMa.pressed ? 0.94 : 1
                                    Behavior on scale { enabled: Cfg.motion; NumberAnimation { duration: 100 } }
                                }
                                Icon { anchors.centerIn: parent; size: 17; name: Media.playing ? "pause" : "play"; color: Pal.accentText }
                                MouseArea {
                                    id: playMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Media.toggle()
                                }
                            }

                            Item {
                                width: 32
                                height: 32
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 16
                                    color: nextMa.containsMouse ? Pal.chipHover : Pal.chip
                                    border.width: 1
                                    border.color: Pal.hair
                                }
                                Icon { anchors.centerIn: parent; size: 15; name: "next"; color: Pal.text }
                                MouseArea {
                                    id: nextMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Media.next()
                                }
                            }
                        }
                    }

                    // Seekable progress bar + timestamps
                    Column {
                        visible: Media.length > 0
                        width: playerCol.width
                        spacing: 3

                        Item {
                            id: seekBar
                            width: parent.width
                            height: 16

                            Rectangle {
                                id: seekTrack
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 4
                                radius: 2
                                color: Pal.chipHover

                                Rectangle {
                                    width: Math.max(4, seekTrack.width * p.progressFrac)
                                    height: 4
                                    radius: 2
                                    color: Pal.accent
                                }
                            }

                            Rectangle {
                                x: Math.max(0, Math.min(seekTrack.width - width, seekTrack.width * p.progressFrac - width / 2))
                                anchors.verticalCenter: parent.verticalCenter
                                width: 12
                                height: 12
                                radius: 6
                                color: Pal.text
                                opacity: (seekMa.containsMouse || seekMa.pressed) ? 1 : 0.85
                                scale: seekMa.pressed ? 1.18 : 1
                                Behavior on scale { enabled: Cfg.motion; NumberAnimation { duration: 100 } }
                            }

                            MouseArea {
                                id: seekMa
                                anchors.fill: parent
                                anchors.topMargin: -4
                                anchors.bottomMargin: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                function pickFrac(mx) {
                                    return Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                }
                                onPressed: m => {
                                    p.setScrubHeld(true);
                                    p._scrubFrac = pickFrac(m.x);
                                }
                                onPositionChanged: m => {
                                    if (pressed) p._scrubFrac = pickFrac(m.x);
                                }
                                onReleased: m => {
                                    const f = pickFrac(m.x);
                                    p.setScrubHeld(false);
                                    Media.seek(f);
                                }
                                onCanceled: p.setScrubHeld(false)
                            }
                        }

                        Item {
                            width: parent.width
                            height: 14
                            CText {
                                x: 0
                                boxH: 14
                                px: 11
                                color: Pal.muted
                                text: p.fmtTime(p._scrubbing ? p._scrubFrac * Media.length : Media.position)
                            }
                            CText {
                                x: parent.width - width
                                boxH: 14
                                px: 11
                                color: Pal.muted
                                text: p.fmtTime(Media.length)
                            }
                        }
                    }
                }
            }
        }
    }
}
