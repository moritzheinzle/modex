import QtQuick
import "../core"
import "../components"
// Miniature of a bar style, drawn from the live theme.
Rectangle {
    id: p
    property string style: "tabs"
    width: Theme.sp(64); height: Theme.sp(40); radius: 6; clip: true
    gradient: Gradient { orientation: Gradient.Vertical; GradientStop { position: 0; color: Theme.wall[0] } GradientStop { position: 1; color: Theme.wall[Math.min(2, Theme.wall.length - 1)] } }
    Rectangle { visible: p.style === "frame"; anchors.fill: parent; color: "transparent"; border.width: 3; border.color: Theme.surface; radius: 6 }
    Rectangle { visible: p.style === "frame"; x: 3; width: parent.width - 6; height: 6; y: 0; color: Theme.surface }
    Rectangle { visible: p.style === "strip"; width: parent.width; height: 8; gradient: Gradient { GradientStop { position: 0; color: Theme.surface } GradientStop { position: 1; color: "transparent" } } }
    TabShape { visible: p.style === "tabs"; x: 0; width: 18; height: 8; br: 4; fill: Theme.surface }
    TabShape { visible: p.style === "tabs"; x: 24; width: 16; height: 8; bl: 4; br: 4; fill: Theme.surface }
    TabShape { visible: p.style === "tabs"; x: parent.width - 20; width: 20; height: 8; bl: 4; fill: Theme.surface }
    Rectangle { visible: p.style === "islands"; x: 4; y: 3; width: 16; height: 7; radius: 3.5; color: Theme.surface }
    Rectangle { visible: p.style === "islands"; x: 24; y: 3; width: 16; height: 7; radius: 3.5; color: Theme.surface }
    Rectangle { visible: p.style === "islands"; x: parent.width - 20; y: 3; width: 16; height: 7; radius: 3.5; color: Theme.surface }
    Rectangle { visible: p.style === "hairline"; x: 0; width: 20; height: 2; color: Theme.accent }
    Rectangle { visible: p.style === "hairline"; x: parent.width - 20; width: 20; height: 2; color: Theme.accent }
    Rectangle { visible: p.style === "hairline"; x: 26; width: 12; height: 5; radius: 2; color: Theme.surface }
    Rectangle { x: p.style === "frame" ? 8 : 8; y: 16; width: parent.width - 16; height: parent.height - 22; radius: 3; color: Theme.surfaceAlt; opacity: 0.85 }
}
