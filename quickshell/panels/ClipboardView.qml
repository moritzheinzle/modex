pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"

// Hub card: compact searchable clipboard history with click-to-copy, pin/unpin, and clear.
Column {
    id: v
    spacing: Theme.sp(6)

    property string lastCopiedText: ""
    Timer {
        id: copiedReset
        interval: 900
        onTriggered: v.lastCopiedText = ""
    }

    readonly property var allEntries: {
        const out = [];
        const seen = {};
        for (const p of Clipboard.pinned) {
            if (typeof p === "string" && p !== "" && !seen[p]) {
                seen[p] = true;
                out.push({ text: p, pinned: true });
            }
        }
        for (const it of Clipboard.items) {
            if (typeof it === "string" && it !== "" && !seen[it]) {
                seen[it] = true;
                out.push({ text: it, pinned: false });
            }
        }
        return out;
    }

    readonly property string query: searchField.text.trim().toLowerCase()
    readonly property var filtered: query === ""
        ? allEntries
        : allEntries.filter(e => e.text.toLowerCase().indexOf(query) >= 0)
    readonly property bool hasUnpinned: allEntries.some(e => !e.pinned)

    RowLayout {
        width: parent.width
        Title { text: v.allEntries.length > 0 ? "Clipboard · " + v.allEntries.length : "Clipboard"; Layout.fillWidth: true }
        Label {
            visible: v.hasUnpinned
            text: "Clear"
            color: clearMa.containsMouse ? Theme.text : Theme.muted
            font.pixelSize: Theme.fsSmall
            elide: Text.ElideNone
            MouseArea {
                id: clearMa
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Clipboard.clear()
            }
        }
    }

    Field {
        id: searchField
        width: parent.width
        placeholder: "Search clipboard..."
    }

    Label {
        visible: v.allEntries.length === 0
        width: parent.width
        text: "No clipboard history yet"
        color: Theme.muted
        font.pixelSize: Theme.fsSmall
    }

    Label {
        visible: v.allEntries.length > 0 && v.filtered.length === 0
        width: parent.width
        text: "No matching items"
        color: Theme.muted
        font.pixelSize: Theme.fsSmall
    }

    Flickable {
        id: clipFlick
        visible: v.filtered.length > 0
        width: parent.width
        height: Math.min(Theme.sp(210), clipCol.implicitHeight)
        contentHeight: clipCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        Column {
            id: clipCol
            width: clipFlick.width
            spacing: Theme.sp(4)

            Repeater {
                model: v.filtered
                Rectangle {
                    id: clipRow
                    required property var modelData
                    readonly property string rawText: modelData.text
                    readonly property bool isPinned: !!modelData.pinned
                    readonly property string preview: {
                        const s = rawText.replace(/[\r\n\t]+/g, " ").trim();
                        return s !== "" ? s : rawText;
                    }
                    readonly property bool justCopied: v.lastCopiedText !== "" && v.lastCopiedText === rawText
                    readonly property bool hot: copyMa.containsMouse || pinBtn.hovered || rmBtn.hovered
                    width: clipCol.width
                    height: Theme.sp(32)
                    radius: Theme.radius * 0.6
                    color: hot ? Theme.chipHover : Theme.chip
                    border.width: isPinned ? 1 : 0
                    border.color: Theme.alpha(Theme.accent, 0.45)
                    Behavior on color { enabled: Theme.motion; ColorAnimation { duration: 110 } }

                    RowLayout {
                        x: Theme.sp(8); y: 0
                        width: parent.width - Theme.sp(12)
                        height: parent.height
                        spacing: Theme.sp(4)

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            RowLayout {
                                anchors.fill: parent
                                spacing: Theme.sp(6)
                                Icon {
                                    name: clipRow.justCopied ? "check" : (clipRow.isPinned ? "pin" : "copy")
                                    size: Theme.sp(14)
                                    color: clipRow.justCopied ? Theme.good : (clipRow.isPinned ? Theme.accent : Theme.muted)
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: clipRow.preview
                                    font.weight: clipRow.isPinned ? Font.Medium : Font.Normal
                                }
                            }

                            MouseArea {
                                id: copyMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    v.lastCopiedText = clipRow.rawText;
                                    copiedReset.restart();
                                    Clipboard.copy(clipRow.rawText);
                                }
                            }
                        }

                        IconButton {
                            id: pinBtn
                            icon: "pin"
                            implicitWidth: Theme.sp(24)
                            implicitHeight: Theme.sp(24)
                            active: clipRow.isPinned
                            color: active ? Theme.accent : (hovered ? Theme.chipHover : "transparent")
                            iconColor: active ? Theme.accentText : Theme.muted
                            onClicked: Clipboard.togglePin(clipRow.rawText)
                        }

                        IconButton {
                            id: rmBtn
                            icon: "close"
                            implicitWidth: Theme.sp(24)
                            implicitHeight: Theme.sp(24)
                            color: hovered ? Theme.chipHover : "transparent"
                            iconColor: hovered ? Theme.bad : Theme.muted
                            onClicked: Clipboard.remove(clipRow.rawText)
                        }
                    }
                }
            }
        }
    }
}
