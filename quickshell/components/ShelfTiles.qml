import QtQuick
import "../core"
import "../services"

// Shelf tiles: thumbnails for images, glyphs for other files. Tiles drag out as files; the cross removes.
Flow {
    id: f
    property int tile: Theme.sp(58)
    spacing: Theme.sp(8)
    function isImage(u) { return /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(u); }
    function glyph(u) {
        if (/\.(mp4|mkv|webm|mov)$/i.test(u)) return "video";
        if (/\.(mp3|flac|ogg|wav|opus)$/i.test(u)) return "audio";
        if (/\.(zip|tar|gz|xz|7z|zst)$/i.test(u)) return "archive";
        if (/\.(pdf)$/i.test(u)) return "document";
        return "file";
    }
    Repeater {
        model: Shelf.items
        Rectangle {
            id: it
            required property string modelData
            width: f.tile; height: f.tile; radius: Theme.radius * 0.6; color: Theme.chip
            border.width: 1; border.color: Theme.rim
            Drag.active: dh.active; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.proposedAction: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": it.modelData + "\r\n" })
            DragHandler { id: dh; target: null }
            Image { anchors.fill: parent; anchors.margins: 1; visible: f.isImage(it.modelData) && status === Image.Ready; source: f.isImage(it.modelData) ? it.modelData : ""
                sourceSize.width: f.tile * 2; sourceSize.height: f.tile * 2; fillMode: Image.PreserveAspectCrop; asynchronous: true }
            Icon { anchors.centerIn: parent; anchors.verticalCenterOffset: -Theme.sp(6); visible: !(f.isImage(it.modelData)); name: f.glyph(it.modelData); size: Theme.sp(26); color: Theme.muted }
            Label { anchors.bottom: parent.bottom; anchors.bottomMargin: 3; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 8
                visible: !f.isImage(it.modelData); horizontalAlignment: Text.AlignHCenter; text: Shelf.name(it.modelData); font.pixelSize: Theme.sp(9); color: Theme.muted }
            Rectangle { anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 3; width: Theme.sp(16); height: width; radius: width / 2
                color: Theme.panel; opacity: hov.hovered ? 1 : 0
                Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 120 } }
                Icon { anchors.centerIn: parent; name: "close"; size: Theme.sp(12); check: "box" }
                TapHandler { onTapped: Shelf.remove(it.modelData) } }
            HoverHandler { id: hov }
        }
    }
}
