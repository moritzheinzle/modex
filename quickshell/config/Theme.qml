pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    readonly property string mode: Config.theme
    readonly property bool isLight: mode === "paper" || mode === "sand"

    // Typography
    readonly property string fontSans: "Inter"
    readonly property string fontMono: "JetBrainsMono Nerd Font"

    // Strict 36px optical centerline grid
    readonly property int stripHeight: 36
    readonly property int earSize: 18
    readonly property int notchRadiusIdle: 16
    readonly property int notchRadiusOpen: 26

    // 120Hz smooth timings
    readonly property int animFast: 160
    readonly property int animMedium: 300
    readonly property int animSpring: 400

    // Cohesive surface tokens across all 6 themes
    readonly property color notchBg: {
        if (mode === "glass")    return Qt.rgba(0.025, 0.028, 0.038, 0.72);
        if (mode === "paper")    return "#F4F1EA";
        if (mode === "sand")     return "#EFE9DE";
        if (mode === "graphite") return "#151619";
        if (mode === "midnight") return "#000000";
        return "#050506"; // obsidian (default)
    }

    readonly property color barBg: {
        if (mode === "glass")    return Qt.rgba(0.025, 0.028, 0.038, 0.56);
        if (mode === "paper")    return Qt.rgba(0.957, 0.945, 0.918, 0.94);
        if (mode === "sand")     return Qt.rgba(0.937, 0.914, 0.871, 0.94);
        if (mode === "graphite") return Qt.rgba(0.082, 0.086, 0.098, 0.92);
        if (mode === "midnight") return "#000000";
        return Qt.rgba(0.02, 0.02, 0.025, 0.94); // obsidian
    }

    readonly property color pillBg: {
        if (mode === "glass")    return Qt.rgba(1, 1, 1, 0.09);
        if (mode === "paper")    return Qt.rgba(0.10, 0.10, 0.09, 0.06);
        if (mode === "sand")     return Qt.rgba(0.12, 0.11, 0.09, 0.07);
        if (mode === "graphite") return Qt.rgba(1, 1, 1, 0.08);
        return Qt.rgba(1, 1, 1, 0.07);
    }

    readonly property color chipBg: {
        if (mode === "glass")    return Qt.rgba(1, 1, 1, 0.12);
        if (mode === "paper")    return Qt.rgba(0.10, 0.10, 0.09, 0.07);
        if (mode === "sand")     return Qt.rgba(0.12, 0.11, 0.09, 0.08);
        if (mode === "graphite") return Qt.rgba(1, 1, 1, 0.09);
        return Qt.rgba(1, 1, 1, 0.085);
    }

    readonly property color chipHover: {
        if (isLight) return Qt.rgba(0.10, 0.10, 0.09, 0.13);
        return Qt.rgba(1, 1, 1, 0.16);
    }

    readonly property color border: {
        if (mode === "glass")    return Qt.rgba(1, 1, 1, 0.24);
        if (isLight)             return Qt.rgba(0.10, 0.10, 0.09, 0.12);
        return Qt.rgba(1, 1, 1, 0.11);
    }

    readonly property color sheen: {
        if (mode === "glass") return Qt.rgba(1, 1, 1, 0.28);
        if (isLight)          return Qt.rgba(1, 1, 1, 0.72);
        return Qt.rgba(1, 1, 1, 0.08);
    }

    // Text colors
    readonly property color textPrimary: isLight ? "#1A1917" : "#F5F5F7"
    readonly property color textColor: textPrimary
    readonly property color textMuted: isLight ? Qt.rgba(0.10, 0.10, 0.09, 0.54) : Qt.rgba(0.96, 0.96, 0.97, 0.54)

    // Restrained Apple-neutral & semantic accents (no garish blue outlines!)
    readonly property color accent: {
        if (mode === "glass")    return "#E5E5EA";
        if (mode === "paper")    return "#1A1917";
        if (mode === "sand")     return "#2D2A26";
        if (mode === "graphite") return "#D1D1D6";
        if (mode === "midnight") return "#FFFFFF";
        return "#F5F5F7"; // obsidian: crisp Apple monochrome white accent
    }

    readonly property color accentSecondary: isLight ? "#6E6A63" : "#A1A1A6"
    readonly property color green: isLight ? "#15803D" : "#30D158"
    readonly property color amber: isLight ? "#D97706" : "#FF9F0A"
    readonly property color red:   isLight ? "#DC2626" : "#FF453A"
}
