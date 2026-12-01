pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Reads the resolved theme (state dir) and applies user overrides from Settings.
Singleton {
    id: root

    // used until modex-theme has written a state file: the Liquid Islands look (glass), never a dark solid theme
    readonly property var builtin: ({
        id: "glass", name: "Glass", light: false,
        surface: "#7A1A2226", surfaceAlt: "#6616202B", text: "#FFFFFF", muted: "#EBFFFFFF", chip: "#2EFFFFFF", chipHover: "#47FFFFFF",
        rim: "#70FFFFFF", accent: "#FFFFFF", good: "#8FF0A8", warn: "#FFD97A", bad: "#FFC2BC",
        radius: 18, gap: 10, blur: true, shadow: true, windowOpacity: 0.92,
        wall: ["#243b44", "#4d6a63", "#b08a62"]
    })
    property var d: builtin
    property var direct: null

    function safe(v, fb) { try { const c = Qt.color(v); return c; } catch (e) { return Qt.color(fb); } }
    readonly property string mat: Settings.material
    // the black material always carries light text, whatever colour theme is chosen
    readonly property bool forceDark: mat === "black" && !!d.light
    function pick(k) { const x = forceDark ? builtin[k] : d[k]; return (typeof x === "string") ? safe(x, builtin[k]) : safe(builtin[k], "#000000"); }
    // material -> surface alpha; liquid is clearest, frosted denser (text stays readable on bright wallpapers)
    function matColor(c, floor) {
        switch (mat) {
        case "liquid": return Qt.rgba(c.r, c.g, c.b, lens3d ? 0.26 + 0.42 * Settings.glassTint + 0.0 * floor : Math.max(0.66, floor - 0.08));
        case "frosted": return Qt.rgba(c.r, c.g, c.b, 0.88);
        case "black": return Qt.rgba(0, 0, 0, 0.94);
        case "outline": return Qt.rgba(c.r, c.g, c.b, 0.5);
        default: return Qt.rgba(c.r, c.g, c.b, 1);
        }
    }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    function floorAlpha(c, lo) { return c.a < lo ? Qt.rgba(c.r, c.g, c.b, lo) : c; }
    function lum(c) { return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b; }
    function sp(n) { return Math.round(n * Settings.scale); }

    readonly property bool light: !!d.light && mat !== "black"
    // real lens refraction: liquid glass with a backdrop source; the shader keeps text contrast >= 4.5:1 by raising the tint only as needed
    readonly property bool lens3d: mat === "liquid" && Settings.refraction !== "off"
    readonly property bool blur: mat === "liquid" || mat === "frosted"
    // Glass keeps a floor so text stays readable on bright wallpapers.
    readonly property color surface: alpha(matColor(pick("surface"), 0.74), matColor(pick("surface"), 0.74).a * Settings.barOpacity)
    readonly property color panel: alpha(matColor(pick("surface"), 0.8), matColor(pick("surface"), 0.8).a * Math.max(0.75, (d.windowOpacity || 1)))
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
    readonly property int radius: Settings.shape === "rectangle" ? 0 : (Settings.radius >= 0 ? Settings.radius : (Settings.shape === "soft" ? 10 : Math.round(d.radius !== undefined ? d.radius : 14)))
    // corner radius of an island/panel of height h for the chosen shape
    function corner(h) {
        switch (Settings.shape) {
        case "rectangle": return 0;
        case "soft": return Math.min(h / 2, sp(Settings.radius >= 0 ? Settings.radius : 10));
        case "round": return Math.min(h / 2, sp(Settings.radius >= 0 ? Settings.radius : 18));
        default: return Math.min(h / 2, sp(26));
        }
    }
    readonly property real densK: Settings.density === "compact" ? 0.88 : Settings.density === "roomy" ? 1.14 : 1
    readonly property int gap: Math.round(d.gap !== undefined ? d.gap : 8)
    readonly property var wall: (Array.isArray(d.wall) && d.wall.length >= 2) ? d.wall : builtin.wall
    readonly property string themeId: d.id || "glass"

    readonly property int dur: Settings.animation === 0 || Settings.motionStyle === "none" ? 0 : (Settings.motionStyle === "snappy" ? 90 : (Settings.animation === 1 ? 160 : 260))
    readonly property bool motion: Settings.animation > 0 && Settings.motionStyle !== "none"
    readonly property string font: "Inter"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    // island geometry and glass look
    readonly property int islandH: sp(Math.round(34 * densK))
    readonly property int islandTop: sp(8)
    readonly property int islandSide: sp(12)
    readonly property int glassMargin: sp(18)
    readonly property bool retro: mat === "bevel" || mat === "platinum"
    readonly property real bevel: retro ? (Settings.borderWidth >= 0 ? Settings.borderWidth : 3) : 0
    readonly property real hardShadow: retro ? sp(4) : 0
    readonly property real gradAmt: mat === "bevel" ? 1 : 0
    readonly property color tint2: mat === "bevel" ? Qt.darker(pick("surface"), 1.55) : "transparent"
    readonly property real glassAmt: mat === "liquid" ? 1.35 : mat === "frosted" ? 0.6 : mat === "outline" ? 0 : 0.18
    readonly property real rimK: retro ? 0 : mat === "liquid" ? 1.6 : mat === "frosted" ? 0.9 : mat === "outline" ? 1 : mat === "paper" ? 0.25 : 0.5
    readonly property real lens: mat === "liquid" ? 1 : 0
    readonly property real grain: mat === "paper" ? 1 : 0
    readonly property real outlineW: mat === "outline" ? (Settings.borderWidth >= 0 ? Settings.borderWidth : 1.4) : (mat === "platinum" ? 1 : 0)
    readonly property int spacing: sp(Settings.density === "compact" ? 3 : Settings.density === "roomy" ? 9 : 6)
    readonly property color shadowColor: retro ? "#8C000000" : (d.shadow === false ? "transparent" : (light ? "#1C000000" : "#3D000000"))
    readonly property real springK: (Settings.motionStyle === "snappy" ? 6.5 : 2.4) * Settings.spring
    readonly property real springDamp: Settings.motionStyle === "snappy" ? 0.75 : 0.38

    // one design scale for islands, hub, control center, settings, launcher and notifications
    readonly property int s1: sp(4)
    readonly property int s2: sp(8)
    readonly property int s3: sp(12)
    readonly property int s4: sp(16)
    readonly property int s5: sp(24)
    readonly property int icon: sp(18)           // the one icon size inside tiles and rows
    readonly property int fsXs: sp(10)
    readonly property int fsL: sp(17)
    readonly property int fsXl: sp(22)
    readonly property int tile: sp(64)           // control unit: tile height, slider thickness is 0.65 of it
    readonly property int springMs: dur           // every transition uses Theme.dur or the island spring

    // sizes on a 4 px grid (scaled)
    readonly property int bar: sp(Math.round(30 * densK))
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
