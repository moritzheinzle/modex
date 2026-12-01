pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Colours of the line and its panels. Supports three palettes via Cfg.colors:
//   "theme"     - authentic palette from theme.json (supports both light and dark Modex themes)
//   "dark"      - deep #0D0E10 black border with crisp light text and theme accent
//   "wallpaper" - matugen wallpaper palette (or theme fallback) with dark #0D0E10 border
// Text and accents are pushed until they reach WCAG contrast against the line. Colour changes cross-fade.
Singleton {
    id: root
    property var theme: ({})                 // theme.json
    property var wall: null                  // wallpaper palette or null
    readonly property bool isTheme: Cfg.colors === "theme"
    readonly property bool isDark: Cfg.colors === "dark"
    readonly property var src: (Cfg.colors === "wallpaper" && wall) ? wall : theme
    readonly property bool light: isTheme && !!(theme && theme.light)

    function c(v, fb) { try { return Qt.color(v); } catch (e) { return Qt.color(fb); } }
    function lin(x) { return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); }
    function lum(k) { return 0.2126 * lin(k.r) + 0.7152 * lin(k.g) + 0.0722 * lin(k.b); }
    function ratio(a, b) { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); }
    function solid(k) { return Qt.rgba(k.r, k.g, k.b, 1); }
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1); }
    // move colour a towards white or black (whichever contrasts) until it reaches min against bg
    function ensure(a, bg, min) {
        let k = solid(a); const toward = lum(bg) > 0.5 ? 0 : 1;
        for (let i = 0; i < 24 && ratio(k, bg) < min; i++) k = Qt.rgba(k.r + (toward - k.r) * 0.12, k.g + (toward - k.g) * 0.12, k.b + (toward - k.b) * 0.12, 1);
        return k;
    }
    function borderColor() {
        if (isDark) return Qt.color("#0D0E10");
        if (isTheme) {
            if (theme && theme.surface) {
                const raw = c(theme.surface, "#0D0E10");
                // Translucent dark glass themes (e.g. glass) become deep obsidian when used as an opaque hardware frame
                if (!theme.light && raw.a < 0.9) return mix(Qt.color("#0B0C0E"), solid(raw), 0.35);
                return solid(raw);
            }
            return Qt.color("#0D0E10");
        }
        const base = Qt.color("#0D0E10");
        if (Cfg.colors === "wallpaper" && wall) {
            const w = solid(c(wall.surface || (wall.wall && wall.wall[0]) || "#0D0E10", "#0D0E10"));
            return mix(base, w, lum(w) > 0.04 ? 0.14 : 0.28);
        }
        if (src && !src.light && src.surface) {
            const s = solid(c(src.surface, "#0D0E10"));
            if (lum(s) <= 0.008) return s;
            return mix(base, s, 0.18);
        }
        return base;
    }
    readonly property color tLine: borderColor()
    readonly property color tText: isTheme
        ? ensure(c((theme && theme.text) || (light ? "#101214" : "#F4F5F6"), light ? "#101214" : "#F4F5F6"), tLine, 4.5)
        : (isDark
            ? c("#F4F5F6", "#F4F5F6")
            : ensure(src.light ? c("#F4F5F6", "#F4F5F6") : c(src.text || "#F4F5F6", "#F4F5F6"), tLine, 7))
    readonly property color tMuted: isTheme
        ? ensure(c((theme && theme.muted) || (light ? "#4B5056" : "#B5C0C6"), light ? "#4B5056" : "#B5C0C6"), tLine, 4.5)
        : (isDark
            ? ensure((theme && theme.light) ? c("#A8B0B8", "#A8B0B8") : c((theme && theme.muted) || "#B5C0C6", "#B5C0C6"), tLine, 4.5)
            : ensure(src.light ? c("#A8B0B8", "#A8B0B8") : c(src.muted || "#B5C0C6", "#B5C0C6"), tLine, 4.5))
    readonly property color tAccent: isTheme
        ? ensure(Cfg.accent !== "" ? c(Cfg.accent, "#E2B585") : c((theme && theme.accent) || (light ? "#101214" : "#E2B585"), light ? "#101214" : "#E2B585"), tLine, 4.5)
        : ensure(Cfg.accent !== "" ? c(Cfg.accent, "#E2B585") : c((src && src.accent) || "#E2B585", "#E2B585"), tLine, 4.5)
    readonly property color tCool: {
        const ref = isTheme ? theme : src;
        return ensure(c((ref && ref.wall && ref.wall[2]) || (ref && ref.cool) || (ref && ref.accent) || "#8FA0BD", "#8FA0BD"), tLine, 4.5);
    }
    readonly property color tGood: {
        const ref = isTheme ? theme : src;
        const fb = (isTheme && light) ? "#2F6B3B" : "#8FDCA8";
        const useFallback = !isTheme && (!ref || ref.light);
        return ensure(c(useFallback ? "#8FDCA8" : ((ref && ref.good) || fb), fb), tLine, 4.5);
    }
    readonly property color tWarn: {
        const ref = isTheme ? theme : src;
        const fb = (isTheme && light) ? "#8A5A00" : "#EBCB7A";
        const useFallback = !isTheme && (!ref || ref.light);
        return ensure(c(useFallback ? "#EBCB7A" : ((ref && ref.warn) || fb), fb), tLine, 4.5);
    }
    readonly property color tBad: {
        const ref = isTheme ? theme : src;
        const fb = (isTheme && light) ? "#B3261E" : "#FF8E85";
        const useFallback = !isTheme && (!ref || ref.light);
        return ensure(c(useFallback ? "#FF8E85" : ((ref && ref.bad) || fb), fb), tLine, 4.5);
    }
    readonly property color tRim: isTheme
        ? c((theme && theme.rim) || (light ? "#26000000" : "#26FFFFFF"), light ? "#26000000" : "#26FFFFFF")
        : (isDark
            ? c((theme && !theme.light && theme.rim) || "#24FFFFFF", "#24FFFFFF")
            : c((wall && wall.rim) || (src && !src.light && src.rim) || "#2EB9E0CF", "#2EB9E0CF"))

    property color line: tLine
    property color text: tText
    property color muted: tMuted
    property color accent: tAccent
    property color cool: tCool
    property color good: tGood
    property color warn: tWarn
    property color bad: tBad
    property color rim: tRim
    readonly property color accentText: {
        const a = accent || Qt.color("#E2B585");
        return ratio(Qt.color("#101214"), a) >= ratio(Qt.color("#FFFFFF"), a) ? Qt.color("#101214") : Qt.color("#FFFFFF");
    }
    readonly property color card: light ? Qt.darker(line, 1.05) : Qt.rgba(Math.min(1, line.r + 0.055), Math.min(1, line.g + 0.06), Math.min(1, line.b + 0.07), 1)
    readonly property color cardBorder: Qt.rgba(text.r, text.g, text.b, light ? 0.10 : 0.08)
    readonly property color chip: { const t = text || Qt.color("#F4F5F6"); return Qt.rgba(t.r, t.g, t.b, 0.09); }
    readonly property color chipHover: { const t = text || Qt.color("#F4F5F6"); return Qt.rgba(t.r, t.g, t.b, 0.16); }
    readonly property color hair: { const t = text || Qt.color("#F4F5F6"); return Qt.rgba(t.r, t.g, t.b, 0.14); }
    readonly property real fade: Cfg.motion ? 420 : 0
    Behavior on line { ColorAnimation { duration: root.fade } }
    Behavior on text { ColorAnimation { duration: root.fade } }
    Behavior on muted { ColorAnimation { duration: root.fade } }
    Behavior on accent { ColorAnimation { duration: root.fade } }
    Behavior on cool { ColorAnimation { duration: root.fade } }
    Behavior on good { ColorAnimation { duration: root.fade } }
    Behavior on warn { ColorAnimation { duration: root.fade } }
    Behavior on bad { ColorAnimation { duration: root.fade } }
    Behavior on rim { ColorAnimation { duration: root.fade } }

    FileView { id: tf; path: Cfg.stateDir + "/theme.json"; watchChanges: true; printErrors: false
        onLoaded: { try { root.theme = JSON.parse(text()); } catch (e) {} }
        onFileChanged: reload()
        onLoadFailed: bf.reload() }
    FileView { id: bf; path: Cfg.modexDir + "/themes/" + Cfg.themeId + ".json"; printErrors: false
        onLoaded: { if (!tf.loaded) { try { root.theme = JSON.parse(text()); } catch (e) {} } } }
    readonly property string img: Cfg.wallpaperFile
    onImgChanged: { if (Cfg.colors !== "wallpaper") root.wall = null; derive(); }
    Connections {
        target: Cfg
        function onColorsChanged() { root.derive(); }
        function onLoadedChanged() { root.derive(); }
        function onThemeIdChanged() { if (!tf.loaded) bf.reload(); }
        function onThemeApplied() { tf.reload(); }
    }
    function derive() {
        if (Cfg.colors !== "wallpaper" || !Cfg.loaded) return;
        deriveT.restart();
    }
    Timer { id: deriveT; interval: 50; onTriggered: {
        if (Cfg.colors !== "wallpaper" || !Cfg.loaded) return;
        if (wp.running) wp.running = false;
        wp.command = [
            "sh", "-c",
            "img=\"$1\"; [ -f \"$img\" ] || img=\"$2\"; [ -f \"$img\" ] && command -v matugen >/dev/null 2>&1 && exec matugen image \"$img\" --source-color-index 0 --json hex --dry-run </dev/null",
            "sh", root.img, Cfg.configDir + "/wallpaper"
        ];
        wp.running = true;
    } }
    function pickMatugen(colors, name) {
        if (!colors) return "";
        let v = colors.dark ? colors.dark[name] : (colors[name] ? colors[name].dark : null);
        if (v && typeof v === "object") v = v.color;
        return (typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v)) ? v : "";
    }
    Process { id: wp
        stdout: StdioCollector { onStreamFinished: {
            try {
                const raw = JSON.parse(text);
                if (raw && raw.surface) { root.wall = raw; return; }
                const cols = raw && raw.colors;
                const surf = root.pickMatugen(cols, "surface");
                const acc = root.pickMatugen(cols, "primary");
                if (!surf || !acc) { root.wall = null; return; }
                const low = root.pickMatugen(cols, "surface_container_lowest") || surf;
                const cool = root.pickMatugen(cols, "tertiary") || root.pickMatugen(cols, "secondary") || root.pickMatugen(cols, "primary_container") || "#8FA0BD";
                root.wall = {
                    light: false,
                    surface: surf,
                    surfaceAlt: root.pickMatugen(cols, "surface_container") || surf,
                    text: root.pickMatugen(cols, "on_surface") || "#F4F5F6",
                    muted: root.pickMatugen(cols, "on_surface_variant") || "#B5C0C6",
                    accent: acc,
                    cool: cool,
                    good: "#8FDCA8",
                    warn: "#EBCB7A",
                    bad: root.pickMatugen(cols, "error") || "#FF8E85",
                    wall: [low, surf, cool]
                };
            } catch (e) { root.wall = null; }
        } }
        onExited: code => { if (code !== 0) root.wall = null; } }
}
