import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import "../../components"
import "../../shared/ui"

// The performance panel: processor history and cores, memory, disk, temperature, battery power and the busiest processes.
Item {
    id: v
    property var screenObj
    property real capH: Theme.sp(520)
    readonly property var d: Sys.detail
    implicitWidth: Theme.sp(400 * Settings.islandScale)
    implicitHeight: Math.min(capH, col.implicitHeight + Theme.s3 * 2)
    function tone(x, hi) { return x > hi ? Theme.warn : Theme.accent; }
    component Card: Rectangle { default property alias inner: holder.data; Layout.fillWidth: true; implicitHeight: holder.childrenRect.height + Theme.sp(20)
        radius: Theme.radius * 0.8; color: Theme.chip
        Item { id: holder; x: Theme.sp(10); y: Theme.sp(10); width: parent.width - Theme.sp(20) } }
    component Head: RowLayout { property string name; property string val; width: parent ? parent.width : 0
        Title { text: parent.name; Layout.fillWidth: true }
        Label { text: parent.val; font.pixelSize: Theme.fsSmall; font.weight: Font.DemiBold; font.features: { "tnum": 1 }; elide: Text.ElideNone } }
    component Meter: Column { id: mt; property string name; property string val; property real frac; property color fill: Theme.accent; spacing: Theme.sp(5)
        Head { width: mt.width; name: mt.name; val: mt.val }
        Bar { width: mt.width; height: Theme.sp(8); value: mt.frac; fill: mt.fill; ink: Theme.text; animate: Theme.motion } }
    Flickable { x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; height: v.implicitHeight - Theme.s3 * 2; clip: true
        contentWidth: width; contentHeight: col.implicitHeight; boundsBehavior: Flickable.StopAtBounds
        ColumnLayout { id: col; width: parent.width; spacing: Theme.sp(8)
            Card {
                Column { width: parent.width; spacing: Theme.sp(8)
                    Head { name: "Processor"; val: Sys.cpu + "%" + (v.d ? "   load " + v.d.load.map(x => Number(x).toFixed(2)).join("  ") : "") }
                    Spark { width: parent.width; height: Theme.sp(46); values: Sys.cpuHist; color: v.tone(Sys.cpu, 85) }
                    // one upright bar per core
                    Row { id: cores; width: parent.width; height: Theme.sp(26)
                        readonly property var list: v.d ? v.d.cores.slice(0, 64) : []
                        spacing: list.length > 32 ? 1 : Theme.sp(3)
                        Repeater { model: cores.list.length
                            Bar { required property int index; vertical: true; height: cores.height; ink: Theme.text; animate: Theme.motion
                                width: (cores.width - (cores.list.length - 1) * cores.spacing) / cores.list.length; radius: Math.min(3, width / 2)
                                value: cores.list[index] / 100; fill: v.tone(cores.list[index], 85) } } } }
                RiseIn { order: 0 } }
            Card {
                Column { width: parent.width; spacing: Theme.sp(9)
                    Meter { width: parent.width; name: "Memory"; frac: Sys.ram / 100; fill: v.tone(Sys.ram, 85); val: Sys.ramUsedGb.toFixed(1) + " / " + Sys.ramTotalGb.toFixed(1) + " GB" }
                    Meter { width: parent.width; visible: v.d !== null && v.d.swap.swapTotal > 0.01; name: "Swap"; frac: visible ? v.d.swap.swapUsed / v.d.swap.swapTotal : 0
                        val: visible ? v.d.swap.swapUsed.toFixed(1) + " / " + v.d.swap.swapTotal.toFixed(1) + " GB" : "" }
                    Meter { width: parent.width; name: "Disk (/)"; frac: Sys.disk / 100; fill: v.tone(Sys.disk, 90); val: Sys.diskUsedGb.toFixed(0) + " / " + Sys.diskTotalGb.toFixed(0) + " GB" }
                    Meter { width: parent.width; visible: Sys.hasTemp; name: "Temperature"; frac: Sys.temp / 100; fill: Sys.temp > 85 ? Theme.bad : v.tone(Sys.temp, 70); val: Sys.temp + " °C" }
                    Head { width: parent.width; visible: Sys.hasBattery; name: Sys.charging ? "Charging" : "Battery power"
                        val: Sys.batteryPct + "%" + (Math.abs(Sys.batteryWatts) > 0.1 ? "   " + Math.abs(Sys.batteryWatts).toFixed(1) + " W" : "") } }
                RiseIn { order: 1 } }
            Card {
                Column { width: parent.width; spacing: Theme.sp(4)
                    RowLayout { width: parent.width
                        Title { text: "Top processes"; Layout.fillWidth: true }
                        Title { text: "CPU"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight }
                        Title { text: "Memory"; Layout.preferredWidth: Theme.sp(70); horizontalAlignment: Text.AlignRight } }
                    Repeater { model: 5
                        RowLayout { required property int index; readonly property var p: v.d && v.d.procs[index] ? v.d.procs[index] : null; width: parent.width; height: Theme.sp(20)
                            Label { Layout.fillWidth: true; text: parent.p ? String(parent.p.name) : (index === 0 ? "Measuring…" : ""); textFormat: Text.PlainText; font.pixelSize: Theme.fsSmall }
                            Label { Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; text: parent.p ? Number(parent.p.cpu).toFixed(0) + "%" : ""; font.pixelSize: Theme.fsSmall; font.features: { "tnum": 1 } }
                            Label { Layout.preferredWidth: Theme.sp(70); horizontalAlignment: Text.AlignRight; text: parent.p ? Math.round(Number(parent.p.mem)) + " MB" : ""; color: Theme.muted; font.pixelSize: Theme.fsSmall; font.features: { "tnum": 1 } } } } }
                RiseIn { order: 2 } }
        }
    }
}
