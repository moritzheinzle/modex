import QtQuick
import Quickshell.Io
import "../core"
import "../components"
// Live swatch: reads themes/<id>.json when present, else a built-in approximation.
Rectangle {
    id: s
    property string themeId: ""
    property bool selected: false
    signal picked()
    readonly property var fallback: ({
        "glass": ["#5A1A2226", "#FFFFFF", "#9ED0FF"], "glass-light": ["#99F4F6F8", "#1C1F22", "#2F6FED"], "obsidian": ["#0E1011", "#E9EEEC", "#7FC4B0"],
        "midnight": ["#000000", "#F4F5F5", "#F4F5F5"], "paper": ["#F3F1EC", "#1C1B19", "#1C1B19"], "sand": ["#E9DFCE", "#2B251C", "#7A4F25"], "wallpaper": ["#1C302F", "#E6F0EA", "#E2B585"],
        "slate": ["#1B2128", "#EEF2F6", "#8FB8E8"], "retro-blue": ["#1F5FBF", "#FFFFFF", "#9CFF9C"], "retro-platinum": ["#D8D8D8", "#000000", "#000080"] })
    property var c: fallback[themeId] || fallback["obsidian"]
    property var wall: ["#243B44", "#4D6A63", "#B08A62"]
    FileView {
        path: Settings.modexDir + "/themes/" + s.themeId + ".json"; printErrors: false
        onLoaded: { try { const o = JSON.parse(text()); if (o.surface && o.text && o.accent) s.c = [o.surface, o.text, o.accent]; if (Array.isArray(o.wall) && o.wall.length >= 2) s.wall = o.wall; } catch (e) {} }
    }
    width: Theme.sp(72); height: Theme.sp(52); radius: Theme.radius * 0.6
    border.width: selected ? 2 : 1; border.color: selected ? Theme.accent : Theme.rim
    gradient: Gradient { orientation: Gradient.Vertical; GradientStop { position: 0; color: s.wall[0] } GradientStop { position: 1; color: s.wall[s.wall.length - 1] } }
    Rectangle { x: 6; y: 6; width: parent.width - 12; height: 22; radius: 6; color: Qt.color(s.c[0]).a < 0.99 ? Theme.alpha(Qt.color(s.c[0]), Math.max(0.6, Qt.color(s.c[0]).a)) : s.c[0]
        Rectangle { x: 6; y: 8; width: 18; height: 6; radius: 3; color: s.c[1] }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; y: 8; width: 10; height: 6; radius: 3; color: s.c[2] } }
    Label { anchors.bottom: parent.bottom; anchors.bottomMargin: 4; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 6; horizontalAlignment: Text.AlignHCenter
        text: s.themeId; font.pixelSize: Theme.sp(10); color: "#FFFFFF"; style: Text.Outline; styleColor: "#99000000" }
    TapHandler { onTapped: s.picked() }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
