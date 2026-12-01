pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../core"

Singleton {
    id: root
    readonly property var bat: UPower.displayDevice
    readonly property bool ready: !!(bat && bat.ready && bat.isPresent && bat.isLaptopBattery)
    readonly property string reason: ready ? "" : "No battery"
    readonly property int pct: (ready && bat && typeof bat.percentage === "number" && isFinite(bat.percentage)) ? Math.max(0, Math.min(100, Math.round(bat.percentage * 100))) : 0
    readonly property bool charging: !!(ready && bat && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.FullyCharged))
    readonly property real secs: {
        if (!ready || !bat) return 0;
        const v = charging ? bat.timeToFull : bat.timeToEmpty;
        return (typeof v === "number" && isFinite(v) && v > 0) ? v : 0;
    }
    property bool _init: false
    property bool lowShown: false
    Timer { interval: 2000; running: true; onTriggered: root._init = true }
    onChargingChanged: if (_init && ready) { Bus.gauge("battery", pct / 100); Bus.notice(charging ? "Plugged in" : "On battery", pct + " %"); }
    onPctChanged: {
        if (!_init || !ready) return;
        if (pct <= 15 && !charging && !lowShown) { lowShown = true; Bus.gauge("battery", pct / 100); Bus.notice("Battery low", pct + " %"); }
        else if (pct > 20 || charging) lowShown = false;
    }
    function text() {
        if (!ready) return reason;
        const h = Math.floor(secs / 3600), m = Math.round((secs % 3600) / 60);
        return pct + " %" + (charging ? ", charging" : "") + (secs > 0 && secs < 172800 ? ", " + (h > 0 ? h + " h " : "") + m + " min" : "");
    }
}
