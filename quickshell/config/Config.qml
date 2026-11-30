pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // 6 Curated Themes (synced live to ~/.config/niri/theme.kdl):
    // "obsidian" | "glass" | "paper" | "graphite" | "midnight" | "sand"
    property string theme: "obsidian"

    // 4 Clean Bar Styles:
    // "capsules" (floating capsules) | "edge" (minimal borderless edge strip) | "menubar" (macOS full-width bar) | "rings" (pure notch + compact telemetry rings)
    property string barStyle: "capsules"

    // Notch layout mode (kept in sync with barStyle for magnetic satellite):
    // "open" | "continuous" | "magnetic"
    readonly property string layout: barStyle === "menubar" ? "continuous" : (barStyle === "rings" ? "magnetic" : "open")

    // Center Notch state: "idle" | "hub" | "notif" | "media" | "osd" | "gemini" | "custom"
    property string notchState: "idle"
    property bool notchPinned: false

    // Unified Right Control Center (no CPU hover — click right bar to toggle!)
    property bool controlCenterOpen: false
    property string controlCenterOutput: ""

    // Floating Spotlight Launcher
    property bool spotlightOpen: false
    property string pendingAiQuery: ""

    // Built-in Focus Timer / Pomodoro (25 min default)
    property int focusSecondsLeft: 1500
    property bool focusRunning: false
    readonly property string focusTimeStr: {
        const m = Math.floor(focusSecondsLeft / 60);
        const s = focusSecondsLeft % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    Timer {
        interval: 1000
        running: root.focusRunning
        repeat: true
        onTriggered: {
            if (root.focusSecondsLeft > 0) {
                root.focusSecondsLeft -= 1;
            } else {
                root.focusRunning = false;
                root.customTitle = "Focus Complete";
                root.customSubtitle = "25-minute session finished";
                root.customIcon = "✦";
                root.openNotch("custom", false);
            }
        }
    }

    function toggleFocusTimer() {
        focusRunning = !focusRunning;
    }

    function resetFocusTimer() {
        focusRunning = false;
        focusSecondsLeft = 1500;
    }

    function toggleSpotlight() {
        spotlightOpen = !spotlightOpen;
        if (spotlightOpen) {
            controlCenterOpen = false;
        }
    }

    // Custom display payload
    property string customTitle: ""
    property string customSubtitle: ""
    property string customIcon: "✦"

    // Spatial AI Companion State (Model Routing + Live Tool Pills + Safe Shell Confirm)
    // "ready" | "listening" | "thinking" | "responding" | "confirm"
    property string assistantMode: "ready"
    property string assistantModel: "gemini-3.5-flash-lite"
    property string assistantTier: "Fast"
    property string assistantPrompt: ""
    property string assistantResponse: ""
    property var assistantTools: []           // array of { icon, label, status }
    property string pendingShellCmd: ""       // awaits explicit user confirmation click

    readonly property var themes: ["obsidian", "glass", "paper", "graphite", "midnight", "sand"]
    readonly property var barStyles: ["capsules", "edge", "menubar", "rings"]
    readonly property string configPath: Quickshell.env("HOME") + "/.config/modex/shell.json"
    readonly property string themeBaseDir: "/home/mo/modex/themes"

    function setTheme(name) {
        if (name === "apple") name = "obsidian";
        if (name === "oled") name = "midnight";
        if (themes.indexOf(name) === -1) return;
        theme = name;
        saveConfig();
        syncNiriTheme(name);
    }

    function toggleDarkLight() {
        setTheme((theme === "paper" || theme === "sand") ? "obsidian" : "paper");
    }

    function cycleTheme() {
        const idx = (themes.indexOf(theme) + 1) % themes.length;
        setTheme(themes[idx]);
    }

    function setBarStyle(styleName) {
        if (styleName === "open") styleName = "capsules";
        if (styleName === "continuous") styleName = "menubar";
        if (styleName === "magnetic") styleName = "rings";
        if (barStyles.indexOf(styleName) === -1) return;
        barStyle = styleName;
        saveConfig();
    }

    function cycleBarStyle() {
        const idx = (barStyles.indexOf(barStyle) + 1) % barStyles.length;
        setBarStyle(barStyles[idx]);
    }

    // Backwards-compatible alias for modex-ctl layout
    function setLayout(name) { setBarStyle(name); }
    function cycleLayout() { cycleBarStyle(); }

    function openNotch(stateName, pin) {
        notchState = stateName;
        notchPinned = (pin === undefined) ? (stateName !== "idle") : pin;
    }

    function dismissNotch() {
        notchPinned = false;
        notchState = "idle";
        pendingShellCmd = "";
    }

    function toggleControlCenter(outputName) {
        if (controlCenterOpen) {
            controlCenterOpen = false;
        } else {
            controlCenterOutput = outputName || "";
            controlCenterOpen = true;
        }
    }

    function closeControlCenter() {
        controlCenterOpen = false;
    }

    function syncNiriTheme(name) {
        const target = themeBaseDir + "/" + name + "/niri.kdl";
        const link = Quickshell.env("HOME") + "/.config/niri/theme.kdl";
        niriThemeProc.command = ["sh", "-c", "mkdir -p \"$(dirname '" + link + "')\" && ln -sfn '" + target + "' '" + link + "' && touch -h '" + link + "'"];
        niriThemeProc.running = true;
    }

    function saveConfig() {
        const payload = JSON.stringify({ theme: root.theme, barStyle: root.barStyle }, null, 2);
        saveProc.command = ["sh", "-c", "mkdir -p \"$(dirname '" + configPath + "')\" && printf '%s\n' \"$1\" > '" + configPath + "'", "_", payload];
        saveProc.running = true;
    }

    Component.onCompleted: {
        syncNiriTheme(root.theme);
    }

    FileView {
        id: configFile
        path: root.configPath
        watchChanges: true
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed.theme) root.setTheme(parsed.theme);
                if (parsed.barStyle) root.setBarStyle(parsed.barStyle);
                else if (parsed.layout) root.setBarStyle(parsed.layout);
            } catch (e) {}
        }
    }

    Process { id: saveProc }
    Process { id: niriThemeProc }
}
