import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"

// Top bar for one screen. Left and right corner groups; the centre belongs to the notch window.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string style: Settings.barStyle
    readonly property bool frame: style === "frame"
    readonly property bool islands: style === "islands"
    readonly property bool hair: style === "hairline"
    readonly property int top: islands ? Theme.sp(7) : 0
    readonly property bool hot: anyHover.hovered || Ui.openId !== "" || Ui.pinned
    property bool revealed: !hair
    onHotChanged: { if (hot) { hold.stop(); revealed = true; } else if (hair) hold.restart(); }
    onHairChanged: revealed = !hair
    Timer { id: hold; interval: 250; onTriggered: win.revealed = false }

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.bar + (islands ? Theme.sp(7) : 0)
    color: "transparent"
    exclusionMode: frame ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: frame ? Theme.bar : 0
    WlrLayershell.namespace: "modex-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property real shapeH: hair && !revealed ? Theme.sp(5) : Theme.bar
    readonly property real r: Math.min(Theme.radius, Theme.bar / 2 + 4)
    readonly property real pill: Math.min(Theme.radius, Theme.bar / 2)

    HoverHandler { id: anyHover }

    mask: Region {
        Region { item: bg }
        Region { item: leftShape }
        Region { item: rightShape }
    }

    BackgroundEffect.blurRegion: Theme.blur && style !== "strip" && !(hair && !revealed) ? blurShape : null
    Region { id: blurShape; Region { item: bg } Region { item: leftShape; radius: win.r } Region { item: rightShape; radius: win.r } }

    // frame / strip full-width background
    Item {
        id: bg
        width: win.frame || win.style === "strip" ? win.width : 0
        height: win.frame ? Theme.bar : 0
        Rectangle { visible: win.frame; anchors.fill: parent; color: Theme.surface }
    }
    Rectangle {
        visible: win.style === "strip"; width: win.width; height: Theme.bar + Theme.sp(6)
        gradient: Gradient { GradientStop { position: 0; color: Theme.surface } GradientStop { position: 1; color: "transparent" } }
    }
    Rectangle { visible: win.frame && Theme.rim.a > 0; y: Theme.bar - 1; width: win.width; height: 1; color: Theme.rim }

    component Group: Item {
        id: g
        property var ids: []
        property bool isRight: false
        readonly property real want: row.implicitWidth + (win.frame || win.style === "strip" ? Theme.sp(10) : Theme.sp(8)) * 2
        readonly property bool boxed: win.style === "tabs" || win.islands || win.hair || (win.style === "strip" && hov.hovered) 
        y: win.top
        height: win.shapeH
        width: ids.length === 0 ? 0 : (win.hair && !win.revealed ? win.width * 0.33 : want)
        x: isRight ? win.width - width - (win.islands ? Theme.sp(9) : 0) : (win.islands ? Theme.sp(9) : 0)
        clip: false
        Behavior on width { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
        HoverHandler { id: hov }
        TabShape {
            anchors.fill: parent
            visible: g.boxed && !(win.hair && !win.revealed)
            fill: Theme.surface
            stroke: win.islands ? Theme.rim : "transparent"
            tl: win.islands ? win.pill : 0
            tr: win.islands ? win.pill : 0
            br: g.isRight ? (win.islands ? win.pill : 0) : win.r
            bl: g.isRight ? win.r : (win.islands ? win.pill : 0)
            opacity: win.style === "strip" ? 1 : 1
        }
        // hairline resting state: workspace segments / battery fill
        Item {
            anchors.fill: parent; visible: win.hair && !win.revealed
            Rectangle { anchors.fill: parent; color: Theme.chip }
            Row { visible: !g.isRight; anchors.fill: parent
                Repeater { model: Niri.wsFor(win.scr.name)
                    Rectangle { width: parent.width / Math.max(1, Niri.wsFor(win.scr.name).length); height: parent.height; color: modelData.is_active ? Theme.accent : Niri.winsFor(modelData.id).length > 0 ? Theme.muted : "transparent" } } }
            Rectangle { visible: g.isRight && Sys.hasBattery; anchors.right: parent.right; height: parent.height; width: parent.width * Sys.batteryPct / 100; color: Sys.batteryPct < 15 ? Theme.bad : Theme.accent }
        }
        ModuleRow { id: row; anchors.centerIn: parent; ids: g.ids; screenObj: win.scr; visible: !(win.hair && !win.revealed)
            opacity: visible ? 1 : 0 }
    }

    Group { id: leftShape; ids: Settings.left }
    Group {
        id: rightShape; isRight: true; ids: Settings.right.concat(["__gear"])
    }
}
