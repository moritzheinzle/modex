import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    spacing: Theme.sp(8)
    RowLayout { width: parent.width; spacing: Theme.sp(8)
        IconButton { icon: Sys.volGlyph; active: Sys.muted; onClicked: Sys.toggleMute() }
        Slider { Layout.fillWidth: true; value: Sys.volume; onMoved: v => Sys.setVolume(v) }
        Label { text: Math.round(Sys.volume * 100) + "%"; Layout.preferredWidth: Theme.sp(34); horizontalAlignment: Text.AlignRight } }
    Label { width: parent.width; text: Sys.sinkName !== "" ? Sys.sinkName : "No output"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
}
