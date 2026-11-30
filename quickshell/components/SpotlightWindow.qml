import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../config"
import "../services"
import "."

PanelWindow {
    id: root

    anchors {
        top: true
        left: true
        right: true
    }
    margins.top: 110
    implicitHeight: 420
    exclusionMode: ExclusionMode.Ignore

    color: "transparent"
    visible: Config.spotlightOpen

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Config.spotlightOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: card
    }

    // Keyboard shortcuts & focus handling
    // We attach focus to the search input when spotlight opens
    onVisibleChanged: {
        if (visible) {
            searchBox.text = "";
            selectedIndex = 0;
            searchBox.forceActiveFocus();
        }
    }

    property string query: searchBox.text.trim()
    property int selectedIndex: 0

    // Unified list items computation
    property var results: {
        let items = [];
        let q = root.query;

        // 1. Instant Inline Math
        if (q.length > 0 && /^[0-9+\-*/().\s]+$/.test(q) && /[0-9]/.test(q) && /[+\-*/()]/.test(q)) {
            try {
                let val = Function("return (" + q + ")")();
                if (val !== undefined && !isNaN(val) && isFinite(val)) {
                    items.push({
                        type: "math",
                        title: "= " + val,
                        subtitle: "Calculated result",
                        icon: "calculator",
                        action: () => {
                            // Copy to clipboard or insert
                            clipboardProc.command = ["wl-copy", String(val)];
                            clipboardProc.running = true;
                            Config.spotlightOpen = false;
                        }
                    });
                }
            } catch (e) {}
        }

        // 4. Quick Actions
        let quickActions = [
            { key: "overview", title: "Toggle Workspace Overview", subtitle: "Niri window overview", icon: "grid" },
            { key: "screenshot", title: "Take Screenshot", subtitle: "Capture screen region or window", icon: "camera" },
            { key: "obsidian", title: "Switch Theme: Obsidian", subtitle: "Dark obsidian theme", icon: "moon" },
            { key: "glass", title: "Switch Theme: Liquid Glass", subtitle: "Translucent glass theme", icon: "layout" },
            { key: "paper", title: "Switch Theme: Paper", subtitle: "Light paper theme", icon: "sun" },
            { key: "graphite", title: "Switch Theme: Graphite", subtitle: "Minimal graphite theme", icon: "square" },
            { key: "midnight", title: "Switch Theme: Midnight OLED", subtitle: "True black midnight theme", icon: "shield" },
            { key: "sand", title: "Switch Theme: Sand", subtitle: "Warm sand theme", icon: "cpu" },
            { key: "pomodoro", title: "Start Pomodoro Timer", subtitle: "25m focus session", icon: "clock" }
        ];

        let qLower = q.toLowerCase();
        if (q.startsWith(">")) {
            let sub = q.substring(1).trim().toLowerCase();
            for (let act of quickActions) {
                if (sub === "" || act.key.includes(sub) || act.title.toLowerCase().includes(sub)) {
                    items.push({
                        type: "action",
                        title: act.title,
                        subtitle: "Quick Action (>" + act.key + ")",
                        icon: act.icon,
                        action: (k => () => {
                            Config.spotlightOpen = false;
                            if (k === "overview") {
                                actionProc.command = ["niri", "msg", "action", "toggle-overview"];
                            } else if (k === "screenshot") {
                                actionProc.command = ["sh", "-c", "grim -g \"$(slurp)\" - | wl-copy"];
                            } else if (k === "pomodoro") {
                                Config.openNotch("osd", true);
                                Config.customTitle = "Pomodoro Started";
                                Config.customSubtitle = "25:00 focus timer running";
                                return;
                            } else if (Config.themes.includes(k)) {
                                Config.setTheme(k);
                                return;
                            }
                            actionProc.running = true;
                        })(act.key)
                    });
                }
            }
        } else if (q.length > 0) {
            for (let act of quickActions) {
                if (act.key.includes(qLower) || act.title.toLowerCase().includes(qLower)) {
                    items.push({
                        type: "action",
                        title: act.title,
                        subtitle: "Quick Action",
                        icon: act.icon,
                        action: (k => () => {
                            Config.spotlightOpen = false;
                            if (k === "overview") {
                                actionProc.command = ["niri", "msg", "action", "toggle-overview"];
                            } else if (k === "screenshot") {
                                actionProc.command = ["sh", "-c", "grim -g \"$(slurp)\" - | wl-copy"];
                            } else if (k === "pomodoro") {
                                Config.openNotch("osd", true);
                                Config.customTitle = "Pomodoro Started";
                                Config.customSubtitle = "25:00 focus timer running";
                                return;
                            } else if (Config.themes.includes(k)) {
                                Config.setTheme(k);
                                return;
                            }
                            actionProc.running = true;
                        })(act.key)
                    });
                }
            }
        }

        // 2. Open Niri Windows
        if (NiriService.windows && NiriService.windows.length > 0) {
            for (let win of NiriService.windows) {
                let title = win.title || "";
                let appId = win.app_id || "";
                if (q.length === 0 || title.toLowerCase().includes(qLower) || appId.toLowerCase().includes(qLower)) {
                    items.push({
                        type: "window",
                        title: title || appId || "Niri Window",
                        subtitle: "Niri Window • " + appId,
                        icon: "monitor",
                        action: (id => () => {
                            Config.spotlightOpen = false;
                            NiriService.focusWindow(id);
                        })(win.id)
                    });
                }
            }
        }

        // 3. Desktop Apps (via Quickshell DesktopEntries if available, or fallback list)
        // We safely check DesktopEntries or provide standard desktop app simulation
        try {
            if (typeof DesktopEntries !== 'undefined' && DesktopEntries.applications && DesktopEntries.applications.values) {
                for (let entry of DesktopEntries.applications.values) {
                    let name = entry.name || "";
                    let comment = entry.comment || "";
                    if (q.length > 0 && (name.toLowerCase().includes(qLower) || comment.toLowerCase().includes(qLower))) {
                        items.push({
                            type: "app",
                            title: name,
                            subtitle: comment || "Desktop Application",
                            icon: "compass",
                            action: (e => () => {
                                Config.spotlightOpen = false;
                                e.execute();
                            })(entry)
                        });
                    }
                }
            }
        } catch (e) {}

        // Limit to 7 items max
        if (items.length > 7) {
            items = items.slice(0, 7);
        }

        // 5. Gemini AI Handoff (Always bottom row)
        items.push({
            type: "ai",
            title: q.length > 0 ? "Ask Modex AI: " + q : "Ask Modex AI assistant...",
            subtitle: "Press Tab or Enter to query Gemini AI",
            icon: "sparkles",
            action: () => {
                let promptText = q;
                Config.spotlightOpen = false;
                Config.openNotch("gemini", true);
                Config.pendingAiQuery = promptText;
            }
        });

        return items;
    }

    onQueryChanged: {
        selectedIndex = 0;
    }

    // Outer backdrop click to close
    MouseArea {
        anchors.fill: parent
        onClicked: Config.spotlightOpen = false;
    }

    // Main Liquid Glass Spotlight Card
    LiquidGlassSurface {
        id: card
        width: 560
        height: Math.min(420, 90 + (results.length * 52))
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        radius: 22

        surfaceColor: Theme.notchBg

        scale: Config.spotlightOpen ? 1.0 : 0.97
        opacity: Config.spotlightOpen ? 1.0 : 0.0

        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            // Prevent clicks inside card from propagating to backdrop
            onClicked: {}
        }

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Top Search Bar
            Rectangle {
                width: parent.width
                height: 48
                radius: 14
                color: Theme.chipBg

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 12

                    SfIcon {
                        name: "search"
                        size: 17
                        color: Theme.textMuted
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    TextInput {
                        id: searchBox
                        width: parent.width - 90
                        anchors.verticalCenter: parent.verticalCenter
                        font.pixelSize: 15
                        font.family: Theme.fontSans
                        color: Theme.textColor
                        selectByMouse: true
                        clip: true

                        property string placeholder: "Search apps, Niri windows, math, or ask AI..."

                        Text {
                            text: searchBox.placeholder
                            color: Theme.textMuted
                            font.pixelSize: 15
                            font.family: Theme.fontSans
                            visible: searchBox.text.length === 0 && !searchBox.activeFocus
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                Config.spotlightOpen = false;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                if (root.results.length > 0) {
                                    root.selectedIndex = (root.selectedIndex + 1) % root.results.length;
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                if (root.results.length > 0) {
                                    root.selectedIndex = (root.selectedIndex - 1 + root.results.length) % root.results.length;
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (root.results.length > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.results.length) {
                                    root.results[root.selectedIndex].action();
                                }
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Tab) {
                                // Jump straight to AI
                                Config.spotlightOpen = false;
                                Config.openNotch("gemini", true);
                                Config.pendingAiQuery = searchBox.text.trim();
                                event.accepted = true;
                            }
                        }
                    }

                    // Right-aligned Tab · AI hint pill
                    Rectangle {
                        width: 58
                        height: 26
                        radius: 8
                        color: Theme.chipBg
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: "Tab"
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.family: Theme.fontSans
                                color: Theme.accent
                            }
                            Text {
                                text: "✦"
                                font.pixelSize: 11
                                color: Theme.accent
                            }
                        }
                    }
                }
            }

            // Results List
            ListView {
                id: resultsList
                width: parent.width
                height: parent.height - 60
                clip: true
                model: root.results
                spacing: 6

                delegate: Rectangle {
                    width: resultsList.width
                    height: 44
                    radius: 10
                    color: index === root.selectedIndex ? Theme.chipHover : "transparent"

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        SfIcon {
                            name: modelData.icon || "circle"
                            size: 16
                            color: index === root.selectedIndex ? Theme.accent : Theme.textMuted
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            width: parent.width - 60
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                text: modelData.title
                                font.pixelSize: 13
                                font.weight: index === root.selectedIndex ? Font.Medium : Font.Normal
                                font.family: Theme.fontSans
                                color: index === root.selectedIndex ? Theme.accent : Theme.textColor
                                elide: Text.ElideRight
                                width: parent.width
                            }

                            Text {
                                text: modelData.subtitle
                                font.pixelSize: 11
                                font.family: Theme.fontSans
                                color: Theme.textMuted
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.selectedIndex = index
                        onClicked: modelData.action()
                    }
                }
            }
        }
    }

    Process { id: actionProc }
    Process { id: clipboardProc }
}
