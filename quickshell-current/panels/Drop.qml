import QtQuick
import "../core"
import "../services"
import "../ui"

// The pocket while files are dragged in: drop to hold. (Files are never read or changed.)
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
    Item {
        x: 16; y: 12; width: parent.width - 32; height: 18
        Head { text: Pocket.items.length > 0 ? "POCKET  (" + Pocket.items.length + ")" : "POCKET" }
        CText {
            visible: Pocket.items.length > 0; x: parent.width - width; text: "Clear"; px: 11; color: Pal.muted; boxH: 18
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Pocket.clear() }
        }
    }
    Row {
        visible: Pocket.items.length === 0; x: 16; y: 42; spacing: 10
        Icon { y: 1; size: 18; name: "file"; color: da.containsDrag ? Pal.accent : Pal.muted }
        CText { text: da.containsDrag ? "Release to hold files" : "Drop files here to hold them"; color: da.containsDrag ? Pal.text : Pal.muted; px: 13; maxW: Math.max(40, p.width - 64) }
    }
    Flickable {
        visible: Pocket.items.length > 0
        x: 10; y: 34; width: parent.width - 20; height: Math.max(20, parent.height - 42)
        contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col; width: parent.width; spacing: 2
            Repeater {
                model: (Pocket.items || []).slice().reverse().slice(0, 4)
                Row1 { required property string modelData; width: col.width; icon: "file"; label: Pocket.name(modelData); sub: "open"; onClicked: Pocket.open(modelData); onRightClicked: Pocket.copyPath(modelData); onMiddleClicked: Pocket.remove(modelData) }
            }
        }
    }
    DropArea {
        id: da; anchors.fill: parent; keys: ["text/uri-list"]
        onDropped: d => { if (d.hasUrls) { d.acceptProposedAction(); Pocket.add(d.urls); } }
    }
}
