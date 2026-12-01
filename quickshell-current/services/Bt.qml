pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../core"

Singleton {
    id: root
    readonly property bool fake: Quickshell.env("MODEX_TEST") === "1"
    readonly property var adapter: fake ? null : Bluetooth.defaultAdapter
    readonly property bool ready: fake || adapter !== null
    readonly property string reason: ready ? "" : "No Bluetooth adapter"
    property bool fakeOn: true
    readonly property bool on: fake ? fakeOn : (adapter !== null && adapter.enabled)
    readonly property var devices: fake ? [{ name: "Sample Headphones", connected: true, battery: 74 }] :
        (adapter ? adapter.devices.values.filter(d => d.connected || d.paired).map(d => ({ name: d.name || d.address, connected: d.connected, battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1, dev: d })) : [])
    readonly property int connected: devices.filter(d => d.connected).length
    function setOn(v) { if (fake) fakeOn = v; else if (adapter) adapter.enabled = v; }
    function toggle(d) { if (d.dev) d.dev.connected = !d.dev.connected; }
}
