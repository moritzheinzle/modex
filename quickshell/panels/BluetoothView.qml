import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    spacing: Theme.sp(8)
    RowLayout { width: parent.width
        Label { Layout.fillWidth: true; font.weight: Font.DemiBold; text: Sys.btOn ? "Bluetooth on" : "Bluetooth off" }
        Toggle { checked: Sys.btOn; onToggled: c => Sys.setBt(c) } }
    Repeater { model: Sys.btDevices; Label { width: parent.width; text: modelData; color: Theme.muted } }
    Label { visible: Sys.btOn && Sys.btDevices.length === 0; text: "No connected devices"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
}
