import QtQuick
import "../core"
import "../services"
import "../components"
import "../bar"

// Resting island: clock in the middle, compact live activity on both sides.
Item {
    id: c
    property string scrName: ""
    property var screenObj
    readonly property bool playing: Media.has && Media.playing
    readonly property real side: Math.max(left.implicitWidth, right.implicitWidth)
    implicitHeight: Island.restH
    implicitWidth: Math.max(Theme.sp(Settings.islandWidth), mid.implicitWidth + 2 * side + Theme.sp(40))

    ModuleRow { id: mid; anchors.centerIn: parent; ids: Settings.center; screenObj: c.screenObj; compact: true; plain: true }

    Row {
        id: left
        anchors.left: parent.left; anchors.leftMargin: Theme.sp(10); anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.sp(6)
        Rectangle { id: art; visible: c.playing; width: Theme.sp(22); height: width; radius: Theme.sp(6); color: Theme.chip; clip: true
            anchors.verticalCenter: parent.verticalCenter
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 48; visible: status === Image.Ready }
            Glyph { anchors.centerIn: parent; text: ""; font.pixelSize: Theme.sp(11); color: Theme.muted; visible: Media.art === "" }
            HoverHandler { onHoveredChanged: if (hovered) Island.mediaIn(c.scrName) } }
        Label { visible: Focus.running; text: Focus.text; color: Theme.accent; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
            anchors.verticalCenter: parent.verticalCenter }
    }
    Row {
        id: right
        anchors.right: parent.right; anchors.rightMargin: Theme.sp(10); anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.sp(7)
        layoutDirection: Qt.RightToLeft
        Item { id: bars; visible: c.playing; width: Theme.sp(18); height: Theme.sp(16); anchors.verticalCenter: parent.verticalCenter
            HoverHandler { onHoveredChanged: if (hovered) Island.mediaIn(c.scrName) }
            // bars slide inside a clipped cell with render-thread animators: no per-frame JS on the GUI thread
            Repeater { model: 4
                Item { required property int index
                    x: index * Theme.sp(5); width: Theme.sp(3); height: bars.height; clip: true
                    Rectangle { id: bar; width: parent.width; height: parent.height; radius: width / 2; color: Theme.accent; y: parent.height - Theme.sp(4)
                        SequentialAnimation { running: bars.visible && c.visible && Theme.motion; loops: Animation.Infinite
                            YAnimator { target: bar; from: bars.height - Theme.sp(4); to: 0; duration: 380 + index * 90; easing.type: Easing.InOutSine }
                            YAnimator { target: bar; from: 0; to: bars.height - Theme.sp(4); duration: 420 + index * 70; easing.type: Easing.InOutSine } } } } } }
        AiOrb { visible: AiService.busy; width: Theme.sp(22); height: width; amp: 1; anchors.verticalCenter: parent.verticalCenter }
        Rectangle { visible: Shelf.items.length > 0; width: Math.max(Theme.sp(20), dc.implicitWidth + Theme.sp(10)); height: Theme.sp(20); radius: height / 2; color: Theme.chipHover
            anchors.verticalCenter: parent.verticalCenter
            Row { anchors.centerIn: parent; spacing: Theme.sp(3)
                Glyph { text: ""; font.pixelSize: Theme.sp(10); anchors.verticalCenter: parent.verticalCenter }
                Label { id: dc; text: Shelf.items.length; font.pixelSize: Theme.fsSmall; anchors.verticalCenter: parent.verticalCenter } } }
        Glyph { visible: Sys.hasBattery && Sys.charging && Sys.batteryPct < 100; text: ""; color: Theme.good; font.pixelSize: Theme.sp(12); anchors.verticalCenter: parent.verticalCenter }
    }
}
