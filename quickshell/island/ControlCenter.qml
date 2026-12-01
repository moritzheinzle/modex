import QtQuick
import QtQuick.Layouts
import "../core"
import "../services"
import "../components"
import "../components/kit"

// The right island, opened: one graphical control center. Overview tiles and sliders, and detail pages
// (Wi-Fi, Bluetooth, Sound, Display, Focus, Power) that slide in inside the same island.
Item {
    id: cc
    // the chosen page, else the one a hover opens for this icon (bluetooth, brightness, focus), else the overview
    readonly property string page: { const p = Island.ccPage; return (p !== "" && !p.startsWith("v-")) ? p : (Island.hoverPages[Ui.openId] || "main"); }
    readonly property string hl: Ui.openId
    property real sampleVol: 0.6
    property real sampleBright: 0.7
    readonly property real vol: Connect.fake ? sampleVol : Sys.volume
    readonly property real bright: Connect.fake ? sampleBright : Sys.brightness
    readonly property real pad: Theme.s3
    property var screenObj
    readonly property string scrName: screenObj ? screenObj.name : Island.focusScreen
    readonly property bool editing: Island.ccEditing
    readonly property bool two: Island.twoCol(screenObj)
    implicitWidth: two && page === "main" ? Theme.sp(784) : Theme.sp(392)
    implicitHeight: stack.implicitHeight + pad * 2
    onPageChanged: if (page !== "main") Island.ccEditing = false
    // what a tile shows and does; read inside bindings, so tiles update on their own
    function tileDef(id) {
        switch (id) {
        case "wifi": return { icon: "wifi:3", label: "Wi-Fi", chevron: true, hl: cc.hl === "network", active: Connect.fake || Sys.wifiOn,
            sub: Connect.fake ? "Sample Home" : (Sys.wifiOn ? (Sys.netUp ? Sys.netName : "Not connected") : "Off"), click: () => { if (!Connect.fake) Sys.setWifi(!Sys.wifiOn); }, detail: () => cc.go("wifi") };
        case "bt": return { icon: "bluetooth", label: "Bluetooth", chevron: true, hl: cc.hl === "bluetooth", active: Connect.fake || Sys.btOn,
            sub: Connect.fake ? "Sample Headphones" : (Sys.btOn ? (Sys.btDevices.length > 0 ? Sys.btDevices[0] : "On") : "Off"), click: () => { if (!Connect.fake) Sys.setBt(!Sys.btOn); }, detail: () => cc.go("bt") };
        case "focus": return { icon: "moon", label: ({ off: "Focus", dnd: "Quiet", work: "Work", sleep: "Sleep" })[Connect.focusMode], sub: Connect.focusMode === "off" ? "" : "On", active: Connect.focusMode !== "off", hl: cc.hl === "notifications", chevron: true,
            click: () => Connect.setFocusMode(Connect.focusMode === "off" ? "dnd" : "off"), detail: () => cc.go("focus") };
        case "theme": return { icon: "contrast", label: Theme.light ? "Light" : "Dark", click: () => cc.darkLight() };
        case "night": return { icon: "lightbulb", label: "Night", active: Connect.night, click: () => Connect.toggleNight() };
        case "power": return { icon: "bolt", label: ({ "power-saver": "Saver", balanced: "Balanced", performance: "Fast" })[Connect.profile] || "Power", active: Connect.profile === "performance", click: () => cc.go("power") };
        case "mic": return { icon: Sys.micMuted ? "mic-off" : "mic", label: "Mic", active: Sys.micMuted, click: () => { if (!Connect.fake) Sys.toggleMicMute(); } };
        case "shot": return { icon: "camera", label: "Shot", click: () => { if (!Connect.fake) { Island.reset(); Niri.run(["screenshot"]); } } };
        case "awake": return { icon: "coffee", label: "Awake", active: Connect.caffeine, click: () => Connect.toggleCaffeine() };
        case "display": return { icon: "display", label: "Display", click: () => cc.go("display") };
        }
        return {};
    }
    Binding { target: Connect; property: "btPageOpen"; value: cc.page === "bt" && cc.visible }
    Component.onCompleted: { Connect.refreshWifi(); Connect.refreshBt(); Connect.refreshOutputs(); }
    function go(p) { Island.setCcPage(p); Ui.pinned = true; }   // a click inside is intent: the panel stays until clicked away; pages change height under the pointer
    function darkLight() {
        const pair = { glass: "glass-light", "glass-light": "glass", obsidian: "paper", paper: "obsidian", midnight: "sand", sand: "midnight", slate: "paper" };
        if (!Connect.fake) Settings.setTheme(pair[Settings.theme] || (Theme.light ? "obsidian" : "paper"));
    }
    component Back: RowLayout { property string title: ""; Layout.fillWidth: true
        Btn { Layout.preferredWidth: Theme.sp(34); Layout.preferredHeight: Theme.sp(30); onClicked: cc.go("main"); Icon { anchors.centerIn: parent; name: "chevron-left"; size: Theme.sp(14)} }
        Label { text: parent.title; font.weight: Font.DemiBold; font.pixelSize: Theme.fsL; elide: Text.ElideNone; Layout.fillWidth: true }
        Label { visible: Connect.fake; text: "sample data"; color: Theme.muted; font.pixelSize: Theme.fsXs; elide: Text.ElideNone } }

    PageStack {
        id: stack
        x: cc.pad; y: cc.pad; width: parent.width - cc.pad * 2
        current: cc.page

        // ---------------- overview
        Item { property string pageId: "main"; implicitHeight: mainCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: mainCol; width: parent.width; spacing: Theme.s2
                // header: edit tiles, expand to two columns
                RowLayout { Layout.fillWidth: true; spacing: Theme.s2
                    Label { Layout.fillWidth: true; text: cc.editing ? "Edit tiles" : "Control center"; font.weight: Font.DemiBold; font.pixelSize: Theme.fsBig; elide: Text.ElideNone }
                    Btn { visible: cc.editing; Layout.preferredWidth: rb.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); onClicked: Settings.ccReset()
                        Label { id: rb; anchors.centerIn: parent; text: "Reset"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
                    Btn { Layout.preferredWidth: eb.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); active: cc.editing; onClicked: Island.ccEditing = !Island.ccEditing; activeFocusOnTab: true
                        Label { id: eb; anchors.centerIn: parent; text: cc.editing ? "Done" : "Edit"; font.pixelSize: Theme.fsSmall; color: parent.active ? Theme.accentText : Theme.text; elide: Text.ElideNone } }
                    Btn { Layout.preferredWidth: Theme.sp(30); Layout.preferredHeight: Theme.sp(26); onClicked: Settings.set("ccExpanded", !Settings.ccExpanded); activeFocusOnTab: true
                        Icon { anchors.centerIn: parent; name: cc.two ? "collapse" : "expand"; size: Theme.sp(14)} } }
                // add chips while editing
                Flow { visible: cc.editing; Layout.fillWidth: true; spacing: Theme.s1
                    Repeater { model: Settings.ccTileIds.filter(id => !Settings.ccList.some(t => t.id === id))
                        Btn { required property string modelData; width: ac.implicitWidth + Theme.s4; height: Theme.sp(26); onClicked: Settings.ccAdd(modelData)
                            Label { id: ac; anchors.centerIn: parent; text: "+ " + (mainGrid.names[modelData] || modelData); font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } } } }
                RowLayout { Layout.fillWidth: true; spacing: Theme.s3
                    ColumnLayout { Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; spacing: Theme.s2
                        CcGrid { id: mainGrid; Layout.fillWidth: true; host: cc; editing: cc.editing
                            tiles: cc.two ? Settings.ccList.filter(t => Settings.ccRich.indexOf(t.id) < 0) : Settings.ccList }
                        RowLayout { Layout.fillWidth: true; spacing: Theme.s2
                            SliderBar { Layout.fillWidth: true; icon: Connect.fake ? "volume:2" : Sys.volGlyph; value: cc.vol; highlighted: cc.hl === "volume"
                                onMoved: v => { if (Connect.fake) cc.sampleVol = v; else Sys.setVolume(v); }; onIconClicked: if (!Connect.fake) Sys.toggleMute() }
                            Btn { Layout.preferredWidth: Theme.sp(30); Layout.preferredHeight: Theme.sp(44); onClicked: cc.go("v-sound"); Icon { anchors.centerIn: parent; name: "chevron-right"; size: Theme.sp(14)} } }
                        SliderBar { visible: Sys.brightAvail || Connect.fake; Layout.fillWidth: true; icon: "sun"; value: cc.bright; highlighted: cc.hl === "brightness"
                            onMoved: v => { if (Connect.fake) cc.sampleBright = v; else Sys.setBrightness(v); } }
                        Rectangle { visible: Sys.hasBattery; Layout.fillWidth: true; implicitHeight: Theme.sp(40); radius: Theme.corner(Theme.tile) * 0.7; color: Theme.chip; border.width: cc.hl === "battery" ? 2 : 0; border.color: Theme.text
                            Rectangle { height: parent.height; width: parent.width * Sys.batteryPct / 100; radius: parent.radius; color: Sys.batteryPct < 15 && !Sys.charging ? Theme.bad : Theme.good; opacity: 0.55 }
                            Label { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; elide: Text.ElideNone
                                text: Sys.batteryPct + "%  \u00b7  " + (Sys.charging ? "Charging" : "On battery") + (Sys.batterySecs > 0 ? "  \u00b7  " + Math.floor(Sys.batterySecs / 3600) + " h " + Math.floor((Sys.batterySecs % 3600) / 60) + " min" : "") }
                            MouseArea { anchors.fill: parent; onClicked: cc.go("power") } }
                        Label { visible: Connect.fake; text: "Sample data (test mode); nothing real is changed"; color: Theme.muted; font.pixelSize: Theme.fsXs; elide: Text.ElideNone } }
                    ColumnLayout { visible: cc.two; Layout.preferredWidth: Theme.sp(364); Layout.alignment: Qt.AlignTop; spacing: Theme.s2
                        CcGrid { Layout.fillWidth: true; host: cc; editing: cc.editing; tiles: Settings.ccList.filter(t => Settings.ccRich.indexOf(t.id) >= 0) }
                        Label { visible: cc.editing && Settings.ccList.filter(t => Settings.ccRich.indexOf(t.id) >= 0).length === 0; text: "Add weather, timers, calendar or media above"; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone } }
                }
            } }

        // ---------------- Wi-Fi
        Item { property string pageId: "wifi"; implicitHeight: wifiCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            property string asking: ""
            ColumnLayout { id: wifiCol; width: parent.width; spacing: Theme.s2
                Back { title: "Wi-Fi" }
                RowLayout { Layout.fillWidth: true
                    Label { text: Connect.wifiMsg !== "" ? Connect.wifiMsg : (Connect.scanning ? "Scanning" : "Networks"); color: Theme.muted; Layout.fillWidth: true; elide: Text.ElideNone }
                    Btn { Layout.preferredWidth: Theme.sp(70); Layout.preferredHeight: Theme.sp(26); onClicked: Connect.rescan(); Label { anchors.centerIn: parent; text: "Rescan"; font.pixelSize: Theme.fsSmall } }
                    Toggle { checked: Connect.fake || Sys.wifiOn; onToggled: c => { if (!Connect.fake) Sys.setWifi(c); } } }
                Repeater { model: Connect.networks.slice(0, 7)
                    Rectangle { required property var modelData; Layout.fillWidth: true; implicitHeight: nr.implicitHeight + Theme.s3 * 2; radius: Theme.corner(Theme.tile) * 0.5; color: Theme.chip
                        ColumnLayout { id: nr; x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s2
                            RowLayout { Layout.fillWidth: true; spacing: Theme.s2
                                Icon { name: "wifi"; level: modelData.signal > 75 ? 3 : modelData.signal > 50 ? 2 : modelData.signal > 25 ? 1 : 0; color: modelData.active ? Theme.accent : Theme.text; size: Theme.sp(16) }
                                Label { text: modelData.ssid; font.weight: modelData.active ? Font.DemiBold : Font.Normal; Layout.fillWidth: true }
                                Icon { visible: modelData.secure; name: "lock"; size: Theme.sp(14); color: Theme.muted }
                                Btn { Layout.preferredWidth: Theme.sp(26); Layout.preferredHeight: Theme.sp(26); onClicked: det.visible = !det.visible; activeFocusOnTab: true; Icon { anchors.centerIn: parent; name: "info"; size: Theme.sp(14)} }
                                Btn { Layout.preferredWidth: cl.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); active: !modelData.active
                                    onClicked: { if (modelData.active) Connect.disconnectWifi(); else if (modelData.secure && !modelData.known && Connect.knownNames.indexOf(modelData.ssid) < 0) pw.visible = true; else Connect.connectWifi(modelData.ssid, ""); }
                                    Label { id: cl; anchors.centerIn: parent; text: modelData.active ? "Disconnect" : "Connect"; font.pixelSize: Theme.fsSmall; color: modelData.active ? Theme.text : Theme.accentText; elide: Text.ElideNone } } }
                            RowLayout { id: det; visible: false; Layout.fillWidth: true; spacing: Theme.s2
                                readonly property bool saved: Connect.knownNames.indexOf(modelData.ssid) >= 0
                                Label { Layout.fillWidth: true; text: "Signal " + modelData.signal + "%  \u00b7  " + (modelData.secure ? "Secured" : "Open") + (det.saved ? "  \u00b7  Saved" : ""); color: Theme.muted; font.pixelSize: Theme.fsSmall }
                                Btn { visible: det.saved; Layout.preferredWidth: fg.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); onClicked: Connect.forgetWifi(modelData.ssid)
                                    Label { id: fg; anchors.centerIn: parent; text: "Forget"; font.pixelSize: Theme.fsSmall; color: Theme.bad; elide: Text.ElideNone } } }
                            RowLayout { id: pw; visible: false; Layout.fillWidth: true; spacing: Theme.s2
                                Field { id: pwf; Layout.fillWidth: true; secret: true; placeholder: "Password"; releaseOnAccept: true
                                    onAccepted: t => { Connect.connectWifi(modelData.ssid, t); text = ""; pw.visible = false; } }
                                Btn { Layout.preferredWidth: Theme.sp(34); Layout.preferredHeight: Theme.sp(32); onClicked: { Connect.connectWifi(modelData.ssid, pwf.text); pwf.text = ""; pw.visible = false; }
                                    Icon { anchors.centerIn: parent; name: "check"; size: Theme.sp(14)} } } } } }
                Label { visible: Connect.knownNames.length > 0; text: "Known: " + Connect.knownNames.join(", "); color: Theme.muted; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
            } }

        // ---------------- Bluetooth
        Item { property string pageId: "bt"; implicitHeight: btCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: btCol; width: parent.width; spacing: Theme.s2
                Back { title: "Bluetooth" }
                RowLayout { Layout.fillWidth: true
                    Label { text: "Devices"; color: Theme.muted; Layout.fillWidth: true }
                    Label { text: Connect.btScanning ? "Searching nearby" : "Discovery pauses when this page closes"; color: Theme.muted; font.pixelSize: Theme.fsXs; elide: Text.ElideNone }
                    Toggle { checked: Connect.fake || Sys.btOn; onToggled: c => { if (!Connect.fake) Sys.setBt(c); } } }
                Repeater { model: Connect.btList.slice(0, 10)
                    Rectangle { required property var modelData; Layout.fillWidth: true; implicitHeight: Theme.sp(44); radius: Theme.corner(Theme.tile) * 0.5; color: Theme.chip
                        RowLayout { anchors.fill: parent; anchors.leftMargin: Theme.s3; anchors.rightMargin: Theme.s3; spacing: Theme.s2
                            Icon { name: "bluetooth"; color: modelData.connected ? Theme.accent : Theme.muted; size: Theme.sp(16) }
                            ColumnLayout { Layout.fillWidth: true; spacing: 0
                                Label { Layout.fillWidth: true; text: modelData.name; font.weight: modelData.connected ? Font.DemiBold : Font.Normal }
                                Label { Layout.fillWidth: true; text: (modelData.connected ? "Connected" : (modelData.paired ? "Paired" : "Nearby")) + (modelData.battery >= 0 ? "  ·  " + modelData.battery + "%" : ""); color: Theme.muted; font.pixelSize: Theme.fsSmall } }
                            Btn { visible: modelData.paired; Layout.preferredWidth: Theme.sp(26); Layout.preferredHeight: Theme.sp(26); onClicked: Connect.btRemove(modelData); activeFocusOnTab: true; Icon { anchors.centerIn: parent; name: "trash"; size: Theme.sp(14); color: Theme.muted } }
                            Btn { Layout.preferredWidth: bl.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); active: !modelData.connected; activeFocusOnTab: true
                                onClicked: { if (!modelData.paired) Connect.btPair(modelData); else Connect.btToggle(modelData, !modelData.connected); }
                                Label { id: bl; anchors.centerIn: parent; text: modelData.connected ? "Disconnect" : (modelData.paired ? "Connect" : (modelData.pairing ? "Pairing" : "Pair")); font.pixelSize: Theme.fsSmall; color: modelData.connected ? Theme.text : Theme.accentText; elide: Text.ElideNone } } } } }
            } }

        // ---------------- Sound devices (inputs and all outputs); the everyday sound view is a focused view of its own
        Item { property string pageId: "audio"; implicitHeight: sndCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: sndCol; width: parent.width; spacing: Theme.s2
                Back { title: "Sound devices" }
                Label { text: "Output"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
                Repeater { model: Connect.sinks
                    Rectangle { required property var modelData; Layout.fillWidth: true; implicitHeight: Theme.sp(36); radius: Theme.corner(Theme.tile) * 0.5
                        readonly property bool cur: Connect.fake ? Connect.sampleSink === modelData.id : (Sys.sink && modelData.node === Sys.sink)
                        color: cur ? Theme.accent : Theme.chip
                        Label { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.s3 * 2; text: modelData.name; color: parent.cur ? Theme.accentText : Theme.text }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Connect.setDefaultSink(modelData) } } }
                Label { text: "Input"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
                Repeater { model: Connect.sources
                    Rectangle { required property var modelData; Layout.fillWidth: true; implicitHeight: Theme.sp(36); radius: Theme.corner(Theme.tile) * 0.5
                        readonly property bool cur: Connect.fake || (Sys.source && modelData.node === Sys.source)
                        color: cur ? Theme.accent : Theme.chip
                        Label { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.s3 * 2; text: modelData.name; color: parent.cur ? Theme.accentText : Theme.text }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Connect.setDefaultSource(modelData) } } }
                Label { visible: Connect.streams.length > 0; text: "Apps"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
                Repeater { model: Connect.streams.slice(0, 5)
                    ColumnLayout { required property var modelData; Layout.fillWidth: true; spacing: 2
                        Label { text: modelData.name; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true }
                        SliderBar { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(30); icon: "volume:2"; value: modelData.volume; onMoved: v => Connect.setStreamVolume(modelData, v) } } }
            } }

        // ---------------- Display
        Item { property string pageId: "display"; implicitHeight: dispCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: dispCol; width: parent.width; spacing: Theme.s2
                Back { title: "Display" }
                // monitor miniature: drag a screen to move it; the change is staged for 10 s and reverts unless kept
                Rectangle { id: mini; visible: Connect.outputs.length > 1; Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(120); radius: Theme.corner(Theme.tile) * 0.5; color: Theme.chip; clip: true
                    readonly property real minX: Math.min.apply(null, Connect.outputs.map(o => o.x))
                    readonly property real minY: Math.min.apply(null, Connect.outputs.map(o => o.y))
                    readonly property real maxX: Math.max.apply(null, Connect.outputs.map(o => o.x + o.lw))
                    readonly property real maxY: Math.max.apply(null, Connect.outputs.map(o => o.y + o.lh))
                    readonly property real k: Math.min((width - Theme.s4 * 2) / Math.max(1, (maxX - minX) * 1.4), (height - Theme.s4 * 2) / Math.max(1, (maxY - minY) * 1.4))
                    Repeater { model: Connect.outputs
                        Rectangle { id: mo; required property var modelData
                            property real ddx: 0; property real ddy: 0
                            x: Theme.s4 + (modelData.x - mini.minX) * mini.k + ddx; y: Theme.s4 + (modelData.y - mini.minY) * mini.k + ddy
                            width: Math.max(Theme.sp(30), modelData.lw * mini.k); height: Math.max(Theme.sp(20), modelData.lh * mini.k); radius: Theme.s1
                            color: mdh.active ? Theme.accent : Theme.chipHover; border.width: 1; border.color: Theme.rim
                            Label { anchors.centerIn: parent; width: parent.width - Theme.s1; horizontalAlignment: Text.AlignHCenter; text: modelData.name; font.pixelSize: Theme.fsXs; color: mdh.active ? Theme.accentText : Theme.text }
                            DragHandler { id: mdh; target: null; cursorShape: Qt.ClosedHandCursor; enabled: Connect.pendingOut === ""
                                onTranslationChanged: { mo.ddx = translation.x; mo.ddy = translation.y; }
                                onActiveChanged: { if (active) { Ui.dragStart(); return; } Ui.dragEnd();
                                    const nx = mo.modelData.x + mo.ddx / mini.k, ny = mo.modelData.y + mo.ddy / mini.k; mo.ddx = 0; mo.ddy = 0;
                                    Connect.applyPosition(mo.modelData.name, Math.round(nx / 8) * 8, Math.round(ny / 8) * 8); }
                                Component.onDestruction: if (active) Ui.dragEnd() } } } }
                Repeater { model: Connect.outputs
                    Rectangle { required property var modelData; Layout.fillWidth: true; implicitHeight: oc.implicitHeight + Theme.s3 * 2; radius: Theme.corner(Theme.tile) * 0.5; color: Theme.chip
                        ColumnLayout { id: oc; x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s2
                            Label { text: modelData.name; font.weight: Font.DemiBold }
                            Label { text: modelData.mode + "  ·  scale " + modelData.scale; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
                            Segmented { options: [1, 1.25, 1.5, 2].map(x => ({ id: x, label: "×" + x })); current: modelData.scale; onPicked: id => Connect.applyScale(modelData.name, id) }
                            Label { visible: oc.rates.length > 1; text: "Refresh rate"; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
                            Segmented { visible: oc.rates.length > 1; options: oc.rates.map(m => ({ id: m.id, label: Math.round(m.hz) + " Hz" })); current: modelData.curId; onPicked: id => Connect.applyMode(modelData.name, id) }
                            readonly property var rates: { const cur = modelData.modes.find(m => m.id === modelData.curId); if (!cur) return []; const seen = {}; return modelData.modes.filter(m => m.w === cur.w && m.h === cur.h && !seen[Math.round(m.hz)] && (seen[Math.round(m.hz)] = true)).slice(0, 6); } } } }
                Rectangle { visible: Connect.pendingOut !== ""; Layout.fillWidth: true; implicitHeight: Theme.sp(48); radius: Theme.corner(Theme.tile) * 0.5; color: Theme.warn
                    RowLayout { anchors.fill: parent; anchors.margins: Theme.s3; spacing: Theme.s2
                        Label { text: "Keep changes? Reverting in " + Connect.countdown + " s"; color: "#101214"; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideNone }
                        Btn { Layout.preferredWidth: Theme.sp(56); Layout.preferredHeight: Theme.sp(28); onClicked: Connect.keepChanges(); Label { anchors.centerIn: parent; text: "Keep" } }
                        Btn { Layout.preferredWidth: Theme.sp(64); Layout.preferredHeight: Theme.sp(28); onClicked: Connect.revertChanges(); Label { anchors.centerIn: parent; text: "Revert" } } } }
                Label { text: "Changes are temporary (niri msg output); config files are never edited."; color: Theme.muted; font.pixelSize: Theme.fsXs; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
            } }

        // ---------------- Focus
        Item { property string pageId: "focus"; implicitHeight: focCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: focCol; width: parent.width; spacing: Theme.s3
                Back { title: "Focus" }
                Segmented { options: [{ id: "off", label: "Off" }, { id: "dnd", label: "Do not disturb" }, { id: "work", label: "Work" }, { id: "sleep", label: "Sleep" }]; current: Connect.focusMode; onPicked: id => Connect.setFocusMode(id) }
                RowLayout { Layout.fillWidth: true
                    Label { text: "Duration"; Layout.fillWidth: true }
                    IconButton { icon: "minus"; onClicked: Settings.set("focusMinutes", Settings.focusMinutes - 5) }
                    Label { text: Settings.focusMinutes + " min"; Layout.preferredWidth: Theme.sp(60); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideNone }
                    IconButton { icon: "plus"; onClicked: Settings.set("focusMinutes", Settings.focusMinutes + 5) } }
                RowLayout { Layout.fillWidth: true
                    Label { text: Focus.text; font.pixelSize: Theme.fsXl; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Btn { Layout.preferredWidth: Theme.sp(70); Layout.preferredHeight: Theme.sp(30); active: true; onClicked: Focus.toggle(); Label { anchors.centerIn: parent; text: Focus.running ? "Pause" : "Start"; color: Theme.accentText } } }
                Label { text: ({ off: "No notifications are held.", dnd: "Every notification is held; urgent ones still show.", work: "Notifications are held except apps on the allowed list; the focus timer runs.", sleep: "Notifications are held; the shell can dim to a dark theme and mute sounds (options below)." })[Connect.focusMode]
                    color: Theme.muted; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                RowLayout { Layout.fillWidth: true; visible: Connect.focusMode !== "off"
                    Label { text: "Ends"; Layout.fillWidth: true }
                    Segmented { options: [{ id: 0, label: "Manually" }, { id: 30, label: "30 min" }, { id: 60, label: "1 h" }, { id: 120, label: "2 h" }]; current: Connect.focusEndMin; onPicked: id => Connect.setFocusEnd(id) } }
                Label { text: "Allowed apps (Work)"; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
                Flow { Layout.fillWidth: true; spacing: Theme.s1
                    Repeater { model: Settings.focusAllowed
                        Rectangle { required property string modelData; height: Theme.sp(24); width: al.implicitWidth + Theme.sp(30); radius: height / 2; color: Theme.chipHover
                            Label { id: al; x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; text: modelData; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
                            MouseArea { anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: Theme.sp(24); cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("focusAllowed", Settings.focusAllowed.filter(x => x !== parent.modelData))
                                Icon { anchors.centerIn: parent; name: "close"; size: Theme.sp(10); color: Theme.muted } } } } }
                Field { id: allowF; Layout.fillWidth: true; placeholder: "App name to allow, then Enter"; releaseOnAccept: true
                    onAccepted: t => { const n = t.trim().slice(0, 79); if (n !== "" && Settings.focusAllowed.length < 30 && Settings.focusAllowed.indexOf(n) < 0) Settings.set("focusAllowed", Settings.focusAllowed.concat([n])); text = ""; } }
                RowLayout { Layout.fillWidth: true; Label { text: "Sleep: switch to a dark theme"; Layout.fillWidth: true } Toggle { checked: Settings.focusSleepDark; onToggled: v => Settings.set("focusSleepDark", v) } }
                RowLayout { Layout.fillWidth: true; Label { text: "Sleep: mute sounds"; Layout.fillWidth: true } Toggle { checked: Settings.focusSleepMute; onToggled: v => Settings.set("focusSleepMute", v) } }
            } }

        // ---------------- Power
        Item { property string pageId: "power"; implicitHeight: powCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: powCol; width: parent.width; spacing: Theme.s3
                Back { title: "Battery and power" }
                Label { visible: Sys.hasBattery; text: Sys.batteryPct + "%  ·  " + (Sys.charging ? "Charging" : "On battery") + (Math.abs(Sys.batteryWatts) > 0.1 ? "  ·  " + Math.abs(Sys.batteryWatts).toFixed(1) + " W" : ""); font.pixelSize: Theme.fsL; elide: Text.ElideNone }
                Label { visible: !Sys.hasBattery; text: "No battery"; color: Theme.muted }
                Segmented { visible: Connect.hasProfile; options: [{ id: "power-saver", label: "Saver" }, { id: "balanced", label: "Balanced" }, { id: "performance", label: "Performance" }]; current: Connect.profile; onPicked: id => Connect.setProfile(id) }
                Label { visible: !Connect.hasProfile; text: "power-profiles-daemon not found"; color: Theme.muted; font.pixelSize: Theme.fsSmall }
            } }
    }
}
