import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"

// File drop target and shelf. While a drag is over the island it shows three zones (Hold, Copy path,
// Ask AI); afterwards the shelf tiles stay for a moment and can be dragged out again.
Item {
    id: c
    property string scrName: ""
    readonly property bool dragging: Island.dragScreen === scrName
    property int hot: -1                       // zone under the pointer while dragging
    implicitWidth: Theme.sp(450 * Settings.islandScale)
    implicitHeight: Theme.sp(24) + (dragging ? zones.height + Theme.sp(10) : head.height + Theme.sp(8)) + (tiles.visible ? tiles.height : 0) + Theme.sp(6)
    readonly property var zoneDefs: [{ icon: "paperclip", label: "Hold", sub: "Keep on shelf" }, { icon: "copy", label: "Copy path", sub: "To clipboard" }, { icon: "sparkle", label: "Ask AI", sub: "Name and path only" }]

    function zoneAt(px, py) {
        const p = zones.mapFromItem(null, px, py);
        for (let i = 0; i < zoneRep.count; i++) { const z = zoneRep.itemAt(i); if (z && p.x >= z.x && p.x < z.x + z.width && p.y >= 0 && p.y < zones.height) return i; }
        return -1;
    }
    function paths(urls) { return urls.map(u => decodeURIComponent(u.toString().replace(/^file:\/\//, ""))); }
    function act(zone, urls) {
        const p = paths(urls);
        if (zone === 1) { Island.copy(p.join("\n")); Island.dragLeave(c.scrName); Island.osd("custom", "copy", "Path copied", -1, 1500, p.length > 1 ? p.length + " files" : Shelf.name(urls[0].toString())); }
        else if (zone === 2) { Island.dragLeave(c.scrName); Island.openAi(c.scrName, (p.length > 1 ? "Tell me about these files: " : "Tell me about this file: ") + p.join(", "), false); }
        else { Shelf.add(urls); Island.dropped(c.scrName); }
    }

    // pulsing glow while a drag is over
    Rectangle { visible: c.dragging; anchors.fill: parent; anchors.margins: Theme.sp(6); radius: Theme.radius * 1.2; color: "transparent"; border.width: 2; border.color: Theme.accent
        SequentialAnimation on opacity { running: c.dragging && Theme.motion; loops: Animation.Infinite
            NumberAnimation { to: 0.25; duration: 650; easing.type: Easing.InOutSine } NumberAnimation { to: 0.9; duration: 650; easing.type: Easing.InOutSine } } }

    RowLayout { id: head; visible: !c.dragging; x: Theme.sp(18); y: Theme.sp(12); width: parent.width - Theme.sp(36)
        Icon { name: "tray"; color: Theme.accent; size: Theme.sp(16) }
        Label { Layout.fillWidth: true; text: "Shelf  ·  " + Shelf.items.length + (Shelf.items.length === 1 ? " file" : " files"); font.weight: Font.DemiBold }
        Btn { visible: Shelf.items.length > 0; Layout.preferredWidth: Theme.sp(54); Layout.preferredHeight: Theme.sp(22); onClicked: { Shelf.clear(); Island.dropHold = false; }
            Label { anchors.centerIn: parent; text: "Clear"; font.pixelSize: Theme.fsSmall } } }

    Row { id: zones; visible: c.dragging; x: Theme.sp(14); y: Theme.sp(14); width: parent.width - Theme.sp(28); height: Theme.sp(84); spacing: Theme.sp(8)
        Repeater { id: zoneRep; model: c.zoneDefs
            Rectangle { required property var modelData; required property int index
                width: (zones.width - 2 * zones.spacing) / 3; height: zones.height; radius: Theme.radius
                color: c.hot === index ? Theme.accent : Theme.chip
                border.width: 1; border.color: c.hot === index ? Theme.accent : Theme.rim
                scale: c.hot === index ? 1.04 : 1
                Behavior on scale { enabled: Theme.motion; NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                Behavior on color { enabled: Theme.motion; ColorAnimation { duration: 120 } }
                Column { anchors.centerIn: parent; spacing: Theme.sp(3)
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: modelData.icon; size: Theme.sp(24); color: c.hot === index ? Theme.accentText : Theme.text }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; font.weight: Font.DemiBold; color: c.hot === index ? Theme.accentText : Theme.text }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.sub; font.pixelSize: Theme.sp(10); color: c.hot === index ? Theme.accentText : Theme.muted } } } } }

    ShelfTiles { id: tiles; visible: Shelf.items.length > 0; x: Theme.sp(18); y: (c.dragging ? zones.y + zones.height + Theme.sp(10) : head.y + head.height + Theme.sp(8)); width: parent.width - Theme.sp(36) }
}
