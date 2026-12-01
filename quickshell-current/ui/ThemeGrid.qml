pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import "../core"
import "."

// The themes both shells share, as swatches read from their files; the chosen one carries a check.
Grid {
    id: g
    columns: 5
    columnSpacing: 6
    rowSpacing: 14
    readonly property real cell: Math.floor((width - 4 * columnSpacing) / 5)
    Repeater {
        model: Cfg.themeIds
        Item {
            id: sw
            required property string modelData
            readonly property bool selected: Cfg.themeId === modelData
            property var t: null
            width: g.cell; height: 70
            FileView { path: Cfg.modexDir + "/themes/" + sw.modelData + ".json"; printErrors: false
                onLoaded: { try { const o = JSON.parse(text()); if (o && Array.isArray(o.wall) && o.wall.length >= 2 && o.surface) sw.t = o; } catch (e) {} } }
            ClippingRectangle {
                width: parent.width; height: 46; radius: 12; color: "transparent"
                Rectangle { anchors.fill: parent; gradient: Gradient {
                    GradientStop { position: 0; color: sw.t ? sw.t.wall[0] : Pal.chip }
                    GradientStop { position: 1; color: sw.t ? sw.t.wall[sw.t.wall.length - 1] : Pal.chip } } }
                Rectangle { x: 8; y: 22; width: parent.width - 16; height: 34; radius: 10; color: sw.t ? sw.t.surface : "transparent"
                    Rectangle { x: 8; y: 9; width: parent.width * 0.42; height: 5; radius: 3; color: sw.t ? sw.t.text : "transparent" } }
                Rectangle { anchors.fill: parent; color: "white"; opacity: ma.containsMouse ? 0.1 : 0 }
                Rectangle { visible: sw.selected; x: parent.width - width - 5; y: 5; width: 18; height: 18; radius: 9; color: Pal.accent
                    Icon { anchors.centerIn: parent; size: 12; name: "check"; color: Pal.accentText } }
            }
            CText { y: 50; width: parent.width; maxW: parent.width; hAlign: Text.AlignHCenter; boxH: 18; px: 12; bold: sw.selected
                color: sw.selected ? Pal.text : Pal.muted
                text: sw.t ? String(sw.t.name || sw.modelData).replace(/\s*\(fallback\)\s*$/i, "") : sw.modelData }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.setTheme(sw.modelData) }
        }
    }
}
