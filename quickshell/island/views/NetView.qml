import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import "../../components"
import "../../components/kit"

// Network: what you are connected to, the Wi-Fi switch and the strongest networks. Names and percentages live here, not on the bar.
Item {
    id: v
    property var screenObj
    readonly property bool on: Connect.fake || Sys.wifiOn
    readonly property string name: Connect.fake ? "Sample Home" : (Sys.netUp ? Sys.netName : "Not connected")
    readonly property int sig: Connect.fake ? 82 : Sys.netSignal
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    Component.onCompleted: Connect.refreshWifi()
    ColumnLayout {
        id: col
        x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s2
        Hero { Layout.fillWidth: true; icon: Sys.netKind === "ethernet" && !Connect.fake ? "ethernet" : "wifi:3"; title: v.on ? v.name : "Wi-Fi is off"
            sub: !v.on ? "Switch it on below" : ((Connect.fake || Sys.netUp) ? (Sys.netKind === "ethernet" && !Connect.fake ? "Ethernet" : "Signal " + v.sig + "%") : "Pick a network")
            value: v.on && v.sig > 0 ? v.sig + "%" : ""; tone: v.on && (Connect.fake || Sys.netUp) ? Theme.accent : Theme.muted
            RiseIn { order: 0; scaleFrom: 0.9 } }
        RowLayout { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(30)
            Label { text: "Wi-Fi"; Layout.fillWidth: true; font.weight: Font.Medium }
            Toggle { checked: v.on; onToggled: c => { if (!Connect.fake) Sys.setWifi(c); } }
            RiseIn { order: 1 } }
        Title { visible: v.on && Connect.networks.length > 0; text: Connect.scanning ? "Scanning" : "Networks"; RiseIn { order: 2 } }
        Repeater { model: v.on ? Connect.networks.slice(0, 4) : []
            Rectangle { required property var modelData; required property int index
                Layout.fillWidth: true; implicitHeight: Theme.sp(36); radius: Theme.corner(height)
                color: modelData.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : (nm.containsMouse ? Theme.chipHover : Theme.chip)
                RowLayout { anchors.fill: parent; anchors.leftMargin: Theme.s3; anchors.rightMargin: Theme.s3; spacing: Theme.s2
                    Icon { name: "wifi"; level: modelData.signal > 75 ? 3 : modelData.signal > 50 ? 2 : modelData.signal > 25 ? 1 : 0; color: modelData.active ? Theme.accent : Theme.text; size: Theme.sp(16) }
                    Label { Layout.fillWidth: true; text: modelData.ssid; font.weight: modelData.active ? Font.DemiBold : Font.Normal }
                    Icon { visible: modelData.secure; name: "lock"; size: Theme.sp(14); color: Theme.muted }
                    Label { text: modelData.active ? "Connected" : modelData.signal + "%"; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
                MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { if (modelData.active) return; if (modelData.secure && !modelData.known && Connect.knownNames.indexOf(modelData.ssid) < 0) { Island.setCcPage("wifi"); Ui.pinned = true; } else Connect.connectWifi(modelData.ssid, ""); } }
                RiseIn { order: 3 + index } } }
        Btn { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(30); onClicked: { Island.setCcPage("wifi"); Ui.pinned = true; }
            Label { anchors.centerIn: parent; text: "All networks and passwords"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
            RiseIn { order: 7 } }
    }
}
