import QtQuick
import "../../core"
import "../../services"
import ".."

// Math result: the input muted above, the result large and thin, the numeric value and the LaTeX string as readable plain text.
WidgetBase {
    id: w
    kind: "math"
    property var wd: ({})
    readonly property var names: ({ evaluate: "Result", integral: "Integral", definite_integral: "Definite integral", derivative: "Derivative", limit: "Limit", solve: "Solutions", simplify: "Simplified", factor: "Factored", expand: "Expanded" })
    function plain(s) {
        let t = String(s || "");
        for (let i = 0; i < 4; i++) t = t.replace(/\\frac\s*\{([^{}]*)\}\s*\{([^{}]*)\}/g, "($1)/($2)").replace(/\\sqrt\s*\{([^{}]*)\}/g, "√($1)");
        const m = { "\\int": "∫", "\\pi": "π", "\\infty": "∞", "\\cdot": "·", "\\times": "×", "\\left": "", "\\right": "", "\\,": " ", "\;": " ", "\\!": "", "\\to": "→",
                    "\\le": "≤", "\\ge": "≥", "\\ne": "≠", "\\theta": "θ", "\\alpha": "α", "\\beta": "β", "\\lim": "lim", "\\sin": "sin", "\\cos": "cos", "\\tan": "tan", "\\log": "log", "\\ln": "ln", "\\exp": "exp", "\\sum": "Σ", "\\partial": "∂", "\\frac": "frac" };
        for (const k in m) t = t.split(k).join(m[k]);
        t = t.replace(/\^\{([^{}]*)\}/g, "^($1)").replace(/_\{([^{}]*)\}/g, "_($1)").replace(/[{}]/g, "").replace(/\\/g, "").replace(/\s+/g, " ").trim();
        return t.slice(0, 300);
    }
    implicitHeight: col.implicitHeight
    Column { id: col; width: parent.width - Theme.sp(28); spacing: Theme.sp(4)
        Label { width: parent.width; text: (wd.input || "") !== "" ? wd.input : (w.names[wd.operation] || "Result"); color: Theme.muted; font.pixelSize: w.fsLabel + 1; elide: Text.ElideRight }
        Item { width: parent.width; height: Theme.sp(52)
            Label { id: rl; width: parent.width - Theme.sp(36); anchors.verticalCenter: parent.verticalCenter; text: wd.result || ""; font.pixelSize: w.fsHero; font.weight: Font.Light; font.family: Theme.iconFont; elide: Text.ElideRight }
            Item { id: cp; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: Theme.sp(32); height: width
                opacity: w.hovered ? (cm.containsMouse ? 1 : 0.6) : 0
                Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: 140 } }
                Icon { anchors.centerIn: parent; name: "copy"; size: Theme.sp(16); check: "box" }
                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: cp.opacity > 0.3
                    onClicked: { Island.copy(wd.result || ""); Island.osd("custom", "", "Copied", -1, 1400, wd.result || ""); } } } }
        Label { width: parent.width; visible: (wd.numeric || "") !== "" && wd.numeric !== wd.result; text: "≈ " + wd.numeric; color: Theme.muted; font.pixelSize: w.fsBody - 1; font.family: Theme.iconFont }
        Label { width: parent.width; visible: (wd.latex || "") !== ""; topPadding: Theme.sp(4); text: w.plain(wd.latex); color: Theme.muted; font.pixelSize: w.fsLabel; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
    }
}
