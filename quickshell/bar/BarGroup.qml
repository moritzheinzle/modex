import QtQuick
import "../core"
import "../services"
import "../components"

// One side group of the bar (left or right) drawn on the shared glass surface.
GlassSurface {
    id: g
    required property var host          // the BarWindow
    property var ids: []
    property bool isRight: false
    readonly property bool islands: host.islands
    readonly property bool resting: host.hair && !host.revealed
    readonly property real want: row.implicitWidth + (host.frame || host.style === "strip" ? Theme.sp(10) : Theme.sp(islands ? 16 : 10)) * 2
    readonly property bool boxed: host.style === "tabs" || islands || host.hair || (host.style === "strip" && hh.hovered)
    plate: boxed && !resting
    shadowOn: islands
    tint: Theme.surface
    y: host.top
    height: host.shapeH
    width: ids.length === 0 ? 0 : (resting ? host.width * 0.33 : want)
    x: isRight ? host.width - width - host.side : host.side
    radius: islands ? Math.min(Theme.sp(26), height / 2) : Theme.radius
    tl: islands ? radius : 0
    tr: islands ? radius : 0
    br: isRight ? (islands ? radius : 0) : host.r
    bl: isRight ? host.r : (islands ? radius : 0)
    Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
    Behavior on height { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
    HoverHandler { id: hh }

    // hairline resting state: workspace segments / battery fill
    Item {
        anchors.fill: parent; visible: g.resting
        Rectangle { anchors.fill: parent; color: Theme.chip }
        Row { visible: !g.isRight; anchors.fill: parent
            Repeater { model: Niri.wsFor(g.host.scr.name)
                Rectangle { required property var modelData
                    width: parent.width / Math.max(1, Niri.wsFor(g.host.scr.name).length); height: parent.height; color: modelData.is_active ? Theme.accent : Niri.winsFor(modelData.id).length > 0 ? Theme.muted : "transparent" } } }
        Rectangle { visible: g.isRight && Sys.hasBattery; anchors.right: parent.right; height: parent.height; width: parent.width * Sys.batteryPct / 100; color: Sys.batteryPct < 15 ? Theme.bad : Theme.accent }
    }
    ModuleRow { id: row; anchors.centerIn: parent; ids: g.ids; screenObj: g.host.scr; visible: !g.resting }
}
