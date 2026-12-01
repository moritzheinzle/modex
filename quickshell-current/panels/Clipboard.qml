pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../services"
import "../ui"

// Clipboard history (Clip.items) and held file pocket (Pocket.items).
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    Rectangle {
        anchors.fill: parent; anchors.margins: 6; radius: 12
        color: da.containsDrag ? Pal.chipHover : "transparent"
        border.width: da.containsDrag ? 1 : 0; border.color: Pal.accent
    }

    Flickable {
        id: fl
        x: 8; y: 10
        width: Math.max(40, p.width - 16)
        height: Math.max(40, p.height - 20)
        contentHeight: col.implicitHeight + 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 4

            // ---- Clipboard history
            Item {
                width: col.width; height: 18
                Head { x: 8; text: Clip.items.length > 0 ? "CLIPBOARD  (" + Clip.items.length + ")" : "CLIPBOARD" }
                CText {
                    visible: Clip.items.length > 0
                    x: col.width - width - 8
                    text: "Clear"; px: 11; color: clearClipMa.containsMouse ? Pal.text : Pal.muted; boxH: 18
                    MouseArea {
                        id: clearClipMa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Clip.clear()
                    }
                }
            }

            CText {
                x: 8; visible: Clip.items.length === 0
                text: "No clipboard history yet"
                px: 12; color: Pal.muted; maxW: Math.max(40, col.width - 16)
            }

            Repeater {
                model: Clip.items
                Item {
                    id: clipRow
                    required property string modelData
                    required property int index
                    readonly property string preview: String(modelData || "").replace(/[\r\n\t]+/g, " ").trim()
                    readonly property bool hot: clipMa.containsMouse || rmClipMa.containsMouse
                    width: col.width; height: 34

                    Rectangle {
                        anchors.fill: parent; radius: 8
                        color: clipRow.hot ? Pal.chipHover : (clipRow.index === 0 ? Pal.chip : "transparent")
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 110 } }
                    }
                    Icon {
                        x: 8; y: 8; size: 17; name: "copy"
                        color: clipRow.index === 0 ? Pal.accent : Pal.muted
                    }
                    CText {
                        x: 34; y: 7; boxH: 20
                        text: clipRow.preview !== "" ? clipRow.preview : clipRow.modelData
                        maxW: Math.max(40, clipRow.width - 34 - (clipRow.hot ? 32 : 10))
                        bold: clipRow.index === 0
                    }
                    MouseArea {
                        id: clipMa; anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            if (m.button === Qt.MiddleButton) {
                                Clip.remove(clipRow.index);
                            } else {
                                Clip.copy(clipRow.modelData);
                                Cur.dismiss();
                            }
                        }
                    }
                    Item {
                        x: clipRow.width - 28; y: 5; width: 24; height: 24
                        visible: clipRow.hot
                        Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; visible: rmClipMa.containsMouse }
                        Icon { anchors.centerIn: parent; size: 13; name: "close"; color: rmClipMa.containsMouse ? Pal.bad : Pal.muted }
                        MouseArea {
                            id: rmClipMa; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Clip.remove(clipRow.index)
                        }
                    }
                }
            }

            Item { width: 1; height: 8 }

            // ---- Pocket held files
            Item {
                width: col.width; height: 18
                Head { x: 8; text: Pocket.items.length > 0 ? "POCKET  (" + Pocket.items.length + ")" : "POCKET" }
                CText {
                    visible: Pocket.items.length > 0
                    x: col.width - width - 8
                    text: "Clear"; px: 11; color: clearPktMa.containsMouse ? Pal.text : Pal.muted; boxH: 18
                    MouseArea {
                        id: clearPktMa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Pocket.clear()
                    }
                }
            }

            CText {
                x: 8; visible: Pocket.items.length === 0
                text: da.containsDrag ? "Release to hold files" : "Drop files here to hold them"
                px: 12; color: da.containsDrag ? Pal.accent : Pal.muted
                maxW: Math.max(40, col.width - 16)
            }

            Repeater {
                model: (Pocket.items || []).slice().reverse()
                Item {
                    id: pktRow
                    required property string modelData
                    property bool pathCopied: false
                    readonly property bool hot: pktMa.containsMouse || copyPathMa.containsMouse || rmPktMa.containsMouse
                    width: col.width; height: 34

                    Timer { id: copiedT; interval: 900; onTriggered: pktRow.pathCopied = false }
                    function flashCopied() { pathCopied = true; copiedT.restart(); }

                    Rectangle {
                        anchors.fill: parent; radius: 8
                        color: pktRow.hot ? Pal.chipHover : "transparent"
                        Behavior on color { enabled: Cfg.motion; ColorAnimation { duration: 110 } }
                    }
                    Icon { x: 8; y: 8; size: 17; name: "file"; color: Pal.muted }
                    CText {
                        x: 34; y: 7; boxH: 20
                        text: Pocket.name(pktRow.modelData)
                        maxW: Math.max(40, pktRow.width - 34 - (pktRow.hot ? 62 : 34))
                    }
                    MouseArea {
                        id: pktMa; anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            if (m.button === Qt.MiddleButton) {
                                Pocket.remove(pktRow.modelData);
                            } else if (m.button === Qt.RightButton) {
                                Pocket.copyPath(pktRow.modelData);
                                pktRow.flashCopied();
                            } else {
                                Pocket.open(pktRow.modelData);
                                Cur.dismiss();
                            }
                        }
                    }
                    Item {
                        x: pktRow.width - 54; y: 5; width: 24; height: 24
                        opacity: (pktRow.hot || pktRow.pathCopied) ? 1 : 0.45
                        Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; visible: copyPathMa.containsMouse }
                        Icon {
                            anchors.centerIn: parent; size: 13
                            name: pktRow.pathCopied ? "check" : "copy"
                            color: pktRow.pathCopied ? Pal.good : (copyPathMa.containsMouse ? Pal.accent : Pal.muted)
                        }
                        MouseArea {
                            id: copyPathMa; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Pocket.copyPath(pktRow.modelData);
                                pktRow.flashCopied();
                            }
                        }
                    }
                    Item {
                        x: pktRow.width - 28; y: 5; width: 24; height: 24
                        visible: pktRow.hot
                        Rectangle { anchors.fill: parent; radius: 12; color: Pal.chip; visible: rmPktMa.containsMouse }
                        Icon { anchors.centerIn: parent; size: 13; name: "close"; color: rmPktMa.containsMouse ? Pal.bad : Pal.muted }
                        MouseArea {
                            id: rmPktMa; anchors.fill: parent; hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Pocket.remove(pktRow.modelData)
                        }
                    }
                }
            }
        }
    }

    DropArea {
        id: da; anchors.fill: parent; keys: ["text/uri-list"]
        onDropped: d => {
            if (d.hasUrls) {
                d.acceptProposedAction();
                Pocket.add(d.urls);
            }
        }
    }
}
