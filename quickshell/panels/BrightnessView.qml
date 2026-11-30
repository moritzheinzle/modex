import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    spacing: Theme.sp(8)
    Component.onCompleted: Sys.readBright()
    RowLayout { visible: Sys.brightAvail; width: parent.width; spacing: Theme.sp(8)
        Glyph { text: ""; color: Theme.muted }
        Slider { Layout.fillWidth: true; value: Sys.brightness; onMoved: v => Sys.setBrightness(v) }
        Label { text: Math.round(Sys.brightness * 100) + "%"; Layout.preferredWidth: Theme.sp(34); horizontalAlignment: Text.AlignRight } }
    Label { visible: !Sys.brightAvail; width: parent.width; text: "brightnessctl not available"; color: Theme.muted }
}
