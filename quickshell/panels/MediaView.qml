import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    id: v
    spacing: Theme.sp(8)
    Component.onCompleted: { Media.watchers++; Media.sample(); }
    Component.onDestruction: Media.watchers--
    Label { visible: !Media.has; width: parent.width; text: "Nothing playing"; color: Theme.muted }
    RowLayout {
        visible: Media.has; width: parent.width; spacing: Theme.sp(10)
        Rectangle { Layout.preferredWidth: Theme.sp(48); Layout.preferredHeight: Theme.sp(48); radius: Theme.radius * 0.5; color: Theme.chip; clip: true
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 96; visible: status === Image.Ready }
            Icon { anchors.centerIn: parent; name: "music"; color: Theme.muted; visible: Media.art === ""; size: Theme.sp(16) } }
        ColumnLayout { Layout.fillWidth: true; spacing: 0
            Label { Layout.fillWidth: true; text: Media.title; font.weight: Font.DemiBold }
            Label { Layout.fillWidth: true; text: Media.artist; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
    }
    Slider { visible: Media.has && Media.length > 0; width: parent.width; value: Media.position; from: 0; to: Math.max(1, Media.length); step: 0.02; onMoved: x => Media.seek(x / Math.max(1, Media.length)) }
    Row { visible: Media.has; anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.sp(8)
        IconButton { icon: "previous"; onClicked: Media.prev() }
        IconButton { icon: Media.playing ? "pause" : "play"; active: true; onClicked: Media.toggle() }
        IconButton { icon: "next"; onClicked: Media.next() } }
}
