pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Reads the resolved theme (state dir) and applies user overrides from Settings.
Singleton {
    id: root

    readonly property var builtin: ({
        id: "obsidian", name: "Obsidian", light: false,
        surface: "#0E1011", surfaceAlt: "#16191B", text: "#E9EEEC", muted: "#9AA6A3", chip: "#1FFFFFFF", chipHover: "#33FFFFFF",
        rim: "#1AFFFFFF", accent: "#7FC4B0", good: "#7FD6A0", warn: "#E5B567", bad: "#E57B7B",
        radius: 14, gap: 8, blur: false, shadow: true, windowOpacity: 1,
        wall: ["#243B44", "#4D6A63", "#B08A62"]
    })
    property var d: builtin
    property var direct: null

    function safe(v, fb) { try { const c = Qt.color(v); return c; } catch (e) { return Qt.color(fb); } }
    function pick(k) { const x = d[k]; return (typeof x === "string") ? safe(x, builtin[k]) : safe(builtin[k], "#000000"); }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    function floorAlpha(c, lo) { return c.a < lo ? Qt.rgba(c.r, c.g, c.b, lo) : c; }
    function lum(c) { return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b; }
    function sp(n) { return Math.round(n * Settings.scale); }

    readonly property bool light: !!d.light
    readonly property bool blur: !!d.blur
    // Glass keeps a floor so text stays readable on bright wallpapers.
    readonly property color surface: alpha(floorAlpha(pick("surface"), blur ? 0.74 : 1), Math.min(1, floorAlpha(pick("surface"), blur ? 0.74 : 1).a * Settings.barOpacity))
    readonly property color panel: alpha(floorAlpha(pick("surface"), blur ? 0.8 : 1), Math.min(1, floorAlpha(pick("surface"), blur ? 0.8 : 1).a * Math.max(0.75, (d.windowOpacity || 1))))
    readonly property color surfaceAlt: pick("surfaceAlt")
    readonly property color text: pick("text")
    readonly property color muted: pick("muted")
    readonly property color chip: pick("chip")
    readonly property color chipHover: pick("chipHover")
    readonly property color rim: pick("rim")
    readonly property color accent: Settings.accent !== "" ? safe(Settings.accent, "#7FC4B0") : pick("accent")
    readonly property color accentText: lum(accent) > 0.55 ? "#101214" : "#FFFFFF"
    readonly property color good: pick("good")
    readonly property color warn: pick("warn")
    readonly property color bad: pick("bad")
    readonly property int radius: Settings.radius >= 0 ? Settings.radius : Math.round(d.radius !== undefined ? d.radius : 14)
    readonly property int gap: Math.round(d.gap !== undefined ? d.gap : 8)
    readonly property var wall: (Array.isArray(d.wall) && d.wall.length >= 2) ? d.wall : builtin.wall
    readonly property string themeId: d.id || "obsidian"

    readonly property int dur: Settings.animation === 0 ? 0 : (Settings.animation === 1 ? 160 : 260)
    readonly property bool motion: Settings.animation > 0
    readonly property string font: "Inter"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    // island geometry and glass look
    readonly property int islandH: sp(34)
    readonly property int islandTop: sp(8)
    readonly property int islandSide: sp(12)
    readonly property int glassMargin: sp(18)
    readonly property real glassAmt: blur ? 1 : 0.28
    readonly property color shadowColor: d.shadow === false ? "transparent" : (light ? "#26000000" : "#66000000")
    readonly property real springK: 2.4 * Settings.spring

    // sizes on a 4 px grid (scaled)
    readonly property int bar: sp(30)
    readonly property int pad: sp(12)
    readonly property int fs: sp(12)
    readonly property int fsSmall: sp(11)
    readonly property int fsBig: sp(15)

    function merge(o) { const r = Object.assign({}, builtin); for (const k in o) r[k] = o[k]; return r; }
    FileView {
        id: state
        path: Settings.stateDir + "/theme.json"
        watchChanges: true
        printErrors: false
        onLoaded: { try { root.d = root.merge(JSON.parse(text())); } catch (e) { root.d = root.direct || root.builtin; } }
        onFileChanged: reload()
        onLoadFailed: root.d = root.direct || root.builtin
    }
    // Fallback when modex-theme has not produced a state file yet.
    FileView {
        id: dflt
        path: Settings.modexDir + "/themes/" + Settings.theme + ".json"
        printErrors: false
        onLoaded: { try { root.direct = root.merge(JSON.parse(text())); if (!state.loaded) root.d = root.direct; } catch (e) {} }
    }
}
