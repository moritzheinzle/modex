import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import ".."

// System status as rings: CPU load, memory, disk and (when there is one) battery.
WidgetBase {
    id: w
    kind: "system"
    property var wd: ({})
    readonly property var items: {
        const d = wd, a = [
            { n: "CPU", v: Math.min(1, (d.load1 || 0) / Math.max(1, d.cpuCount || 1)), t: Math.round(Math.min(1, (d.load1 || 0) / Math.max(1, d.cpuCount || 1)) * 100) + "%", sub: "load " + (d.load1 || 0).toFixed(2), c: Theme.accent },
            { n: "Memory", v: (d.ramPct || 0) / 100, t: Math.round(d.ramPct || 0) + "%", sub: (d.ramUsedGb || 0).toFixed(1) + " / " + (d.ramTotalGb || 0).toFixed(0) + " GB", c: Theme.warn },
            { n: "Disk", v: (d.diskPct || 0) / 100, t: Math.round(d.diskPct || 0) + "%", sub: (d.diskUsedGb || 0).toFixed(0) + " / " + (d.diskTotalGb || 0).toFixed(0) + " GB", c: Theme.good }];
        if (d.hasBattery) a.push({ n: "Battery", v: (d.batteryPct || 0) / 100, t: Math.round(d.batteryPct || 0) + "%", sub: d.batteryStatus || "", c: (d.batteryPct || 0) < 15 ? Theme.bad : Theme.good, bolt: (d.batteryStatus || "") === "Charging" });
        return a;
    }
    implicitHeight: Theme.sp(150)
    Row { id: rr; anchors.horizontalCenter: parent.horizontalCenter; y: Theme.s3; spacing: Theme.s4
        Repeater { model: w.items
            Column { required property var modelData; spacing: Theme.s1; width: Theme.sp(64)
                Ring { width: Theme.sp(60); height: width; thickness: Theme.sp(6); value: modelData.v; color: modelData.c; anchors.horizontalCenter: parent.horizontalCenter
                    Label { anchors.centerIn: parent; text: modelData.t; font.weight: Font.DemiBold; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; visible: !modelData.bolt }
                    Glyph { anchors.centerIn: parent; visible: !!modelData.bolt; text: ""; color: Theme.good; font.pixelSize: Theme.fsBig } }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.n; font.pixelSize: Theme.fsSmall; font.weight: Font.DemiBold }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.sub; color: Theme.muted; font.pixelSize: Theme.fsXs } } } }
    Label { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.s2; color: Theme.muted; font.pixelSize: Theme.fsSmall
        text: "Up " + Math.floor((wd.uptimeSec || 0) / 3600) + " h " + Math.floor(((wd.uptimeSec || 0) % 3600) / 60) + " min  ·  " + (wd.cpuCount || 1) + " cores" }
}
