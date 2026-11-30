import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../services"
import "../components"

// App, window and settings launcher with a safe calculator, living inside the island.
Item {
    id: c
    property string scrName: ""
    readonly property int rowH: Theme.sp(40)
    readonly property int shownRows: Math.min(8, results.length)
    implicitWidth: Theme.sp(580 * Settings.islandScale)
    implicitHeight: Theme.sp(16) + field.implicitHeight + (shownRows > 0 ? Theme.sp(8) + shownRows * rowH : 0) + (badge.visible ? Theme.sp(32) : 0) + Theme.sp(16)

    // ---- calculator: tokenizer plus recursive descent, no eval of any kind
    function calc(src) {
        const s = src.replace(/×/g, "*").replace(/÷/g, "/");
        if (!/^[0-9+\-*\/%^().\s]+$/.test(s) || !/[0-9]/.test(s) || !/[+\-*\/%^(]/.test(s.trim().replace(/^-/, ""))) return null;
        let i = 0;
        const ws = () => { while (s[i] === " ") i++; };
        function num() {
            ws();
            const m = /^(\d+\.?\d*|\.\d+)/.exec(s.substring(i));
            if (!m) return NaN;
            i += m[0].length; return parseFloat(m[0]);
        }
        function prim() {
            ws();
            if (s[i] === "(") { i++; const v = expr(); ws(); if (s[i] !== ")") return NaN; i++; return v; }
            return num();
        }
        function unary() { ws(); if (s[i] === "-") { i++; return -unary(); } if (s[i] === "+") { i++; return unary(); } return prim(); }
        function pow() { const b = unary(); ws(); if (s[i] === "^") { i++; return Math.pow(b, pow()); } return b; }
        function term() {
            let v = pow();
            for (;;) { ws(); const o = s[i];
                if (o === "*") { i++; v *= pow(); } else if (o === "/") { i++; v /= pow(); } else if (o === "%") { i++; v %= pow(); } else return v; }
        }
        function expr() {
            let v = term();
            for (;;) { ws(); const o = s[i];
                if (o === "+") { i++; v += term(); } else if (o === "-") { i++; v -= term(); } else return v; }
        }
        const r = expr(); ws();
        if (i !== s.length || !isFinite(r)) return null;
        return String(+r.toPrecision(12));
    }
    function actions() {
        const a = [{ name: "Open settings", sub: "Settings", icon: "", run: () => Ui.pin("settings", c.scrName, 0) },
                   { name: "Next theme", sub: "Settings", icon: "", run: () => Settings.cycleTheme() },
                   { name: "Next bar style", sub: "Settings", icon: "", run: () => Settings.cycleBarStyle() },
                   { name: "Toggle quiet notifications", sub: "Settings", icon: "", run: () => { Notifs.dnd = !Notifs.dnd; } },
                   { name: "Start or pause focus timer", sub: "Focus", icon: "", run: () => Focus.toggle() }];
        for (const s of Settings.styles) a.push({ name: "Bar style: " + s, sub: "Settings", icon: "", run: () => Settings.setBarStyle(s) });
        for (const t of Settings.themeIds) a.push({ name: "Theme: " + t, sub: "Settings", icon: "", run: () => Settings.setTheme(t) });
        return a;
    }
    function score(name, q) {
        const n = name.toLowerCase();
        if (n === q) return 100; if (n.startsWith(q)) return 80;
        const i = n.indexOf(q); if (i >= 0) return i === 0 || n[i - 1] === " " ? 60 : 40;
        return -1;
    }
    readonly property string query: field.text.trim()
    readonly property var results: {
        if (!c.visible) return [];
        const q = query.toLowerCase();
        const out = [];
        const cv = q !== "" ? calc(query) : null;
        if (cv !== null) out.push({ kind: "calc", name: "= " + cv, sub: "Enter copies the result", value: cv, glyph: "", s: 1000 });
        const add = (list, kind) => { for (const e of list) { const s = q === "" ? 1 : score(e.name, q); if (s >= 0) out.push(Object.assign({}, e, { kind: kind, s: s })); } };
        add(DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({ name: e.name, sub: e.genericName || e.comment || "App", entry: e, icon: e.icon })), "app");
        if (q !== "") add(Niri.windows.map(w => ({ name: w.title || w.app_id || "Window", sub: "Window", win: w, iconPath: Niri.iconFor(w.app_id), glyph: "" })), "win");
        if (q !== "") add(c.actions().map(a => Object.assign(a, { glyph: a.icon, icon: "" })), "act");
        const rest = out.filter(o => o.kind !== "calc").sort((a, b) => b.s - a.s).slice(0, q === "" ? 6 : 40);
        const res = out.filter(o => o.kind === "calc").concat(rest);
        if (q !== "") res.push({ kind: "ai", name: "Ask AI: " + query, sub: "Assistant", glyph: "", s: 0 });
        return res;
    }
    function choose(r) {
        if (!r) return;
        if (r.kind === "ai") { Island.openAi(c.scrName, query, true); return; }
        Island.closeUser();
        if (r.kind === "app") r.entry.execute();
        else if (r.kind === "win") Niri.focusWindow(r.win.id);
        else if (r.kind === "act") r.run();
        else if (r.kind === "calc") { Island.copy(r.value); Island.osd("custom", "", "Copied", -1, 1400, r.value); }
    }
    onVisibleChanged: if (visible) { field.text = ""; list.currentIndex = 0; field.focusEntry(); }

    Field { id: field; x: Theme.sp(16); y: Theme.sp(16); width: parent.width - Theme.sp(32); big: true; placeholder: "Search apps, windows, actions, or type a sum"
        onAccepted: t => c.choose(c.results[list.currentIndex])
        Keys.onDownPressed: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1)
        Keys.onUpPressed: list.currentIndex = Math.max(0, list.currentIndex - 1)
        Keys.onTabPressed: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1) }
    ListView {
        id: list
        x: Theme.sp(10); y: field.y + field.height + Theme.sp(8); width: parent.width - Theme.sp(20); height: c.shownRows * c.rowH
        clip: true; model: c.results; currentIndex: 0; reuseItems: true; boundsBehavior: Flickable.StopAtBounds
        onCountChanged: currentIndex = 0
        highlightFollowsCurrentItem: true; highlightMoveDuration: 0
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            width: list.width; height: c.rowH
            Rectangle { anchors.fill: parent; anchors.margins: 2; radius: height / 2.6; color: row.index === list.currentIndex ? Theme.chipHover : "transparent"
                border.width: row.index === list.currentIndex ? 1 : 0; border.color: Theme.rim }
            Row { anchors.fill: parent; anchors.leftMargin: Theme.sp(12); spacing: Theme.sp(12)
                Item { width: Theme.sp(24); height: parent.height
                    Image { id: ic; anchors.centerIn: parent; width: Theme.sp(24); height: width; sourceSize.width: 48; sourceSize.height: 48; fillMode: Image.PreserveAspectFit; asynchronous: true
                        source: row.modelData.iconPath ? row.modelData.iconPath : (row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""); visible: status === Image.Ready }
                    Glyph { anchors.centerIn: parent; visible: ic.status !== Image.Ready; text: row.modelData.glyph || ""; color: row.modelData.kind === "ai" ? Theme.accent : Theme.muted } }
                Label { anchors.verticalCenter: parent.verticalCenter; width: parent.width - Theme.sp(24) - Theme.sp(150); text: row.modelData.name; font.weight: row.modelData.kind === "calc" ? Font.DemiBold : Font.Normal; font.pixelSize: Theme.fs + 1 }
                Label { anchors.verticalCenter: parent.verticalCenter; width: Theme.sp(120); text: row.modelData.sub; color: Theme.muted; font.pixelSize: Theme.fsSmall; horizontalAlignment: Text.AlignRight } }
            MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onPositionChanged: list.currentIndex = row.index
                onClicked: c.choose(row.modelData) }
        }
    }
    NotifBadge { id: badge; x: Theme.sp(16); y: list.y + list.height + Theme.sp(8); width: parent.width - Theme.sp(32) }
}
