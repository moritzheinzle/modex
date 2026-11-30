import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../core"
import "../services"
import "../components"

// App/window/action launcher (namespace modex-launcher). Opens on the focused output.
PanelWindow {
    id: win
    required property var scr
    screen: scr
    readonly property bool shown: Ui.launcherOpen && Ui.launcherScreen === scr.name
    visible: shown
    anchors { top: true }
    margins.top: Math.round(scr.height * 0.16)
    implicitWidth: Theme.sp(560)
    implicitHeight: Theme.sp(440)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "modex-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: box }
    BackgroundEffect.blurRegion: Theme.blur ? blurShape : null
    Region { id: blurShape; item: box; radius: Theme.radius }


    function actions() {
        const a = [{ kind: "act", name: "Open settings", sub: "Settings", run: () => Ui.pin("settings", win.scr.name, win.width / 2) },
                   { kind: "act", name: "Next theme", sub: "Settings", run: () => Settings.cycleTheme() },
                   { kind: "act", name: "Next bar style", sub: "Settings", run: () => Settings.cycleBarStyle() }];
        for (const s of Settings.styles) a.push({ kind: "act", name: "Bar style: " + s, sub: "Settings", run: () => Settings.setBarStyle(s) });
        for (const t of Settings.themeIds) a.push({ kind: "act", name: "Theme: " + t, sub: "Settings", run: () => Settings.setTheme(t) });
        return a;
    }
    function score(name, q) {
        const n = name.toLowerCase();
        if (n === q) return 100; if (n.startsWith(q)) return 80;
        const i = n.indexOf(q); if (i >= 0) return i === 0 || n[i - 1] === " " ? 60 : 40;
        return -1;
    }
    readonly property var results: {
        if (!shown) return [];
        const q = field.text.trim().toLowerCase();
        const out = [];
        if (q !== "") out.push({ kind: "ai", name: "Ask AI: " + field.text.trim(), sub: "Assistant", s: 1 });
        const add = (list, kind) => { for (const e of list) { const s = q === "" ? 1 : score(e.name, q); if (s >= 0) out.push(Object.assign({}, e, { kind: e.kind || kind, s: s })); } };
        add(DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ name: e.name, sub: e.genericName || e.comment || "App", entry: e, icon: e.icon })), "app");
        add(Niri.windows.map(w => ({ name: w.title || w.app_id, sub: "Window", win: w, icon: "" })), "win");
        add(win.actions(), "act");
        const rest = out.filter(o => o.kind !== "ai").sort((a, b) => b.s - a.s).slice(0, 40);
        return out.filter(o => o.kind === "ai").concat(rest);
    }
    function choose(r) {
        if (!r) return;
        Ui.dismiss();
        if (r.kind === "app") r.entry.execute();
        else if (r.kind === "win") Niri.focusWindow(r.win.id);
        else if (r.kind === "act") r.run();
        else if (r.kind === "ai") { AiService.ask(field.text); Ui.pin("ai", win.scr.name, win.scr.width / 2); }
    }
    onShownChanged: if (shown) { field.text = ""; list.currentIndex = 0; field.focusEntry(); }

    PanelFrame {
        id: box
        width: win.width; height: Math.min(win.height, Theme.sp(80) + Math.min(10, win.results.length) * Theme.sp(36))
        pad: Theme.pad
        Column {
            width: parent.width; spacing: Theme.sp(8)
            Field { id: field; width: parent.width; placeholder: "Search apps, windows, actions"
                onAccepted: t => win.choose(win.results[list.currentIndex])
                Keys.onDownPressed: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1)
                Keys.onUpPressed: list.currentIndex = Math.max(0, list.currentIndex - 1) }
            ListView {
                id: list
                width: parent.width; height: Math.min(10, win.results.length) * Theme.sp(36); clip: true; model: win.results; currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                onCountChanged: currentIndex = 0
                delegate: Chip {
                    width: list.width; height: Theme.sp(34); active: false
                    color: index === list.currentIndex ? Theme.chipHover : "transparent"
                    onClicked: win.choose(modelData)
                    Row { anchors.fill: parent; anchors.leftMargin: 8; spacing: 10
                        Item { width: Theme.sp(20); height: parent.height
                            Image { anchors.centerIn: parent; width: Theme.sp(20); height: width; source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""; sourceSize.width: 40; visible: status === Image.Ready; asynchronous: true }
                            Glyph { anchors.centerIn: parent; text: modelData.kind === "ai" ? "" : modelData.kind === "act" ? "" : modelData.kind === "win" ? "" : ""; color: Theme.muted
                                visible: parent.children[0].status !== Image.Ready } }
                        Label { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.sp(150); text: modelData.name }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: modelData.sub; color: Theme.muted; font.pixelSize: Theme.fsSmall } }
                }
            }
        }
    }
}
