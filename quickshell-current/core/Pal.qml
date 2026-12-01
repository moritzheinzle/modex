pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../shared/rim.js" as Rim
import "."

// Colours of the drops and their content: the resolved theme.json (the same file the islands read) with the shared
// material and accent applied. Colour changes cross-fade.
Singleton {
    id: root
    // used until modex-theme has written a state file: Liquid Glass, as in the islands
    readonly property var builtin: ({ id: "glass", light: false, surface: "#7A1A2226", text: "#FFFFFF", muted: "#EBFFFFFF",
        chip: "#2EFFFFFF", chipHover: "#47FFFFFF", accent: "#FFFFFF", good: "#8FF0A8", warn: "#FFD97A", bad: "#FFC2BC",
        wall: ["#243b44", "#4d6a63", "#b08a62"] })
    property var d: builtin
    property var direct: null

    function safe(v, fb) { try { return Qt.color(v); } catch (e) { return Qt.color(fb); } }
    // the black material always carries light text, whatever colour theme is chosen
    readonly property bool forceDark: Cfg.material === "black" && !!d.light
    function pick(k) { const x = forceDark ? builtin[k] : d[k]; return (typeof x === "string") ? safe(x, builtin[k]) : safe(builtin[k], "#000000"); }
    readonly property bool light: !!d.light && Cfg.material !== "black"
    readonly property bool blur: Cfg.material === "liquid" || Cfg.material === "frosted" || Cfg.material === "outline"
    // the fill of a drop; Current draws no outlines, so the outline material is just clear glass
    readonly property color tFill: {
        const c = pick("surface");
        switch (Cfg.material) {
        case "liquid": return Qt.rgba(c.r, c.g, c.b, light ? 0.74 : 0.68);
        case "outline": return Qt.rgba(c.r, c.g, c.b, 0.6);
        case "frosted": return Qt.rgba(c.r, c.g, c.b, 0.88);
        case "black": return Qt.rgba(0, 0, 0, 0.95);
        default: return Qt.rgba(c.r, c.g, c.b, 1);
        }
    }
    readonly property color tText: pick("text")
    readonly property color tMuted: pick("muted")
    readonly property color tAccent: Cfg.accent !== "" ? safe(Cfg.accent, "#7FC4B0") : pick("accent")
    readonly property var wallColors: (Array.isArray(d.wall) && d.wall.length >= 2) ? d.wall : builtin.wall

    property color fill: tFill
    property color text: tText
    property color muted: tMuted
    property color accent: tAccent
    property color good: pick("good")
    property color warn: pick("warn")
    property color bad: pick("bad")
    function lum(c) { return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b; }
    readonly property color accentText: lum(accent) > 0.55 ? "#101214" : "#FFFFFF"
    readonly property color chip: Qt.rgba(text.r, text.g, text.b, 0.09)
    readonly property color chipHover: Qt.rgba(text.r, text.g, text.b, 0.16)
    readonly property color hair: Qt.rgba(text.r, text.g, text.b, 0.12)
    // soft shadow under resting text on the wallpaper
    readonly property color restShadow: light ? "#D0FFFFFF" : "#C0000000"
    // the three colours of the light around the open assistant (shared with the islands)
    readonly property var trio: Rim.trio(accent.r, accent.g, accent.b, light)
    readonly property real fade: Cfg.motion ? 420 : 0
    Behavior on fill { ColorAnimation { duration: root.fade } }
    Behavior on text { ColorAnimation { duration: root.fade } }
    Behavior on muted { ColorAnimation { duration: root.fade } }
    Behavior on accent { ColorAnimation { duration: root.fade } }
    Behavior on good { ColorAnimation { duration: root.fade } }
    Behavior on warn { ColorAnimation { duration: root.fade } }
    Behavior on bad { ColorAnimation { duration: root.fade } }

    function merge(o) { return Object.assign({}, builtin, o); }
    FileView { id: state; path: Cfg.stateDir + "/theme.json"; watchChanges: true; printErrors: false
        onLoaded: { try { root.d = root.merge(JSON.parse(text())); } catch (e) { root.d = root.direct || root.builtin; } }
        onFileChanged: reload()
        onLoadFailed: root.d = root.direct || root.builtin }
    // fallback while modex-theme has not produced a state file
    FileView { path: Cfg.modexDir + "/themes/" + Cfg.themeId + ".json"; printErrors: false
        onLoaded: { try { root.direct = root.merge(JSON.parse(text())); if (!state.loaded) root.d = root.direct; } catch (e) {} } }
    Connections { target: Cfg; function onThemeApplied() { state.reload(); } }
}
