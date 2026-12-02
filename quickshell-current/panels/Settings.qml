pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../core"
import "../services"
import "../ui"
import "../shared/ids.js" as Ids

// All settings. Look settings are the ones both shells share; the rest belongs to Current.
Item {
    id: p
    property var field: null
    property var slot: null
    property int idx: 0

    function switchToIslands() {
        if (Cfg.test) return;
        Cur.dismiss();
        Quickshell.execDetached([
            "sh", "-c",
            "command -v modex-ctl >/dev/null 2>&1 && exec modex-ctl shell islands; [ -x \"$1\" ] && exec \"$1\" shell islands; [ -x \"$2\" ] && exec \"$2\" shell islands",
            "sh", Cfg.home + "/.local/bin/modex-ctl", Cfg.modexDir + "/scripts/modex-ctl"
        ]);
    }

    component Val: Item {
        id: valItem
        property string label: ""
        property string key: ""
        property real lo: 0
        property real hi: 1
        property real step: 1
        property string unit: ""
        readonly property real cur: (Cfg.cur && typeof Cfg.cur[key] === "number") ? Cfg.cur[key] : lo
        implicitWidth: 200; implicitHeight: 52; height: 52
        CText { text: valItem.label; px: 14; maxW: Math.max(40, valItem.width - 80) }
        CText { x: valItem.width - width; text: (Math.round(valItem.cur / valItem.step) * valItem.step).toFixed(valItem.step < 1 ? 1 : 0) + valItem.unit; px: 12; bold: true; color: Pal.accent }
        CSlider {
            y: 24; width: valItem.width; height: 26; field: p.field
            value: (valItem.cur - valItem.lo) / Math.max(0.0001, valItem.hi - valItem.lo)
            onDragStarted: Cfg.begin()
            onMoved: x => {
                const raw = Math.round((valItem.lo + x * (valItem.hi - valItem.lo)) / valItem.step) * valItem.step;
                const clamped = Number(raw.toFixed(valItem.step < 1 ? 1 : 0));
                Cfg.live(valItem.key, Math.max(valItem.lo, Math.min(valItem.hi, clamped)));
            }
        }
    }

    component Section: Column {
        id: sec
        property string title: ""
        spacing: 10
        Head { text: sec.title }
    }

    // Header
    Item {
        x: 16; y: 12
        width: Math.max(40, p.width - 32); height: 30
        CText { anchors.verticalCenter: parent.verticalCenter; text: "Settings"; bold: true; px: 16; boxH: 24 }
        Item {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: undoRow.width + 20; height: 28
            opacity: Cfg.canUndo ? 1 : 0.4
            Rectangle { anchors.fill: parent; radius: 14; color: undoMa.containsMouse && Cfg.canUndo ? Pal.chipHover : Pal.chip }
            Row { id: undoRow; anchors.centerIn: parent; spacing: 6; height: 20
                Icon { anchors.verticalCenter: parent.verticalCenter; size: 14; name: "undo" }
                CText { text: "Undo"; px: 12 } }
            MouseArea { id: undoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Cfg.canUndo ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: Cfg.undo() }
        }
    }

    Flickable {
        id: fl
        x: 16; y: 56
        width: Math.max(40, p.width - 32); height: Math.max(40, p.height - 66)
        contentHeight: col.implicitHeight + 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: fl.width
            spacing: 28

            Seg { width: col.width; current: Bus.settingsPage; onPicked: id => { Bus.settingsPage = id; fl.contentY = 0; }
                options: [{ id: "shell", label: "Shell" }, { id: "assistant", label: "Assistant" }] }
            Loader { width: col.width; active: Bus.settingsPage === "assistant"; visible: active; sourceComponent: Component { AiPrefs { field: p.field; idx: p.idx } } }
            Column { width: col.width; spacing: 28; visible: Bus.settingsPage === "shell"
            Section {
                width: col.width; title: "At rest"
                Seg { width: col.width; current: Cfg.rest; onPicked: id => Cfg.set("rest", id)
                    options: [{ id: "hidden", label: "Hidden" }, { id: "minimal", label: "Minimal" }, { id: "line", label: "Line" }] }
                Val { visible: Cfg.rest === "line"; width: col.width; label: "Line thickness"; key: "thickness"; lo: 2; hi: 6; unit: " px" }
            }
            Section {
                width: col.width; title: "Theme"
                ThemeGrid { width: col.width }
            }
            Section {
                width: col.width; title: "Material"
                Seg { width: col.width; current: Cfg.material; onPicked: id => Cfg.set("material", id)
                    options: [{ id: "liquid", label: "Liquid Glass" }, { id: "frosted", label: "Frosted" }, { id: "solid", label: "Solid" }, { id: "black", label: "Black" }] }
                Head { text: "Shape" }
                Seg { width: col.width; current: Cfg.shape; onPicked: id => Cfg.set("shape", id)
                    options: [{ id: "pill", label: "Pill" }, { id: "round", label: "Round" }, { id: "soft", label: "Soft" }, { id: "rectangle", label: "Square" }] }
                Head { text: "Density" }
                Seg { width: col.width; current: Cfg.density; onPicked: id => Cfg.set("density", id)
                    options: [{ id: "compact", label: "Compact" }, { id: "normal", label: "Normal" }, { id: "roomy", label: "Roomy" }] }
                Head { text: "Size" }
                Seg { width: col.width; current: String(Cfg.scale); onPicked: id => Cfg.set("scale", Number(id))
                    options: [{ id: "0.9", label: "Small" }, { id: "1", label: "Normal" }, { id: "1.15", label: "Large" }, { id: "1.3", label: "Largest" }] }
                Head { text: "Accent" }
                Row {
                    spacing: 12; height: 28
                    Repeater {
                        model: ["#8FB8E8", "#7FC4B0", "#E2B585", "#CF9BF0", "#FF8E85"]
                        Rectangle {
                            id: ac; required property string modelData; width: 28; height: 28; radius: 14; color: modelData
                            Icon { anchors.centerIn: parent; size: 14; name: "check"; color: "#101214"; visible: Cfg.accent.toLowerCase() === ac.modelData.toLowerCase() }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.set("accent", ac.modelData) }
                        }
                    }
                    Item { width: rt.width + 24; height: 28
                        Rectangle { anchors.fill: parent; radius: 14; color: rstMa.containsMouse ? Pal.chipHover : Pal.chip }
                        CText { id: rt; anchors.centerIn: parent; text: "Theme"; px: 12; color: Cfg.accent === "" ? Pal.text : Pal.muted }
                        MouseArea { id: rstMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Cfg.set("accent", "") } }
                }
            }
            Section {
                width: col.width; title: "Motion"
                Seg { width: col.width; current: Cfg.mode; onPicked: id => Cfg.set("mode", id)
                    options: [{ id: "clean", label: "Calm" }, { id: "liquid", label: "Liquid" }] }
                Val { width: col.width; label: "Fluidity"; key: "fluidity"; lo: 0.5; hi: 1.6; step: 0.1 }
                Val { width: col.width; label: "Hover delay"; key: "delay"; lo: 0; hi: 300; step: 10; unit: " ms" }
                Val { visible: Cfg.rest === "line" && Cfg.mode === "liquid"; width: col.width; label: "Swell towards the pointer"; key: "swell"; lo: 0; hi: 24; unit: " px" }
                Row1 { width: col.width; icon: "play"; label: "Animations"; sub: Cfg.motion ? "on" : "off"; onClicked: Cfg.set("motion", !Cfg.motion) }
            }
            Section {
                width: col.width; title: "Notifications and time"; spacing: 4
                Val { width: col.width; label: "Stay for"; key: "notifSeconds"; lo: 2; hi: 20; unit: " s" }
                Row1 { width: col.width; icon: "bell"; label: "Quiet (only urgent ones)"; sub: Notifs.dnd ? "on" : "off"; onClicked: Notifs.dnd = !Notifs.dnd }
                Row1 { width: col.width; icon: "clock"; label: "24 hour clock"; sub: Cfg.clock24 ? "on" : "off"; onClicked: Cfg.set("clock24", !Cfg.clock24) }
                Row1 { width: col.width; icon: "clock"; label: "Show seconds"; sub: Cfg.seconds ? "on" : "off"; onClicked: Cfg.set("seconds", !Cfg.seconds) }
            }
            Section {
                width: col.width; title: "Assistant"
                CText { text: Cfg.ai.perMinute + " questions a minute, " + Cfg.ai.perDay + " a day" + (AiService.dayLeft >= 0 ? "  (" + AiService.dayLeft + " left today)" : ""); px: 12; color: Pal.muted; maxW: col.width }
            }
            Section {
                width: col.width; title: "On hover and at the edges"; spacing: 4
                Row1 { width: col.width; icon: "layers"; label: "Hovering the time shows activities"; sub: Cfg.splitOn ? "on" : "off"; onClicked: Cfg.set("splitOn", !Cfg.splitOn) }
                Repeater { model: Ids.DATA.splitKinds
                    Row1 { required property string modelData; width: col.width; label: Ids.DATA.splitLabels[modelData] || modelData; readonly property bool has: Cfg.splitKinds.indexOf(modelData) >= 0; sub: has ? "on" : "off"
                        onClicked: Cfg.set("splitKinds", has ? Cfg.splitKinds.filter(x => x !== modelData) : Cfg.splitKinds.concat([modelData])) } }
                Head { text: "Edge lights" }
                Repeater { model: Ids.DATA.gauges
                    Row1 { required property string modelData; width: col.width; label: Ids.DATA.gaugeLabels[modelData] || modelData; readonly property bool has: Cfg.gauges.indexOf(modelData) >= 0; sub: has ? "on" : "off"
                        onClicked: Cfg.set("gauges", has ? Cfg.gauges.filter(x => x !== modelData) : Cfg.gauges.concat([modelData])) } }
                Head { text: "Suggestions" }
                Repeater { model: Ids.DATA.suggestKinds
                    Row1 { required property string modelData; width: col.width; label: Ids.DATA.suggestLabels[modelData] || modelData; readonly property bool has: Cfg.suggest.indexOf(modelData) >= 0; sub: has ? "on" : "off"
                        onClicked: Cfg.set("suggest", has ? Cfg.suggest.filter(x => x !== modelData) : Cfg.suggest.concat([modelData])) } }
            }
            Section {
                width: col.width; title: "Shell"; spacing: 4
                Row1 { width: col.width; icon: "layers"; label: "Switch to Islands"; onClicked: p.switchToIslands() }
                Row1 { width: col.width; icon: "undo"; label: "Back to the defaults"; onClicked: Cfg.reset() }
                Repeater {
                    model: Quickshell.screens
                    CText { required property var modelData; x: 8; text: modelData ? (modelData.name + "  " + modelData.width + " x " + modelData.height) : ""; px: 12; color: Pal.muted; maxW: col.width - 8 }
                }
            }
            }
        }
    }
}
