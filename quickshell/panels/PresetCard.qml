import QtQuick
import "../core"
import "../components"

// Live mini preview of a preset (or of the current appearance when `p` is the current axes).
Item {
    id: c
    property var p
    property bool selected: false
    signal picked()
    width: Theme.sp(124); height: Math.round(width * 86 / 124)
    readonly property var pal: ({ "glass": ["#33424B", "#FFFFFF", "#9ED0FF", "#243b44", "#b08a62"], "glass-light": ["#EEF2F6", "#1C1F22", "#2F6FED", "#9ec5e8", "#f2d9b0"],
        "obsidian": ["#0E1011", "#E9EEEC", "#7FC4B0", "#101416", "#1f2528"], "midnight": ["#000000", "#F4F5F5", "#F4F5F5", "#06080c", "#10151c"],
        "paper": ["#F3F1EC", "#1C1B19", "#1C1B19", "#e4dfd3", "#cfc7b4"], "sand": ["#E9DFCE", "#2B251C", "#7A4F25", "#d9c8a6", "#b79a6a"],
        "wallpaper": ["#1C302F", "#E6F0EA", "#E2B585", "#1c3a46", "#c98f5d"], "slate": ["#1B2128", "#EEF2F6", "#8FB8E8", "#18202a", "#3d4c5e"],
        "retro-blue": ["#1F5FBF", "#FFFFFF", "#3DA83D", "#5A8FD0", "#C9D6EA"], "retro-platinum": ["#D8D8D8", "#000000", "#000000", "#8C9CB0", "#B8C0CC"] })
    readonly property var c3: pal[p.theme] || pal["obsidian"]
    readonly property real r: p.shape === "rectangle" ? 0 : p.shape === "soft" ? 4 : p.shape === "round" ? 7 : 99
    readonly property bool out: p.material === "outline"
    readonly property color fill: out ? "transparent" : Qt.rgba(Qt.color(c3[0]).r, Qt.color(c3[0]).g, Qt.color(c3[0]).b, p.material === "liquid" ? 0.7 : 1)
    readonly property int bw: (p.material === "bevel" || p.material === "platinum") ? 2 : (out ? 1 : 0)
    // the preview is drawn on a 124 x 86 canvas and scaled to the card
    Rectangle { width: 124; height: 86; scale: c.width / 124; transformOrigin: Item.TopLeft; radius: 6; clip: true; border.width: c.selected ? 2 : 1; border.color: c.selected ? Theme.accent : Theme.rim
        gradient: Gradient { orientation: Gradient.Vertical; GradientStop { position: 0; color: c.c3[3] } GradientStop { position: 1; color: c.c3[4] } }
        component Pill: Rectangle { property real rr: c.r; radius: Math.min(rr, height / 2); color: c.fill; border.width: c.bw; border.color: c.out ? c.c3[1] : (c.p.material === "bevel" || c.p.material === "platinum" ? "#FFFFFF" : "transparent")
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: 3; radius: 1.5; color: c.c3[1]; opacity: 0.85 } }
        Pill { visible: c.p.layout === "islands" || c.p.layout === "dock" || c.p.layout === "fusion"; x: 6; y: 7; width: 32; height: 12 }
        Pill { visible: c.p.layout === "islands" || c.p.layout === "dock" || c.p.layout === "fusion"; x: 44; y: 7; width: 36; height: 12 }
        Pill { visible: c.p.layout === "islands" || c.p.layout === "dock" || c.p.layout === "fusion"; x: 86; y: 7; width: 32; height: 12 }
        Pill { visible: c.p.layout === "island-only"; x: 38; y: 7; width: 48; height: 12 }
        Pill { visible: c.p.layout === "connected" || c.p.layout === "fused"; x: 0; y: 0; width: 124; height: 14; rr: 0 }
        Pill { visible: c.p.layout === "connected" || c.p.layout === "fused"; x: 40; y: 0; width: 44; height: 20; rr: c.r }
        Pill { visible: c.p.layout === "notch"; x: 0; y: 0; width: 34; height: 12; rr: 0 }
        Pill { visible: c.p.layout === "notch"; x: 44; y: 0; width: 36; height: 12; rr: 0 }
        Pill { visible: c.p.layout === "notch"; x: 90; y: 0; width: 34; height: 12; rr: 0 }
        Item { visible: c.p.layout === "frame"; anchors.fill: parent
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 4; border.color: c.fill }
            Rectangle { width: parent.width; height: 11; color: c.fill }
            Rectangle { x: 42; y: 8; width: 40; height: 10; bottomLeftRadius: 5; bottomRightRadius: 5; color: c.fill }
            Rectangle { x: 4; y: 11; width: parent.width - 8; height: parent.height - 15; radius: 6; color: "transparent"; border.width: 1; border.color: c.c3[1]; opacity: 0.28 }
        }
        Rectangle { visible: c.p.layout === "strip"; width: parent.width; height: 12; color: c.c3[0]; opacity: 0.6 }
        Rectangle { visible: c.p.layout === "hairline"; width: 30; height: 2; color: c.c3[2] }
        Pill { visible: c.p.dock || c.p.layout === "dock"; x: 30; y: parent.height - 22; width: 64; height: 14 }
        Rectangle { x: 10; y: 30; width: parent.width - 20; height: 26; radius: 3; color: c.c3[1]; opacity: 0.12 }
    }
    // name on its own dark strip so it stays readable on light previews
    Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: Theme.sp(18); radius: 5; color: "#B8101214"
        Label { anchors.fill: parent; anchors.leftMargin: 4; anchors.rightMargin: 4; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: c.p.name || ""; font.pixelSize: Theme.sp(10); color: "#FFFFFF" } }
    Rectangle { anchors.fill: parent; radius: 6; color: "transparent"; border.width: c.selected ? 2 : 0; border.color: Theme.accent }
    Rectangle { visible: ma.activeFocus; anchors.fill: parent; anchors.margins: -2; radius: 8; color: "transparent"; border.width: 2; border.color: Theme.text }
    MouseArea { id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; activeFocusOnTab: true; onClicked: c.picked(); Keys.onReturnPressed: c.picked(); Keys.onSpacePressed: c.picked() }
}
