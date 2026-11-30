import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    spacing: Theme.sp(6)
    function dur(s) { const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60); return h > 0 ? h + " h " + m + " min" : m + " min"; }
    Label { font.weight: Font.DemiBold; font.pixelSize: Theme.fsBig; text: Sys.hasBattery ? Sys.batteryPct + "%" : "No battery" }
    Rectangle { visible: Sys.hasBattery; width: parent.width; height: Theme.sp(6); radius: height / 2; color: Theme.chipHover
        Rectangle { width: parent.width * Sys.batteryPct / 100; height: parent.height; radius: parent.radius; color: Sys.batteryPct < 15 && !Sys.charging ? Theme.bad : Sys.charging ? Theme.good : Theme.accent } }
    Label { visible: Sys.hasBattery; width: parent.width; color: Theme.muted; font.pixelSize: Theme.fsSmall
        text: (Sys.charging ? "Charging" : "On battery") + (Sys.batterySecs > 0 ? ", " + dur(Sys.batterySecs) + (Sys.charging ? " to full" : " left") : "") + (Math.abs(Sys.batteryWatts) > 0.1 ? ", " + Math.abs(Sys.batteryWatts).toFixed(1) + " W" : "") }
}
