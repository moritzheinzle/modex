pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Colours of the line and its panels. Source: the wallpaper palette (modex-theme wallpaper-palette, matugen) when the
// setting says so and it works, otherwise the resolved theme in theme.json. Text colours are pushed until they reach
// 4.5:1 against the line. Colour changes cross-fade.
Singleton {
    id: root
    property var theme: ({})                 // theme.json
    property var wall: null                  // wallpaper palette or null
    readonly property var src: (Cfg.colors === "wallpaper" && wall) ? wall : theme

    function c(v, fb) { try { return Qt.color(v); } catch (e) { return Qt.color(fb); } }
    function lin(x) { return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); }
    function lum(k) { return 0.2126 * lin(k.r) + 0.7152 * lin(k.g) + 0.0722 * lin(k.b); }
    function ratio(a, b) { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); }
    function solid(k) { return Qt.rgba(k.r, k.g, k.b, 1); }
    // move colour a towards white or black (whichever contrasts) until it reaches min against bg
    function ensure(a, bg, min) {
        let k = solid(a); const toward = lum(bg) > 0.5 ? 0 : 1;
        for (let i = 0; i < 24 && ratio(k, bg) < min; i++) k = Qt.rgba(k.r + (toward - k.r) * 0.12, k.g + (toward - k.g) * 0.12, k.b + (toward - k.b) * 0.12, 1);
        return k;
    }
    readonly property color tLine: solid(c(src.surface || "#1A2226", "#1A2226"))
    readonly property color tText: ensure(c(src.text || "#FFFFFF", "#FFFFFF"), tLine, 7)
    readonly property color tMuted: ensure(c(src.muted || "#B5C0C6", "#B5C0C6"), tLine, 4.5)
    readonly property color tAccent: ensure(Cfg.accent !== "" ? c(Cfg.accent, "#E2B585") : c(src.accent || "#E2B585", "#E2B585"), tLine, 4.5)
    readonly property color tCool: ensure(c((src.wall && src.wall[2]) || src.accent || "#8FA0BD", "#8FA0BD"), tLine, 4.5)
    readonly property color tGood: ensure(c(src.good || "#8FDCA8", "#8FDCA8"), tLine, 4.5)
    readonly property color tWarn: ensure(c(src.warn || "#EBCB7A", "#EBCB7A"), tLine, 4.5)
    readonly property color tBad: ensure(c(src.bad || "#FF8E85", "#FF8E85"), tLine, 4.5)

    property color line: tLine
    property color text: tText
    property color muted: tMuted
    property color accent: tAccent
    property color cool: tCool
    property color good: tGood
    property color warn: tWarn
    property color bad: tBad
    readonly property color accentText: lum(accent) > 0.4 ? "#101214" : "#FFFFFF"
    readonly property color chip: Qt.rgba(text.r, text.g, text.b, 0.09)
    readonly property color chipHover: Qt.rgba(text.r, text.g, text.b, 0.16)
    readonly property color hair: Qt.rgba(text.r, text.g, text.b, 0.14)
    readonly property real fade: Cfg.motion ? 420 : 0
    Behavior on line { ColorAnimation { duration: root.fade } }
    Behavior on text { ColorAnimation { duration: root.fade } }
    Behavior on muted { ColorAnimation { duration: root.fade } }
    Behavior on accent { ColorAnimation { duration: root.fade } }
    Behavior on cool { ColorAnimation { duration: root.fade } }
    Behavior on good { ColorAnimation { duration: root.fade } }
    Behavior on warn { ColorAnimation { duration: root.fade } }
    Behavior on bad { ColorAnimation { duration: root.fade } }

    FileView { id: tf; path: Cfg.stateDir + "/theme.json"; watchChanges: true; printErrors: false
        onLoaded: { try { root.theme = JSON.parse(text()); } catch (e) {} }
        onFileChanged: reload() }
    FileView { id: bf; path: Cfg.modexDir + "/themes/" + Cfg.themeId + ".json"; printErrors: false
        onLoaded: { if (!tf.loaded) { try { root.theme = JSON.parse(text()); } catch (e) {} } } }
    readonly property string img: Cfg.wallpaperFile
    onImgChanged: derive()
    Connections { target: Cfg; function onColorsChanged() { root.derive(); } function onLoadedChanged() { root.derive(); } }
    function derive() {
        if (Cfg.colors !== "wallpaper" || !Cfg.loaded) return;
        wp.command = [Cfg.themeScript, "wallpaper-palette"].concat(img !== "" ? ["--image", img] : []);
        wp.running = true;
    }
    Process { id: wp
        stdout: StdioCollector { onStreamFinished: { try { const t = JSON.parse(text); if (t && t.surface) root.wall = t; } catch (e) { root.wall = null; } } }
        onExited: code => { if (code !== 0) root.wall = null; } }
}
