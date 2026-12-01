import QtQuick
import "../core"
import "../services"
import "../ui"

// Right edge: sound and brightness, quick toggles, Wi-Fi, Bluetooth, battery. One flat column, no cards in cards.
Item {
    id: p
    property var field; property var slot; property int idx
    Component.onCompleted: { Bus.wantBrightness = true; Bus.wantNetwork = true; Bus.wantBluetooth = true; }
    Component.onDestruction: { Bus.wantBrightness = false; Bus.wantNetwork = false; Bus.wantBluetooth = false; }
    Flickable {
        id: fl; x: 8; y: 10; width: parent.width - 16; height: parent.height - 20
        contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column { id: col; width: fl.width; spacing: 4
            Head { x: 8; text: "SOUND" }
            CSlider { width: col.width; field: p.field; icon: Audio.muted || Audio.volume <= 0 ? "volume-mute" : "volume"; value: Audio.muted ? 0 : Audio.volume; visible: Audio.ready; onMoved: v => Audio.setVolume(v) }
            CText { x: 8; visible: !Audio.ready; text: Audio.reason; color: Pal.muted; px: 12 }
            CText { x: 8; visible: Audio.ready; text: Audio.name; px: 12; color: Pal.muted; maxW: col.width - 16 }
            CSlider { width: col.width; field: p.field; icon: "sun"; value: Bright.value; visible: Bright.ready; onMoved: v => Bright.set(v) }
            CText { x: 8; visible: !Bright.ready; text: Bright.reason; color: Pal.muted; px: 12 }
            Item { width: 1; height: 6 }
            Grid { columns: 2; spacing: 4; width: col.width
                Row1 { width: (col.width - 4) / 2; icon: Net.wifiOn ? "wifi" : "wifi-off"; label: "Wi-Fi"; active: Net.wifiOn; onClicked: Net.setWifi(!Net.wifiOn) }
                Row1 { width: (col.width - 4) / 2; icon: "bluetooth"; label: "Bluetooth"; active: Bt.on; dim: !Bt.ready; onClicked: Bt.setOn(!Bt.on) }
                Row1 { width: (col.width - 4) / 2; icon: Audio.micMuted ? "mic-off" : "mic"; label: "Microphone"; active: !Audio.micMuted; onClicked: Audio.toggleMic() }
                Row1 { width: (col.width - 4) / 2; icon: "bell"; label: "Quiet"; active: Notifs.dnd; onClicked: Notifs.dnd = !Notifs.dnd }
            }
            Item { width: 1; height: 6 }
            Head { x: 8; text: Net.up ? "WI-FI  " + Net.name.toUpperCase() : "WI-FI" }
            CText { x: 8; visible: !Net.ready; text: Net.reason; color: Pal.muted; px: 12 }
            Repeater { model: Net.networks.slice(0, 4)
                Row1 { required property var modelData; width: col.width; icon: "wifi"; label: modelData.ssid; sub: modelData.active ? "connected" : (modelData.secure ? "saved only" : "open"); active: modelData.active; dim: modelData.secure && !modelData.active
                    onClicked: if (!modelData.active) Net.connect(modelData.ssid) } }
            CText { x: 8; visible: Net.error !== ""; text: Net.error; color: Pal.bad; px: 12; maxW: col.width - 16 }
            Head { x: 8; visible: Bt.devices.length > 0; text: "BLUETOOTH" }
            Repeater { model: Bt.devices.slice(0, 3)
                Row1 { required property var modelData; width: col.width; icon: "bluetooth"; label: modelData.name; sub: modelData.connected ? (modelData.battery >= 0 ? modelData.battery + " %" : "connected") : "paired"; active: modelData.connected; onClicked: Bt.toggle(modelData) } }
            Head { x: 8; visible: Power.ready; text: "BATTERY" }
            Row1 { width: col.width; visible: Power.ready; icon: Power.charging ? "bolt" : "battery"; label: Power.text(); tone: Power.pct <= 15 && !Power.charging ? Pal.bad : Pal.text }
        }
    }
}
