import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    spacing: Theme.sp(8)
    RowLayout { width: parent.width
        ColumnLayout { Layout.fillWidth: true; spacing: 0
            Label { Layout.fillWidth: true; font.weight: Font.DemiBold; text: Sys.netUp ? (Sys.netName !== "" ? Sys.netName : "Connected") : "Not connected" }
            Label { Layout.fillWidth: true; color: Theme.muted; font.pixelSize: Theme.fsSmall
                text: Sys.netKind === "wifi" ? "Wi-Fi, signal " + Sys.netSignal + "%" : Sys.netKind === "ethernet" ? "Ethernet" : (Sys.wifiOn ? "Wi-Fi on" : "Wi-Fi off") } }
        Toggle { checked: Sys.wifiOn; onToggled: c => Sys.setWifi(c) } }
    Rectangle { visible: Sys.netKind === "wifi"; width: parent.width; height: Theme.sp(5); radius: height / 2; color: Theme.chipHover
        Rectangle { width: parent.width * Sys.netSignal / 100; height: parent.height; radius: parent.radius; color: Theme.accent } }
}
