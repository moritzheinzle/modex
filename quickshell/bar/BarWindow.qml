import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"

// Top bar for one output (namespace modex-bar): left and right groups. The centre island has its own
// window. This is the only surface that reserves space, so windows start below it with `topGap`.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property string style: Settings.barStyle
    readonly property bool frame: style === "frame"
    readonly property bool islands: style === "islands"
    readonly property bool hair: style === "hairline"
    readonly property int top: islands ? Theme.islandTop : 0
    readonly property int side: islands ? Theme.islandSide : 0
    readonly property int rowH: islands ? Theme.islandH : Theme.bar
    readonly property int reserve: frame ? Theme.bar : top + rowH + Theme.sp(Settings.topGap)
    readonly property bool hot: anyHover.hovered || Ui.openId !== "" || Ui.pinned
    property bool revealed: !hair
    onHotChanged: { if (hot) { hold.stop(); revealed = true; } else if (hair) hold.restart(); }
    onHairChanged: revealed = !hair
    Timer { id: hold; interval: 250; onTriggered: win.revealed = false }

    anchors { top: true; left: true; right: true }
    implicitHeight: top + rowH + Theme.glassMargin
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: reserve
    WlrLayershell.namespace: "modex-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property real shapeH: hair && !revealed ? Theme.sp(5) : rowH
    readonly property real r: Math.min(Theme.radius, rowH / 2 + 4)

    HoverHandler { id: anyHover }

    mask: Region {
        Region { item: bg }
        Region { item: leftShape; radius: leftShape.blurRadius }
        Region { item: rightShape; radius: rightShape.blurRadius }
    }
    BackgroundEffect.blurRegion: Theme.blur && style !== "strip" && !(hair && !revealed) ? blurShape : null
    Region { id: blurShape; Region { item: bg } Region { item: leftShape; radius: leftShape.blurRadius } Region { item: rightShape; radius: rightShape.blurRadius } }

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

    BarGroup { id: leftShape; host: win; ids: Settings.left }
    BarGroup { id: rightShape; host: win; isRight: true; ids: Settings.right.concat(["__gear"]) }
}
