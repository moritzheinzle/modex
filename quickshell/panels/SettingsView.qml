import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
Flickable {
    id: v
    width: parent ? parent.width : 460
    height: Math.min(Theme.sp(560), col.implicitHeight)
    contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
    component Row2: RowLayout { Layout.fillWidth: true; spacing: Theme.sp(8) }
    component Seg: Row {
        id: seg
        property var options: []     // [{id,label}]
        property var current
        signal picked(var id)
        spacing: 4
        Repeater { model: seg.options
            Chip { width: sl.implicitWidth + Theme.sp(18); height: Theme.sp(26); active: seg.current === modelData.id; onClicked: seg.picked(modelData.id)
                Label { id: sl; anchors.centerIn: parent; text: modelData.label; font.pixelSize: Theme.fsSmall; color: parent.active ? Theme.accentText : Theme.text } } }
    }
    ColumnLayout {
        id: col; width: v.width; spacing: Theme.sp(10)

        Title { text: "Bar style" }
        Flow { Layout.fillWidth: true; spacing: Theme.sp(8)
            Repeater { model: Settings.styles
                Column { spacing: 3
                    Rectangle { width: bp.width + 6; height: bp.height + 6; radius: 8; color: "transparent"; border.width: Settings.barStyle === modelData ? 2 : 0; border.color: Theme.accent
                        BarPreview { id: bp; anchors.centerIn: parent; style: modelData }
                        TapHandler { onTapped: Settings.setBarStyle(modelData) } HoverHandler { cursorShape: Qt.PointingHandCursor } }
                    Label { width: bp.width + 6; horizontalAlignment: Text.AlignHCenter; text: modelData; font.pixelSize: Theme.fsSmall; color: Theme.muted } } } }

        Title { text: "Theme" }
        Flow { Layout.fillWidth: true; spacing: Theme.sp(8)
            Repeater { model: Settings.themeIds
                ThemeSwatch { themeId: modelData; selected: Settings.theme === modelData; onPicked: Settings.setTheme(modelData) } } }

        Title { text: "Look" }
        Row2 { Label { text: "Accent"; Layout.preferredWidth: Theme.sp(70) }
            Chip { width: Theme.sp(40); height: Theme.sp(22); active: Settings.accent === ""; onClicked: Settings.set("accent", "")
                Label { anchors.centerIn: parent; text: "Theme"; font.pixelSize: Theme.fsSmall; color: parent.active ? Theme.accentText : Theme.text } }
            Repeater { model: ["#7FC4B0", "#8AB4F8", "#C792EA", "#F2A65A", "#EF7B8A", "#E6D27A", "#9CCC65"]
                Rectangle { width: Theme.sp(22); height: width; radius: width / 2; color: modelData; border.width: Settings.accent.toUpperCase() === modelData ? 2 : 1; border.color: Settings.accent.toUpperCase() === modelData ? Theme.text : Theme.rim
                    TapHandler { onTapped: Settings.set("accent", modelData) } HoverHandler { cursorShape: Qt.PointingHandCursor } } }
            Field { Layout.fillWidth: true; implicitHeight: Theme.sp(24); placeholder: "#RRGGBB"; releaseOnAccept: true; onAccepted: t => { if (/^#[0-9a-fA-F]{6}$/.test(t.trim())) Settings.set("accent", t.trim().toUpperCase()); text = ""; } } }
        Row2 { Label { text: "Scale"; Layout.preferredWidth: Theme.sp(70) }
            Slider { Layout.fillWidth: true; from: 0.85; to: 1.3; step: 0.02; value: Settings.scale; onMoved: x => Settings.set("scale", Math.round(x * 100) / 100) }
            Label { text: Settings.scale.toFixed(2); Layout.preferredWidth: Theme.sp(36); horizontalAlignment: Text.AlignRight } }
        Row2 { Label { text: "Radius"; Layout.preferredWidth: Theme.sp(70) }
            Slider { Layout.fillWidth: true; from: -1; to: 28; step: 0.03; value: Settings.radius; onMoved: x => Settings.set("radius", Math.round(x)) }
            Label { text: Settings.radius < 0 ? "Theme" : Settings.radius; Layout.preferredWidth: Theme.sp(44); horizontalAlignment: Text.AlignRight } }
        Row2 { Label { text: "Opacity"; Layout.preferredWidth: Theme.sp(70) }
            Slider { Layout.fillWidth: true; from: 0.3; to: 1; step: 0.05; value: Settings.barOpacity; onMoved: x => Settings.set("barOpacity", Math.round(x * 100) / 100) }
            Label { text: Math.round(Settings.barOpacity * 100) + "%"; Layout.preferredWidth: Theme.sp(36); horizontalAlignment: Text.AlignRight } }
        Row2 { Label { text: "Animation"; Layout.preferredWidth: Theme.sp(70) }
            Seg { options: [{ id: 0, label: "Off" }, { id: 1, label: "Normal" }, { id: 2, label: "Slow" }]; current: Settings.animation; onPicked: id => Settings.set("animation", id) } }

        Title { text: "Clock" }
        Row2 { Label { text: "24 hour"; Layout.fillWidth: true } Toggle { checked: Settings.clock24; onToggled: c => Settings.set("clock24", c) } }
        Row2 { Label { text: "Show seconds"; Layout.fillWidth: true } Toggle { checked: Settings.showSeconds; onToggled: c => Settings.set("showSeconds", c) } }
        Row2 { Label { text: "Island events (all)"; Layout.fillWidth: true } Toggle { checked: Settings.osd; onToggled: c => Settings.set("osd", c) } }
        Row2 { Label { text: "Focus minutes"; Layout.fillWidth: true }
            IconButton { icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.set("focusMinutes", Settings.focusMinutes - 5) }
            Label { text: Settings.focusMinutes; Layout.preferredWidth: Theme.sp(28); horizontalAlignment: Text.AlignHCenter }
            IconButton { icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.set("focusMinutes", Settings.focusMinutes + 5) } }

        Title { text: "Island" }
        Row2 { Label { text: "Top gap"; Layout.preferredWidth: Theme.sp(90) }
            Slider { Layout.fillWidth: true; from: 0; to: 24; step: 0.04; value: Settings.topGap; onMoved: x => Settings.set("topGap", Math.round(x)) }
            Label { text: Settings.topGap + " px"; Layout.preferredWidth: Theme.sp(44); horizontalAlignment: Text.AlignRight } }
        Row2 { Label { text: "Resting width"; Layout.preferredWidth: Theme.sp(90) }
            Slider { Layout.fillWidth: true; from: 100; to: 260; step: 0.03; value: Settings.islandWidth; onMoved: x => Settings.set("islandWidth", Math.round(x)) }
            Label { text: Settings.islandWidth; Layout.preferredWidth: Theme.sp(44); horizontalAlignment: Text.AlignRight } }
        Row2 { Label { text: "Expansion size"; Layout.preferredWidth: Theme.sp(90) }
            Slider { Layout.fillWidth: true; from: 0.8; to: 1.3; step: 0.02; value: Settings.islandScale; onMoved: x => Settings.set("islandScale", Math.round(x * 100) / 100) }
            Label { text: Settings.islandScale.toFixed(2); Layout.preferredWidth: Theme.sp(44); horizontalAlignment: Text.AlignRight } }
        Row2 { Label { text: "Spring strength"; Layout.preferredWidth: Theme.sp(90) }
            Slider { Layout.fillWidth: true; from: 0.5; to: 2; step: 0.03; value: Settings.spring; onMoved: x => Settings.set("spring", Math.round(x * 100) / 100) }
            Label { text: Settings.spring.toFixed(2); Layout.preferredWidth: Theme.sp(44); horizontalAlignment: Text.AlignRight } }
        Row2 { Label { text: "Notification time"; Layout.fillWidth: true }
            IconButton { icon: "\uf068"; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.set("notifSeconds", Settings.notifSeconds - 1) }
            Label { text: Settings.notifSeconds + " s"; Layout.preferredWidth: Theme.sp(40); horizontalAlignment: Text.AlignHCenter }
            IconButton { icon: "\uf067"; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.set("notifSeconds", Settings.notifSeconds + 1) } }
        Label { text: "Show in the island"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
        Repeater { model: Settings.eventKeys
            Row2 { Label { text: Settings.eventNames[modelData]; Layout.fillWidth: true }
                Toggle { checked: Settings.events[modelData] !== false; onToggled: c => Settings.setEvent(modelData, c) } } }

        Title { text: "Bar modules" }
        Label { text: "Drag a chip onto a lane or another chip. Buttons below do the same."; color: Theme.muted; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true; wrapMode: Text.Wrap }
        ReorderLanes { Layout.fillWidth: true; kind: "mod" }
        Repeater { model: Settings.allModules
            Row2 {
                readonly property string where: Settings.placeOf(modelData)
                opacity: where === "" ? 0.55 : 1
                Label { text: Settings.moduleNames[modelData]; Layout.fillWidth: true }
                IconButton { visible: where !== ""; icon: ""; implicitWidth: Theme.sp(22); implicitHeight: Theme.sp(22); onClicked: Settings.nudge(modelData, -1) }
                IconButton { visible: where !== ""; icon: ""; implicitWidth: Theme.sp(22); implicitHeight: Theme.sp(22); onClicked: Settings.nudge(modelData, 1) }
                Seg { options: [{ id: "left", label: "Left" }, { id: "center", label: "Island" }, { id: "right", label: "Right" }, { id: "", label: "Hidden" }]; current: where; onPicked: id => Settings.place(modelData, id) } } }

        Title { text: "Island hub" }
        ReorderLanes { Layout.fillWidth: true; kind: "hub" }
        Repeater { model: Settings.allHub
            Row2 {
                readonly property bool on: Settings.hubHas(modelData)
                opacity: on ? 1 : 0.55
                Label { text: Settings.hubNames[modelData]; Layout.fillWidth: true }
                IconButton { visible: on; icon: ""; implicitWidth: Theme.sp(22); implicitHeight: Theme.sp(22); onClicked: Settings.hubNudge(modelData, -1) }
                IconButton { visible: on; icon: ""; implicitWidth: Theme.sp(22); implicitHeight: Theme.sp(22); onClicked: Settings.hubNudge(modelData, 1) }
                Toggle { checked: on; onToggled: Settings.hubToggle(modelData) } } }

        Title { text: "Wallpaper" }
        Field { Layout.fillWidth: true; placeholder: Settings.wallpaper !== "" ? Settings.wallpaper : "Image path (empty uses the theme gradient)"; releaseOnAccept: true
            onAccepted: t => { Settings.set("wallpaper", t.trim()); text = ""; } }
        Label { visible: Settings.wallpaper !== ""; Layout.fillWidth: true; text: Settings.wallpaper; color: Theme.muted; font.pixelSize: Theme.fsSmall
            MouseArea { anchors.fill: parent; onClicked: Settings.set("wallpaper", "") } }

        Title { text: "AI limits" }
        Row2 { Label { text: "Per minute"; Layout.fillWidth: true }
            IconButton { icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.setAi("perMinute", Math.max(1, Settings.ai.perMinute - 1)) }
            Label { text: Settings.ai.perMinute; Layout.preferredWidth: Theme.sp(40); horizontalAlignment: Text.AlignHCenter }
            IconButton { icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.setAi("perMinute", Settings.ai.perMinute + 1) } }
        Row2 { Label { text: "Per day"; Layout.fillWidth: true }
            IconButton { icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.setAi("perDay", Math.max(1, Settings.ai.perDay - 10)) }
            Label { text: Settings.ai.perDay; Layout.preferredWidth: Theme.sp(40); horizontalAlignment: Text.AlignHCenter }
            IconButton { icon: ""; implicitWidth: Theme.sp(24); implicitHeight: Theme.sp(24); onClicked: Settings.setAi("perDay", Settings.ai.perDay + 10) } }
    }
}
