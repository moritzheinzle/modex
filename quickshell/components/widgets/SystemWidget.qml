import QtQuick
import "../../core"
import "../../services"
import ".."

// System status as four thin rings with labels: CPU load, memory, disk and (when there is one) battery.
WidgetBase {
    id: w
    kind: "system"
    property var wd: ({})
    readonly property var items: {
        const d = wd, a = [
            { n: "CPU", v: Math.min(1, (d.load1 || 0) / Math.max(1, d.cpuCount || 1)), t: Math.round(Math.min(1, (d.load1 || 0) / Math.max(1, d.cpuCount || 1)) * 100) + "%", sub: "load " + (d.load1 || 0).toFixed(2) },
            { n: "Memory", v: (d.ramPct || 0) / 100, t: Math.round(d.ramPct || 0) + "%", sub: (d.ramUsedGb || 0).toFixed(1) + " / " + (d.ramTotalGb || 0).toFixed(0) + " GB" },
            { n: "Disk", v: (d.diskPct || 0) / 100, t: Math.round(d.diskPct || 0) + "%", sub: (d.diskUsedGb || 0).toFixed(0) + " / " + (d.diskTotalGb || 0).toFixed(0) + " GB" }];
        if (d.hasBattery) a.push({ n: "Battery", v: (d.batteryPct || 0) / 100, t: Math.round(d.batteryPct || 0) + "%", sub: d.batteryStatus || "", bad: (d.batteryPct || 0) < 15 });
        return a;
    }
    implicitHeight: Theme.sp(116)
    Row { anchors.fill: parent
        Repeater { model: w.items
            Column { required property var modelData; width: w.width / Math.max(1, w.items.length); spacing: Theme.sp(4)
                Ring { width: Theme.sp(56); height: width; thickness: Theme.sp(2); value: modelData.v; color: modelData.bad ? Theme.bad : Theme.accent; track: w.hair; animate: false; anchors.horizontalCenter: parent.horizontalCenter
                    Label { anchors.centerIn: parent; text: modelData.t; font.pixelSize: w.fsLabel + 1; elide: Text.ElideNone } }
                Item { width: 1; height: Theme.sp(4) }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.n; font.pixelSize: w.fsLabel }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.sub; color: Theme.muted; font.pixelSize: w.fsMicro } } } }
}
