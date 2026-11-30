import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Column {
    id: v
    spacing: Theme.sp(6)
    component Meter: ColumnLayout {
        property string name; property int pct; property string extra: ""
        width: v.width; spacing: Theme.sp(3)
        RowLayout { Layout.fillWidth: true
            Label { text: name; color: Theme.muted; font.pixelSize: Theme.fsSmall }
            Item { Layout.fillWidth: true }
            Label { text: extra !== "" ? extra : pct + "%"; font.pixelSize: Theme.fsSmall } }
        Rectangle { Layout.fillWidth: true; height: Theme.sp(5); radius: height / 2; color: Theme.chipHover
            Rectangle { width: parent.width * Math.min(1, pct / 100); height: parent.height; radius: parent.radius
                color: pct > 90 ? Theme.bad : pct > 75 ? Theme.warn : Theme.accent
                Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.dur } } } }
    }
    Meter { name: "CPU"; pct: Sys.cpu }
    Item { width: v.width; height: Theme.sp(28); visible: Sys.cpuHist.length > 1
        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: Theme.accent; strokeWidth: 1.5; fillColor: "transparent"
                PathPolyline { path: Sys.cpuHist.map((p, i) => Qt.point(i * (v.width / 29), Theme.sp(28) * (1 - p / 100))) } } } }
    Meter { name: "Memory"; pct: Sys.ram; extra: Sys.ramUsedGb.toFixed(1) + " / " + Sys.ramTotalGb.toFixed(1) + " GB" }
    Meter { visible: Sys.hasBattery; name: "Battery"; pct: Sys.batteryPct }
}
