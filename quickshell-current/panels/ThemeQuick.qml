import QtQuick
import "../core"
import "../ui"

// Quick appearance switcher: what shows at rest, the material and the theme.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    Flickable {
        id: fl
        x: 16; y: 12
        width: Math.max(40, p.width - 32); height: Math.max(40, p.height - 24)
        contentHeight: col.implicitHeight + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: fl.width
            spacing: 10
            Item {
                width: col.width; height: 28
                CText { anchors.verticalCenter: parent.verticalCenter; text: "Appearance"; px: 16; bold: true; boxH: 24 }
                CText { id: allLbl; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "All settings"; px: 12; color: allMa.containsMouse ? Pal.text : Pal.accent
                    MouseArea { id: allMa; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Cur.toggleUser("settings", "") } }
            }
            Head { text: "At rest" }
            Seg { width: col.width; current: Cfg.rest; onPicked: id => Cfg.set("rest", id)
                options: [{ id: "hidden", label: "Hidden" }, { id: "minimal", label: "Minimal" }, { id: "line", label: "Line" }] }
            Item { width: 1; height: 4 }
            Head { text: "Material" }
            Seg { width: col.width; current: Cfg.material; onPicked: id => Cfg.set("material", id)
                options: [{ id: "liquid", label: "Liquid Glass" }, { id: "frosted", label: "Frosted" }, { id: "solid", label: "Solid" }, { id: "black", label: "Black" }] }
            Item { width: 1; height: 4 }
            Head { text: "Theme" }
            ThemeGrid { width: col.width }
        }
    }
}
