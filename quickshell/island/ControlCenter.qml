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
    readonly property string page: Island.ccPage === "" ? "main" : Island.ccPage
    readonly property string hl: Ui.openId
    property real sampleVol: 0.6
    property real sampleBright: 0.7
    readonly property real vol: Connect.fake ? sampleVol : Sys.volume
    readonly property real bright: Connect.fake ? sampleBright : Sys.brightness
    readonly property real pad: Theme.s3
    implicitWidth: Theme.sp(392)
    implicitHeight: stack.implicitHeight + pad * 2
    Component.onCompleted: { Connect.refreshWifi(); Connect.refreshBt(); Connect.refreshOutputs(); }
    function go(p) { Island.ccPage = p === "main" ? "" : p; }
    function darkLight() {
        const pair = { glass: "glass-light", "glass-light": "glass", obsidian: "paper", paper: "obsidian", midnight: "sand", sand: "midnight", slate: "paper" };
        if (!Connect.fake) Settings.setTheme(pair[Settings.theme] || (Theme.light ? "obsidian" : "paper"));
    }
    component Back: RowLayout { property string title: ""; Layout.fillWidth: true
        Btn { Layout.preferredWidth: Theme.sp(34); Layout.preferredHeight: Theme.sp(30); onClicked: cc.go("main"); Glyph { anchors.centerIn: parent; text: ""; font.pixelSize: Theme.fsSmall } }
        Label { text: parent.title; font.weight: Font.DemiBold; font.pixelSize: Theme.fsL; elide: Text.ElideNone; Layout.fillWidth: true }
        Label { visible: Connect.fake; text: "sample data"; color: Theme.muted; font.pixelSize: Theme.fsXs; elide: Text.ElideNone } }

    PageStack {
        id: stack
        x: cc.pad; y: cc.pad; width: parent.width - cc.pad * 2
        current: cc.page

        // ---------------- overview
        Item { property string pageId: "main"; implicitHeight: mainCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: mainCol; width: parent.width; spacing: Theme.s2
                RowLayout { Layout.fillWidth: true; spacing: Theme.s2
                    Tile { Layout.fillWidth: true; wide: true; icon: ""; label: "Wi-Fi"; chevron: true; highlighted: cc.hl === "network"
                        sub: Connect.fake ? "Sample Home" : (Sys.wifiOn ? (Sys.netUp ? Sys.netName : "Not connected") : "Off"); active: Connect.fake || Sys.wifiOn
                        onClicked: if (!Connect.fake) Sys.setWifi(!Sys.wifiOn); onDetail: cc.go("wifi") }
                    Tile { Layout.fillWidth: true; wide: true; icon: ""; label: "Bluetooth"; chevron: true; highlighted: cc.hl === "bluetooth"
                        sub: Connect.fake ? "Sample Headphones" : (Sys.btOn ? (Sys.btDevices.length > 0 ? Sys.btDevices[0] : "On") : "Off"); active: Connect.fake || Sys.btOn
                        onClicked: if (!Connect.fake) Sys.setBt(!Sys.btOn); onDetail: cc.go("bt") } }
                GridLayout { Layout.fillWidth: true; columns: 4; columnSpacing: Theme.s2; rowSpacing: Theme.s2
                    Tile { Layout.fillWidth: true; icon: ""; label: "Focus"; active: Notifs.dnd; highlighted: cc.hl === "notifications"; chevron: false; onClicked: Connect.setFocusMode(Notifs.dnd ? "off" : "dnd") }
                    Tile { Layout.fillWidth: true; icon: ""; label: Theme.light ? "Light" : "Dark"; active: false; onClicked: cc.darkLight() }
                    Tile { visible: Connect.hasNight; Layout.fillWidth: true; icon: ""; label: "Night"; active: Connect.night; onClicked: Connect.toggleNight() }
                    Tile { visible: Connect.hasProfile; Layout.fillWidth: true; icon: ""; label: ({ "power-saver": "Saver", balanced: "Balanced", performance: "Fast" })[Connect.profile] || "Power"; active: Connect.profile === "performance"; onClicked: cc.go("power") }
                    Tile { Layout.fillWidth: true; icon: Sys.micMuted ? "" : ""; label: "Mic"; active: Sys.micMuted; onClicked: if (!Connect.fake) Sys.toggleMicMute() }
                    Tile { Layout.fillWidth: true; icon: ""; label: "Shot"; onClicked: if (!Connect.fake) { Island.reset(); Niri.run(["screenshot"]); } }
                    Tile { visible: Connect.hasCaffeine; Layout.fillWidth: true; icon: ""; label: "Awake"; active: Connect.caffeine; onClicked: Connect.toggleCaffeine() }
                    Tile { Layout.fillWidth: true; icon: ""; label: "Display"; onClicked: cc.go("display") } }
                RowLayout { Layout.fillWidth: true; spacing: Theme.s2
                    SliderBar { Layout.fillWidth: true; icon: Connect.fake ? "" : Sys.volGlyph; value: cc.vol; highlighted: cc.hl === "volume"
                        onMoved: v => { if (Connect.fake) cc.sampleVol = v; else Sys.setVolume(v); }; onIconClicked: if (!Connect.fake) Sys.toggleMute() }
                    Btn { Layout.preferredWidth: Theme.sp(30); Layout.preferredHeight: Theme.sp(44); onClicked: cc.go("sound"); Glyph { anchors.centerIn: parent; text: ""; font.pixelSize: Theme.fsSmall } } }
                SliderBar { visible: Sys.brightAvail || Connect.fake; Layout.fillWidth: true; icon: ""; value: cc.bright; highlighted: cc.hl === "brightness"
                    onMoved: v => { if (Connect.fake) cc.sampleBright = v; else Sys.setBrightness(v); } }
                Rectangle { visible: Media.has; Layout.fillWidth: true; implicitHeight: Theme.sp(58); radius: Theme.corner(Theme.tile) * 0.7; color: Theme.chip
                    Row { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; spacing: Theme.s3; width: parent.width - Theme.s3 * 2
                        Rectangle { width: Theme.sp(38); height: width; radius: Theme.s2; color: Theme.chipHover; clip: true
                            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; sourceSize.width: 80; sourceSize.height: 80; asynchronous: true } }
                        Column { width: parent.width - Theme.sp(38) - Theme.sp(96) - Theme.s3 * 2; anchors.verticalCenter: parent.verticalCenter
                            Label { width: parent.width; text: Media.title; font.weight: Font.DemiBold } Label { width: parent.width; text: Media.artist; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
                        Row { spacing: Theme.s1; anchors.verticalCenter: parent.verticalCenter
                            IconButton { icon: ""; onClicked: Media.prev() } IconButton { icon: Media.playing ? "" : ""; active: true; onClicked: Media.toggle() } IconButton { icon: ""; onClicked: Media.next() } } } }
                Rectangle { visible: Sys.hasBattery; Layout.fillWidth: true; implicitHeight: Theme.sp(40); radius: Theme.corner(Theme.tile) * 0.7; color: Theme.chip; border.width: cc.hl === "battery" ? 2 : 0; border.color: Theme.text
                    Rectangle { height: parent.height; width: parent.width * Sys.batteryPct / 100; radius: parent.radius; color: Sys.batteryPct < 15 && !Sys.charging ? Theme.bad : Theme.good; opacity: 0.55 }
                    Label { x: Theme.s3; anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; elide: Text.ElideNone
                        text: Sys.batteryPct + "%  ·  " + (Sys.charging ? "Charging" : "On battery") + (Sys.batterySecs > 0 ? "  ·  " + Math.floor(Sys.batterySecs / 3600) + " h " + Math.floor((Sys.batterySecs % 3600) / 60) + " min" : "") }
                    MouseArea { anchors.fill: parent; onClicked: cc.go("power") } }
                Label { visible: Connect.fake; text: "Sample data (test mode); nothing real is changed"; color: Theme.muted; font.pixelSize: Theme.fsXs; elide: Text.ElideNone }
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
                                Glyph { text: ""; opacity: 0.35 + 0.65 * modelData.signal / 100; color: modelData.active ? Theme.accent : Theme.text }
                                Label { text: modelData.ssid; font.weight: modelData.active ? Font.DemiBold : Font.Normal; Layout.fillWidth: true }
                                Glyph { visible: modelData.secure; text: ""; font.pixelSize: Theme.fsSmall; color: Theme.muted }
                                Btn { Layout.preferredWidth: cl.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); active: !modelData.active
                                    onClicked: { if (modelData.active) Connect.disconnectWifi(); else if (modelData.secure && !modelData.known && Connect.knownNames.indexOf(modelData.ssid) < 0) pw.visible = true; else Connect.connectWifi(modelData.ssid, ""); }
                                    Label { id: cl; anchors.centerIn: parent; text: modelData.active ? "Disconnect" : "Connect"; font.pixelSize: Theme.fsSmall; color: modelData.active ? Theme.text : Theme.accentText; elide: Text.ElideNone } } }
                            RowLayout { id: pw; visible: false; Layout.fillWidth: true; spacing: Theme.s2
                                Field { id: pwf; Layout.fillWidth: true; secret: true; placeholder: "Password"; releaseOnAccept: true
                                    onAccepted: t => { Connect.connectWifi(modelData.ssid, t); text = ""; pw.visible = false; } }
                                Btn { Layout.preferredWidth: Theme.sp(34); Layout.preferredHeight: Theme.sp(32); onClicked: { Connect.connectWifi(modelData.ssid, pwf.text); pwf.text = ""; pw.visible = false; }
                                    Glyph { anchors.centerIn: parent; text: ""; font.pixelSize: Theme.fsSmall } } } } } }
                Label { visible: Connect.knownNames.length > 0; text: "Known: " + Connect.knownNames.join(", "); color: Theme.muted; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
            } }

        // ---------------- Bluetooth
        Item { property string pageId: "bt"; implicitHeight: btCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: btCol; width: parent.width; spacing: Theme.s2
                Back { title: "Bluetooth" }
                RowLayout { Layout.fillWidth: true
                    Label { text: "Devices"; color: Theme.muted; Layout.fillWidth: true }
                    Btn { Layout.preferredWidth: Theme.sp(70); Layout.preferredHeight: Theme.sp(26); onClicked: Connect.refreshBt(); Label { anchors.centerIn: parent; text: "Refresh"; font.pixelSize: Theme.fsSmall } }
                    Toggle { checked: Connect.fake || Sys.btOn; onToggled: c => { if (!Connect.fake) Sys.setBt(c); } } }
                Repeater { model: Connect.btList.slice(0, 8)
                    Rectangle { required property var modelData; Layout.fillWidth: true; implicitHeight: Theme.sp(44); radius: Theme.corner(Theme.tile) * 0.5; color: Theme.chip
                        RowLayout { anchors.fill: parent; anchors.leftMargin: Theme.s3; anchors.rightMargin: Theme.s3; spacing: Theme.s2
                            Glyph { text: ""; color: modelData.connected ? Theme.accent : Theme.muted }
                            ColumnLayout { Layout.fillWidth: true; spacing: 0
                                Label { Layout.fillWidth: true; text: modelData.name; font.weight: modelData.connected ? Font.DemiBold : Font.Normal }
                                Label { Layout.fillWidth: true; text: (modelData.connected ? "Connected" : (modelData.paired ? "Paired" : "Nearby")) + (modelData.battery >= 0 ? "  ·  " + modelData.battery + "%" : ""); color: Theme.muted; font.pixelSize: Theme.fsSmall } }
                            Btn { Layout.preferredWidth: bl.implicitWidth + Theme.s4; Layout.preferredHeight: Theme.sp(26); active: !modelData.connected; onClicked: Connect.btToggle(modelData.mac, !modelData.connected)
                                Label { id: bl; anchors.centerIn: parent; text: modelData.connected ? "Disconnect" : "Connect"; font.pixelSize: Theme.fsSmall; color: modelData.connected ? Theme.text : Theme.accentText; elide: Text.ElideNone } } } } }
            } }

        // ---------------- Sound
        Item { property string pageId: "sound"; implicitHeight: sndCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: sndCol; width: parent.width; spacing: Theme.s2
                Back { title: "Sound" }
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
                        SliderBar { Layout.fillWidth: true; Layout.preferredHeight: Theme.sp(30); icon: ""; value: modelData.volume; onMoved: v => Connect.setStreamVolume(modelData, v) } } }
            } }

        // ---------------- Display
        Item { property string pageId: "display"; implicitHeight: dispCol.implicitHeight; implicitWidth: parent ? parent.width : 0
            ColumnLayout { id: dispCol; width: parent.width; spacing: Theme.s2
                Back { title: "Display" }
                Repeater { model: Connect.outputs
                    Rectangle { required property var modelData; Layout.fillWidth: true; implicitHeight: oc.implicitHeight + Theme.s3 * 2; radius: Theme.corner(Theme.tile) * 0.5; color: Theme.chip
                        ColumnLayout { id: oc; x: Theme.s3; y: Theme.s3; width: parent.width - Theme.s3 * 2; spacing: Theme.s2
                            Label { text: modelData.name; font.weight: Font.DemiBold }
                            Label { text: modelData.mode + "  ·  scale " + modelData.scale; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone }
                            Segmented { options: [1, 1.25, 1.5, 2].map(x => ({ id: x, label: "×" + x })); current: modelData.scale; onPicked: id => Connect.applyScale(modelData.name, id) } } } }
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
                    IconButton { icon: ""; onClicked: Settings.set("focusMinutes", Settings.focusMinutes - 5) }
                    Label { text: Settings.focusMinutes + " min"; Layout.preferredWidth: Theme.sp(60); horizontalAlignment: Text.AlignHCenter; elide: Text.ElideNone }
                    IconButton { icon: ""; onClicked: Settings.set("focusMinutes", Settings.focusMinutes + 5) } }
                RowLayout { Layout.fillWidth: true
                    Label { text: Focus.text; font.pixelSize: Theme.fsXl; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Btn { Layout.preferredWidth: Theme.sp(70); Layout.preferredHeight: Theme.sp(30); active: true; onClicked: Focus.toggle(); Label { anchors.centerIn: parent; text: Focus.running ? "Pause" : "Start"; color: Theme.accentText } } }
                Label { text: "Notifications are held while a mode other than Off is active. Urgent ones still show."; color: Theme.muted; font.pixelSize: Theme.fsSmall; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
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
