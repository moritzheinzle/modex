pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../core"

Singleton {
    id: root
    readonly property var bat: UPower.displayDevice
    readonly property bool ready: bat !== null && bat.ready && bat.isPresent && bat.isLaptopBattery
    readonly property string reason: ready ? "" : "No battery"
    readonly property int pct: ready ? Math.round(bat.percentage * 100) : 0
    readonly property bool charging: ready && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged)
    readonly property real secs: ready ? (charging ? bat.timeToFull : bat.timeToEmpty) : 0
    property bool _init: false
    property bool lowShown: false
    Timer { interval: 2000; running: true; onTriggered: root._init = true }
    onChargingChanged: if (_init && ready) { Bus.gauge("battery", pct / 100); Bus.notice(charging ? "Plugged in" : "On battery", pct + " %"); }
    onPctChanged: if (_init && ready && pct <= 15 && !charging && !lowShown) { lowShown = true; Bus.gauge("battery", pct / 100); Bus.notice("Battery low", pct + " %"); }
    function text() {
        if (!ready) return reason;
        const h = Math.floor(secs / 3600), m = Math.round((secs % 3600) / 60);
        return pct + " %" + (charging ? ", charging" : "") + (secs > 0 && secs < 172800 ? ", " + (h > 0 ? h + " h " : "") + m + " min" : "");
    }
}
