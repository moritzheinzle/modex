import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
import "../components/kit"
import "../panels"

// Settings inside the centre island: category rail, search, grouped cards with plain descriptions,
// a live preview in Looks, undo and per-section reset. Built from the same kit as the control center.
Item {
    id: c
    property real maxH: Theme.sp(640)
    implicitWidth: Theme.sp(780)
    implicitHeight: Math.min(maxH, Theme.sp(640))
    property string pg: Island.settingsPage
    property string q: ""
    readonly property string ql: q.trim().toLowerCase()
    readonly property bool searching: ql !== ""
    function m(t) { return ql === "" || t.toLowerCase().indexOf(ql) >= 0; }
    readonly property var pages: [
        { id: "looks", icon: "brush", label: "Looks", keys: ["layout", "material", "shape", "density", "radius", "borderWidth", "accent", "scale", "barOpacity", "dock", "dockAutohide", "theme", "refraction", "refractStrength", "dispersion", "glassTint", "blurLook", "statusStyle"] },
        { id: "islands", icon: "square", label: "Islands", keys: ["topGap", "islandWidth", "islandScale", "spring", "events", "spotlightMerge", "mediaHover"] },
        { id: "motion", icon: "play", label: "Motion", keys: ["animation", "motionStyle"] },
        { id: "modules", icon: "menu", label: "Bar and modules", keys: ["left", "center", "right", "clock24", "showSeconds", "clockDate", "centerRest"] },
        { id: "control", icon: "sliders", label: "Control center", keys: ["hub", "focusMinutes"] },
        { id: "notifs", icon: "bell", label: "Notifications", keys: ["notifSeconds", "osd"] },
        { id: "wall", icon: "image", label: "Wallpaper", keys: ["wallpaper"] },
        { id: "assistant", icon: "sparkle", label: "Assistant", keys: ["ai"] },
        { id: "about", icon: "info", label: "About", keys: [] }]
    readonly property var cur: ({ name: "Current", layout: Settings.layout, theme: Settings.theme, material: Settings.material, shape: Settings.shape, density: Settings.density, dock: Settings.dock })
    function pgKeys() { for (const p of pages) if (p.id === pg) return p.keys; return []; }

    // ---- rail
    Rectangle { id: rail; x: 0; y: 0; width: Theme.sp(196); height: parent.height; color: Theme.chip; topLeftRadius: Island.attached ? 0 : Theme.corner(c.height); bottomLeftRadius: Theme.corner(c.height); opacity: 0.55 }
    ColumnLayout { x: Theme.s3; y: Theme.s4; width: rail.width - Theme.s3 * 2; height: parent.height - Theme.s4 * 2; spacing: Theme.s3
        Label { text: "Settings"; font.pixelSize: Theme.fsL; font.weight: Font.DemiBold; elide: Text.ElideNone }
        NavRail { Layout.fillWidth: true; items: c.pages; current: c.searching ? "" : c.pg; onPicked: id => { c.q = ""; search.text = ""; Island.settingsPage = id; flick.contentY = 0; } }
        Item { Layout.fillHeight: true }
        Btn { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(32); opacity: Settings.history.length > 0 ? 1 : 0.45; onClicked: Settings.undo()
            Label { anchors.centerIn: parent; text: "Undo last change"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
        Btn { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(32); onClicked: Settings.resetKeys(c.pgKeys())
            Label { anchors.centerIn: parent; text: "Reset section"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
    }

    // ---- content
    Field { id: search; x: rail.width + Theme.s4; y: Theme.s4; width: parent.width - rail.width - Theme.s4 * 2; placeholder: "Search all settings"; onTextChanged: c.q = text }
    Item { id: pin; x: rail.width + Theme.s4; y: search.y + search.height + Theme.s3; width: parent.width - rail.width - Theme.s4 * 2; height: c.pg === "looks" && !c.searching ? prev.height + Theme.s3 : 0
        visible: height > 0
        Row { spacing: Theme.s4
            PresetCard { id: prev; p: c.cur; width: Theme.sp(190) }
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: Theme.s1
                Label { text: Settings.activePreset ? Settings.activePreset.name : "Custom"; font.weight: Font.DemiBold; font.pixelSize: Theme.fsL; elide: Text.ElideNone }
                Label { text: "Live preview of your current look"; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } } } }
    Flickable {
        id: flick
        x: rail.width + Theme.s4; y: pin.y + pin.height; width: parent.width - rail.width - Theme.s4 * 2; height: parent.height - y - Theme.s3
        contentHeight: pagesCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        ColumnLayout { id: pagesCol; width: flick.width - Theme.s2; spacing: Theme.s3

            // ================= Looks
            ColumnLayout { visible: c.pg === "looks" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Looks"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Presets"; desc: "One tap sets layout, theme, material, shape and density together."; visible: c.m("presets gallery look")
                    Flow { id: pgal; Layout.fillWidth: true; spacing: Theme.s2
                        // as many columns as fit; the cards stretch to use the full width
                        readonly property int cols: Math.max(2, Math.floor((width + spacing) / (Theme.sp(124) + spacing)))
                        readonly property real cw: Math.floor((width - (cols - 1) * spacing) / cols)
                        Repeater { model: Settings.allPresets
                            PresetCard { required property var modelData; width: pgal.cw; p: modelData; selected: Settings.activePreset !== null && Settings.activePreset.id === modelData.id; onPicked: Settings.applyPreset(modelData.id) } } }
                    RowLayout { Layout.fillWidth: true; spacing: Theme.s2
                        Btn { Layout.preferredWidth: s1.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(28); onClicked: Settings.saveUserPreset("My look"); Label { id: s1; anchors.centerIn: parent; text: "Save current as preset"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
                        Btn { visible: Settings.activePreset !== null && Settings.userPresets.some(p => p.id === Settings.activePreset.id); Layout.preferredWidth: s2.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(28); onClicked: Settings.renameUserPreset(Settings.activePreset.id, Settings.activePreset.name + " 2"); Label { id: s2; anchors.centerIn: parent; text: "Rename"; font.pixelSize: Theme.fsSmall } }
                        Btn { visible: Settings.activePreset !== null && Settings.userPresets.some(p => p.id === Settings.activePreset.id); Layout.preferredWidth: s3.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(28); onClicked: Settings.deleteUserPreset(Settings.activePreset.id); Label { id: s3; anchors.centerIn: parent; text: "Delete"; font.pixelSize: Theme.fsSmall } } } }
                Section { title: "Layout"; desc: "Where the islands, bar and dock live."; visible: c.m("layout islands notch frame strip hairline dock connected fused")
                    Flow { Layout.fillWidth: true; spacing: Theme.s1; Repeater { model: Settings.pickable
                        Btn { required property string modelData; width: lt.implicitWidth + Theme.s4; height: Theme.sp(30); active: Settings.layout === modelData; onClicked: Settings.setBarStyle(modelData)
                            Label { id: lt; anchors.centerIn: parent; text: modelData; color: parent.active ? Theme.accentText : Theme.text; elide: Text.ElideNone } } } }
                    SettingRow { label: "Dock"; desc: "A floating dock with pinned and running apps."; Toggle { checked: Settings.dock; onToggled: v => Settings.set("dock", v) } }
                    SettingRow { label: "Dock auto-hide"; desc: "Slide the dock away until the pointer touches the screen edge."; Toggle { checked: Settings.dockAutohide; onToggled: v => Settings.set("dockAutohide", v) } } }
                Section { title: "Surface"; desc: "Material, corners and borders of every island and panel."; visible: c.m("material shape density border radius corners liquid frosted paper outline bevel platinum")
                    SettingRow { stacked: true; label: "Material"; desc: "Liquid is clear glass, frosted is denser, solid and black are opaque, paper has a fine grain, bevel and platinum are retro."
                        Flow { width: pagesCol.width - Theme.s4 * 3; spacing: Theme.s1; Repeater { model: Settings.materials
                            Btn { required property string modelData; width: mt.implicitWidth + Theme.s4; height: Theme.sp(28); active: Settings.material === modelData; onClicked: Settings.set("material", modelData)
                                Label { id: mt; anchors.centerIn: parent; text: modelData; font.pixelSize: Theme.fsSmall; color: parent.active ? Theme.accentText : Theme.text; elide: Text.ElideNone } } } } }
                    SettingRow { label: "Shape"; desc: "Corner style."; stacked: true; resettable: Settings.shape !== "pill"; onReset: Settings.set("shape", "pill")
                        Segmented { options: Settings.shapes.map(x => ({ id: x, label: x })); current: Settings.shape; onPicked: id => Settings.set("shape", id) } }
                    SettingRow { label: "Density"; desc: "How much room modules and islands take."; stacked: true; resettable: Settings.density !== "normal"; onReset: Settings.set("density", "normal")
                        Segmented { options: Settings.densities.map(x => ({ id: x, label: x })); current: Settings.density; onPicked: id => Settings.set("density", id) } }
                    SettingRow { label: "Corner radius"; desc: "Overrides the shape's radius; Auto follows the shape."; stacked: true; resettable: Settings.radius >= 0; onReset: Settings.set("radius", -1)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: -1; to: 28; step: 0.03; value: Settings.radius; onMoved: x => Settings.set("radius", Math.round(x)) }
                            Label { text: Settings.radius < 0 ? "Auto" : Settings.radius + " px"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } }
                    SettingRow { label: "Border width"; desc: "Thickness of island and window borders. Auto uses the material's default."; stacked: true; resettable: Settings.borderWidth >= 0; onReset: Settings.set("borderWidth", -1)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: -1; to: 6; step: 0.07; value: Settings.borderWidth; onMoved: x => Settings.set("borderWidth", Math.round(x)) }
                            Label { text: Settings.borderWidth < 0 ? "Auto" : Settings.borderWidth + " px"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } } }
                Section { title: "Liquid glass"; desc: "Lens refraction at the rim, dispersion and how clear or frosted the glass looks. Liquid material only."; visible: c.m("glass refraction lens dispersion tint blur frosted clear")
                    SettingRow { label: "Refraction"; desc: "Off is plain glass. Wallpaper bends the shell's own wallpaper at the rim."; stacked: true
                        resettable: Settings.refraction !== "wallpaper"; onReset: Settings.set("refraction", "wallpaper")
                        Segmented { options: Settings.refractions.map(x => ({ id: x, label: x })); current: Settings.refraction; onPicked: id => Settings.set("refraction", id) } }
                    SettingRow { stacked: true; label: "Refraction strength"; desc: "How far the rim bends what is behind it."; resettable: Settings.refractStrength !== 0.6; onReset: Settings.set("refractStrength", 0.6)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0; to: 1; step: 0.05; value: Settings.refractStrength; onMoved: x => Settings.set("refractStrength", Math.round(x * 100) / 100) }
                            Label { text: Math.round(Settings.refractStrength * 100) + "%"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } }
                    SettingRow { stacked: true; label: "Dispersion"; desc: "Colour fringing along the bent rim."; resettable: Settings.dispersion !== 0.35; onReset: Settings.set("dispersion", 0.35)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0; to: 1; step: 0.05; value: Settings.dispersion; onMoved: x => Settings.set("dispersion", Math.round(x * 100) / 100) }
                            Label { text: Math.round(Settings.dispersion * 100) + "%"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } }
                    SettingRow { stacked: true; label: "Tint"; desc: "Base darkness of the glass. Text always keeps 4.5:1 contrast; the tint rises on its own where needed."; resettable: Settings.glassTint !== 0.5; onReset: Settings.set("glassTint", 0.5)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0; to: 1; step: 0.05; value: Settings.glassTint; onMoved: x => Settings.set("glassTint", Math.round(x * 100) / 100) }
                            Label { text: Math.round(Settings.glassTint * 100) + "%"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } }
                    SettingRow { stacked: true; label: "Blur look"; desc: "Adds a frosted veil and fine grain on top of the compositor blur."; resettable: Settings.blurLook !== 0.35; onReset: Settings.set("blurLook", 0.35)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0; to: 1; step: 0.05; value: Settings.blurLook; onMoved: x => Settings.set("blurLook", Math.round(x * 100) / 100) }
                            Label { text: Math.round(Settings.blurLook * 100) + "%"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } } }
                Section { title: "Status icons"; desc: "How the right island and the dock show battery, volume, Wi-Fi and the rest."; visible: c.m("status icons rings bars minimal battery capsule")
                    SettingRow { label: "Style"; desc: "Icons are glyphs with numbers. Rings and bars are graphic and quiet. Minimal keeps only the battery capsule and Wi-Fi; details open on hover."; stacked: true
                        resettable: Settings.statusStyle !== "icons"; onReset: Settings.set("statusStyle", "icons")
                        Segmented { options: Settings.statusStyles.map(x => ({ id: x, label: x })); current: Settings.statusStyle; onPicked: id => Settings.set("statusStyle", id) } } }
                Section { title: "Colour"; desc: "Theme palette and accent."; visible: c.m("theme colour color accent palette scale opacity")
                    Flow { Layout.fillWidth: true; spacing: Theme.s2; Repeater { model: Settings.themeIds; ThemeSwatch { required property string modelData; themeId: modelData; selected: Settings.theme === modelData; onPicked: Settings.setTheme(modelData) } } }
                    SettingRow { stacked: true; label: "Accent"; desc: "Highlights, active tiles and sliders. Theme uses the palette's own."; resettable: Settings.accent !== ""; onReset: Settings.set("accent", "")
                        Row { spacing: Theme.s2; Repeater { model: ["#7FC4B0", "#8AB4F8", "#C792EA", "#F2A65A", "#EF7B8A", "#E6D27A", "#9CCC65"]
                            Rectangle { required property string modelData; width: Theme.sp(26); height: width; radius: width / 2; color: modelData; border.width: Settings.accent.toUpperCase() === modelData ? 2 : 1; border.color: Settings.accent.toUpperCase() === modelData ? Theme.text : Theme.rim
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("accent", parent.modelData) } } } } }
                    SettingRow { stacked: true; label: "Interface scale"; desc: "Scales every island, panel and text."; resettable: Settings.scale !== 1; onReset: Settings.set("scale", 1)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0.85; to: 1.3; step: 0.02; value: Settings.scale; onMoved: x => Settings.set("scale", Math.round(x * 100) / 100) }
                            Label { text: Settings.scale.toFixed(2) + "×"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } }
                    SettingRow { stacked: true; label: "Surface opacity"; desc: "How see-through bars and islands are."; resettable: Settings.barOpacity !== 1; onReset: Settings.set("barOpacity", 1)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0.3; to: 1; step: 0.05; value: Settings.barOpacity; onMoved: x => Settings.set("barOpacity", Math.round(x * 100) / 100) }
                            Label { text: Math.round(Settings.barOpacity * 100) + "%"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } } }
            }

            // ================= Assistant
            ColumnLayout { visible: c.pg === "assistant" || (c.searching && c.m("assistant ai model memory routines folders search actions history vault")); Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Assistant"; font.weight: Font.DemiBold; color: Theme.muted }
                Loader { id: aiPage; Layout.fillWidth: true; active: parent.visible; Layout.preferredHeight: item ? item.implicitHeight : 0; sourceComponent: Component { AiSettingsPage { width: aiPage.width } } } }

            // ================= Islands
            ColumnLayout { visible: c.pg === "islands" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Islands"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Size and spacing"; desc: "How the three islands sit and grow."; visible: c.m("gap width expansion spring size top")
                    SettingRow { stacked: true; label: "Gap to windows"; desc: "Space between the islands and the top of your windows."; resettable: Settings.topGap !== 10; onReset: Settings.set("topGap", 10)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0; to: 24; step: 0.04; value: Settings.topGap; onMoved: x => Settings.set("topGap", Math.round(x)) }
                            Label { text: Settings.topGap + " px"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } }
                    SettingRow { stacked: true; label: "Resting width"; desc: "Width of the centre island when nothing happens."; resettable: Settings.islandWidth !== 150; onReset: Settings.set("islandWidth", 150)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 100; to: 260; step: 0.03; value: Settings.islandWidth; onMoved: x => Settings.set("islandWidth", Math.round(x)) }
                            Label { text: Settings.islandWidth + " px"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } }
                    SettingRow { stacked: true; label: "Expansion size"; desc: "How large opened islands become."; resettable: Settings.islandScale !== 1; onReset: Settings.set("islandScale", 1)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0.8; to: 1.3; step: 0.02; value: Settings.islandScale; onMoved: x => Settings.set("islandScale", Math.round(x * 100) / 100) }
                            Label { text: Settings.islandScale.toFixed(2) + "×"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } } }
                Section { title: "Spotlight and assistant"; desc: "Mod+Space and Mod+D open the same field."; visible: c.m("spotlight assistant launcher ask merge separate")
                    SettingRow { label: "One field for apps and the assistant"; desc: "Apps, windows, settings and the calculator answer instantly; anything else is asked. Turn off to keep launcher and assistant separate."
                        Toggle { checked: Settings.spotlightMerge; onToggled: v => Settings.set("spotlightMerge", v) } } }
                Section { title: "Activities"; desc: "Hover the centre island and it separates into one sub-island per activity."; visible: c.m("activities hover split media music timer focus charging files sub island")
                    SettingRow { label: "Separate on hover"; desc: "Clock, music, timers, focus, assistant, charging and the drop shelf, side by side."
                        Toggle { checked: Settings.splitOn; onToggled: v => Settings.set("splitOn", v) } }
                    Repeater { model: [{ k: "music", n: "Music" }, { k: "timer", n: "Timers" }, { k: "focus", n: "Focus session" }, { k: "ai", n: "Assistant" }, { k: "charging", n: "Charging" }, { k: "files", n: "Drop shelf" }]
                        SettingRow { required property var modelData; label: modelData.n; Toggle { checked: Settings.splitKinds.indexOf(modelData.k) >= 0; onToggled: v => Settings.setSplitKind(modelData.k, v) } } } }
                Section { title: "Edge lights"; desc: "Optional light along the screen edge. It only shows what the island itself is not showing, and never takes clicks."; visible: c.m("edge lights gauge volume brightness battery timer assistant")
                    Repeater { model: [{ k: "volume", n: "Volume" }, { k: "brightness", n: "Brightness" }, { k: "battery", n: "Battery" }, { k: "timer", n: "Running timer" }, { k: "ai", n: "Assistant at work" }]
                        SettingRow { required property var modelData; label: modelData.n; Toggle { checked: Settings.gauges.indexOf(modelData.k) >= 0; onToggled: v => Settings.setGauge(modelData.k, v) } } } }
                Section { title: "Suggestions"; desc: "A quiet offer with one tap actions. Worked out on this computer; nothing is sent unless you tap."; visible: c.m("suggestions offer clipboard link screenshot battery calendar download")
                    Repeater { model: [{ k: "link", n: "Copied link" }, { k: "screenshot", n: "New screenshot" }, { k: "battery", n: "Low battery" }, { k: "calendar", n: "Event soon" }, { k: "download", n: "Finished download" }]
                        SettingRow { required property var modelData; label: modelData.n; Toggle { checked: Settings.suggest.indexOf(modelData.k) >= 0; onToggled: v => Settings.setSuggest(modelData.k, v) } } } }
                Section { title: "Shown in the island"; desc: "Which events may pop into the island."; visible: c.m("events volume brightness microphone battery wi-fi bluetooth workspace theme focus notification")
                    Repeater { model: Settings.eventKeys
                        SettingRow { required property string modelData; label: Settings.eventNames[modelData]; Toggle { checked: Settings.events[modelData] !== false; onToggled: v => Settings.setEvent(modelData, v) } } }
                    SettingRow { label: "All island events"; desc: "Master switch for every pop-up above."; Toggle { checked: Settings.osd; onToggled: v => Settings.set("osd", v) } } }
            }

            // ================= Motion
            ColumnLayout { visible: c.pg === "motion" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Motion"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Motion"; desc: "Every island, panel and tile uses the same motion."; visible: c.m("motion animation spring snappy liquid")
                    SettingRow { label: "Animations"; desc: "Off removes all movement."; stacked: true; resettable: Settings.animation !== 1; onReset: Settings.set("animation", 1)
                        Segmented { options: [{ id: 0, label: "Off" }, { id: 1, label: "Normal" }, { id: 2, label: "Slow" }]; current: Settings.animation; onPicked: id => Settings.set("animation", id) } }
                    SettingRow { label: "Style"; desc: "Liquid springs, snappy is short and crisp, none snaps."; stacked: true; resettable: Settings.motionStyle !== "liquid"; onReset: Settings.set("motionStyle", "liquid")
                        Segmented { options: Settings.motions.map(x => ({ id: x, label: x })); current: Settings.motionStyle; onPicked: id => Settings.set("motionStyle", id) } }
                    SettingRow { stacked: true; label: "Spring strength"; desc: "Higher is faster and more bouncy."; resettable: Settings.spring !== 1; onReset: Settings.set("spring", 1)
                        RowLayout { width: pagesCol.width - Theme.s4 * 3; Slider { Layout.fillWidth: true; from: 0.5; to: 2; step: 0.03; value: Settings.spring; onMoved: x => Settings.set("spring", Math.round(x * 100) / 100) }
                            Label { text: Settings.spring.toFixed(2) + "×"; Layout.preferredWidth: Theme.sp(52); horizontalAlignment: Text.AlignRight; elide: Text.ElideNone } } } }
            }

            // ================= Bar and modules
            ColumnLayout { visible: c.pg === "modules" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Bar and modules"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Modules"; desc: "Drag a chip onto a lane or onto another chip. The arrows keep working below."; visible: c.m("modules bar lanes left right workspaces title status tray")
                    ReorderLanes { Layout.fillWidth: true; kind: "mod" }
                    Repeater { model: Settings.allModules
                        RowLayout { required property string modelData; Layout.fillWidth: true; spacing: Theme.s1
                            readonly property string where: Settings.placeOf(modelData)
                            Label { text: Settings.moduleNames[modelData]; Layout.fillWidth: true; opacity: where === "" ? 0.55 : 1; elide: Text.ElideNone }
                            IconButton { visible: where !== ""; icon: "arrow-up"; onClicked: Settings.nudge(modelData, -1) }
                            IconButton { visible: where !== ""; icon: "arrow-down"; onClicked: Settings.nudge(modelData, 1) }
                            Segmented { options: [{ id: "left", label: "Left" }, { id: "center", label: "Island" }, { id: "right", label: "Right" }, { id: "", label: "Hidden" }]; current: where; onPicked: id => Settings.place(modelData, id) } } } }
                Section { title: "Clock"; desc: ""; visible: c.m("clock 24 hour seconds")
                    SettingRow { label: "24 hour clock"; desc: "Off shows AM and PM."; Toggle { checked: Settings.clock24; onToggled: v => Settings.set("clock24", v) } }
                    SettingRow { label: "Date beside the clock"; Toggle { checked: Settings.clockDate; onToggled: v => Settings.set("clockDate", v) } }
                        SettingRow { label: "Resting island"; desc: "A glance beside the clock shows the next event, fresh weather or waiting notifications, when there are any."
                            Segmented { options: [{ id: "glance", label: "Glance" }, { id: "line", label: "Clock only" }]; current: Settings.centerRest; onPicked: id => Settings.set("centerRest", id) } }
                        SettingRow { label: "Show seconds"; desc: "Updates the clock every second."; Toggle { checked: Settings.showSeconds; onToggled: v => Settings.set("showSeconds", v) } } }
            }

            // ================= Control center and hub
            ColumnLayout { visible: c.pg === "control" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Control center"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Hub cards"; desc: "Cards in the hub that opens from the left island, after the workspaces. Drag to reorder or drop on Hidden."; visible: c.m("hub cards calendar media system shelf ask")
                    ReorderLanes { Layout.fillWidth: true; kind: "hub" } }
                Section { title: "Focus"; desc: "Used by the Focus tile and the timer."; visible: c.m("focus minutes timer")
                    SettingRow { label: "Focus length"; desc: "Minutes of the focus timer."; resettable: Settings.focusMinutes !== 25; onReset: Settings.set("focusMinutes", 25)
                        Row { spacing: Theme.s2; IconButton { icon: "minus"; onClicked: Settings.set("focusMinutes", Settings.focusMinutes - 5) }
                            Label { text: Settings.focusMinutes + " min"; width: Theme.sp(60); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter }
                            IconButton { icon: "plus"; onClicked: Settings.set("focusMinutes", Settings.focusMinutes + 5) } } } }
                Label { text: "Hover the status icons on the right island to open the control center; click one to jump to its page."; color: Theme.muted; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone; visible: !c.searching }
            }

            // ================= Notifications
            ColumnLayout { visible: c.pg === "notifs" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Notifications"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Notifications"; desc: "How pop-ups behave."; visible: c.m("notification time quiet do not disturb")
                    SettingRow { label: "Show for"; desc: "Seconds a notification stays in the island."; resettable: Settings.notifSeconds !== 5; onReset: Settings.set("notifSeconds", 5)
                        Row { spacing: Theme.s2; IconButton { icon: "minus"; onClicked: Settings.set("notifSeconds", Settings.notifSeconds - 1) }
                            Label { text: Settings.notifSeconds + " s"; width: Theme.sp(48); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter }
                            IconButton { icon: "plus"; onClicked: Settings.set("notifSeconds", Settings.notifSeconds + 1) } } }
                    SettingRow { label: "Quiet mode"; desc: "Hold all notifications except urgent ones."; Toggle { checked: Notifs.dnd; onToggled: v => { Notifs.dnd = v; } } } }
            }

            // ================= Wallpaper
            ColumnLayout { visible: c.pg === "wall" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "Wallpaper"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Wallpaper"; desc: "An image file. Empty uses the theme's gradient."; visible: c.m("wallpaper image background")
                    Field { Layout.fillWidth: true; placeholder: Settings.wallpaper !== "" ? Settings.wallpaper : "/path/to/image.png"; releaseOnAccept: true; onAccepted: t => { Settings.set("wallpaper", t.trim()); text = ""; } }
                    SettingRow { visible: Settings.wallpaper !== ""; label: "Current"; desc: Settings.wallpaper; resettable: true; onReset: Settings.set("wallpaper", "") } }
            }

            // ================= About
            ColumnLayout { visible: c.pg === "about" || c.searching; Layout.fillWidth: true; spacing: Theme.s3
                Label { visible: c.searching; text: "About"; font.weight: Font.DemiBold; color: Theme.muted }
                Section { title: "Assistant limits"; desc: "Calls allowed per minute and per day."; visible: c.m("assistant ai limits quota minute day")
                    SettingRow { label: "Per minute"; resettable: Settings.ai.perMinute !== 10; onReset: Settings.setAi("perMinute", 10)
                        Row { spacing: Theme.s2; IconButton { icon: "minus"; onClicked: Settings.setAi("perMinute", Math.max(1, Settings.ai.perMinute - 1)) }
                            Label { text: Settings.ai.perMinute; width: Theme.sp(44); horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter }
                            IconButton { icon: "plus"; onClicked: Settings.setAi("perMinute", Settings.ai.perMinute + 1) } } }
                    SettingRow { label: "Per day"; resettable: Settings.ai.perDay !== 200; onReset: Settings.setAi("perDay", 200)
                        Row { spacing: Theme.s2; IconButton { icon: "minus"; onClicked: Settings.setAi("perDay", Math.max(1, Settings.ai.perDay - 10)) }
                            Label { text: Settings.ai.perDay; width: Theme.sp(44); horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter }
                            IconButton { icon: "plus"; onClicked: Settings.setAi("perDay", Settings.ai.perDay + 10) } } } }
                Section { title: "About"; desc: "Modex shell. Settings are stored in " + Settings.configDir + "/shell.json."; visible: c.m("about version config") }
            }
        }
    }
}
