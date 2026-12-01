import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"

// Expanded media activity: art, title, artist, seek bar and transport.
Item {
    id: c
    implicitWidth: Theme.sp(390 * Settings.islandScale)
    implicitHeight: Theme.sp(128)
    Component.onCompleted: { Media.watchers++; Media.sample(); }
    Component.onDestruction: Media.watchers--
    RowLayout { x: Theme.sp(16); y: Theme.sp(14); width: parent.width - Theme.sp(32); spacing: Theme.sp(14)
        Rectangle { Layout.preferredWidth: Theme.sp(68); Layout.preferredHeight: Theme.sp(68); radius: Theme.sp(14); color: Theme.chip; clip: true
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 160; visible: status === Image.Ready }
            Icon { anchors.centerIn: parent; name: "music"; size: Theme.sp(26); color: Theme.muted; visible: Media.art === "" } }
        ColumnLayout { Layout.fillWidth: true; spacing: Theme.sp(2)
            Label { Layout.fillWidth: true; text: Media.title; font.weight: Font.DemiBold; font.pixelSize: Theme.fs + 3 }
            Label { Layout.fillWidth: true; text: Media.artist; color: Theme.muted }
            Slider { Layout.fillWidth: true; Layout.topMargin: Theme.sp(4); value: Media.position; from: 0; to: Math.max(1, Media.length); step: 0.02
                onMoved: x => Media.seek(x / Math.max(1, Media.length)) }
            Row { Layout.alignment: Qt.AlignHCenter; spacing: Theme.sp(10)
                IconButton { icon: "previous"; onClicked: Media.prev() }
                IconButton { icon: Media.playing ? "pause" : "play"; active: true; onClicked: Media.toggle() }
                IconButton { icon: "next"; onClicked: Media.next() } }
        }
    }
}
