import QtQuick
import "../core"
import "../services"
import "../ui"

// The pocket while files are dragged in: drop to hold. (Files are never read or changed.)
Item {
    id: p
    property var field; property var slot; property int idx
    Head { x: 16; y: 14; text: "POCKET" }
    CText { x: 16; y: 44; text: Pocket.items.length > 0 ? Pocket.items.length + " held. Drop more to add." : "Drop files here to hold them"; color: Pal.muted; px: 13; maxW: parent.width - 32 }
    DropArea { anchors.fill: parent; keys: ["text/uri-list"]
        onDropped: d => { if (d.hasUrls) { d.acceptProposedAction(); Pocket.add(d.urls); } } }
}
