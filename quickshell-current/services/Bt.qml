pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../core"

Singleton {
    id: root
    readonly property bool fake: Quickshell.env("MODEX_TEST") === "1"
    readonly property var adapter: fake ? null : Bluetooth.defaultAdapter
    readonly property bool ready: fake || !!adapter
    readonly property string reason: ready ? "" : "No Bluetooth adapter"
    property bool fakeOn: true
    property var fakeDevices: [{ name: "Sample Headphones", connected: true, battery: 74 }]
    readonly property bool on: fake ? fakeOn : !!(adapter && adapter.enabled)
    readonly property var devices: {
        if (fake) return fakeOn ? fakeDevices : [];
        if (!adapter || !adapter.devices || !adapter.devices.values) return [];
        return adapter.devices.values
            .filter(d => d && (d.connected || d.paired))
            .map(d => ({
                name: d.name || d.address || "Bluetooth device",
                connected: !!d.connected,
                battery: (d.batteryAvailable && typeof d.battery === "number" && isFinite(d.battery)) ? Math.round(d.battery * 100) : -1,
                dev: d
            }))
            .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name));
    }
    readonly property int connected: devices.filter(d => d.connected).length
    function setOn(v) { if (fake) fakeOn = !!v; else if (adapter) adapter.enabled = !!v; }
    function toggle(d) {
        if (!d) return;
        if (fake) { fakeDevices = fakeDevices.map(x => x.name === d.name ? Object.assign({}, x, { connected: !x.connected }) : x); return; }
        if (d.dev) d.dev.connected = !d.dev.connected;
    }
}
