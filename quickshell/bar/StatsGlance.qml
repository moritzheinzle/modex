import QtQuick
import "../core"
import "../services"
import "../components"
import "../shared/ui"

// Live CPU, memory and temperature beside the workspaces. level 0: CPU history, both percentages, temperature;
// 1: CPU history and percentage with a memory bar; 2 and up: small upright bars.
Item {
    id: g
    property int level: 0
    implicitWidth: row.implicitWidth
    implicitHeight: Theme.sp(20)
    function tone(v, hi) { return v > hi ? Theme.warn : Theme.accent; }
    readonly property color tempTone: Sys.temp > 85 ? Theme.bad : Sys.temp > 70 ? Theme.warn : Theme.accent
    component Num: Label { width: Theme.sp(30); font.pixelSize: Theme.fsSmall; font.weight: Font.Medium; font.features: { "tnum": 1 }; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter }
    component Up: Bar { width: Theme.sp(5); height: Theme.sp(16); vertical: true; ink: Theme.text; animate: Theme.motion; anchors.verticalCenter: parent.verticalCenter }
    Row {
        id: row; anchors.centerIn: parent; height: parent.height
        Row { visible: g.level < 2; spacing: Theme.sp(6); height: parent.height
            Spark { width: Theme.sp(34); height: Theme.sp(16); values: Sys.cpuHist; count: 24; color: g.tone(Sys.cpu, 85); anchors.verticalCenter: parent.verticalCenter }
            Num { text: Sys.cpu + "%" } }
        Row { visible: g.level === 0; leftPadding: Theme.sp(12); spacing: Theme.sp(4); height: parent.height
            Icon { name: "ram"; size: Theme.sp(14); color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
            Num { text: Sys.ram + "%" } }
        Row { visible: g.level === 0 && Sys.hasTemp; leftPadding: Theme.sp(8); height: parent.height
            Num { width: Theme.sp(28); horizontalAlignment: Text.AlignRight; text: Sys.temp + "°"; color: Sys.temp > 70 ? g.tempTone : Theme.muted } }
        Row { visible: g.level === 1; leftPadding: Theme.sp(8); height: parent.height; Up { value: Sys.ram / 100; fill: g.tone(Sys.ram, 85) } }
        Row { visible: g.level >= 2; spacing: Theme.sp(6); height: parent.height
            Up { value: Sys.cpu / 100; fill: g.tone(Sys.cpu, 85) }
            Up { value: Sys.ram / 100; fill: g.tone(Sys.ram, 85) }
            Up { visible: Sys.hasTemp; value: (Sys.temp - 30) / 70; fill: g.tempTone } }
    }
}
