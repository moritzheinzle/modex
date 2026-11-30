import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../services"
import ".."

// Math result: big result, the input, a numeric pill, copy, and the LaTeX string shown as readable plain text.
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
    implicitHeight: col.implicitHeight + Theme.s3 * 2
    Column { id: col; x: Theme.s4; y: Theme.s3; width: parent.width - Theme.s4 * 2 - Theme.sp(24); spacing: Theme.s1
        Label { text: (w.names[wd.operation] || "Result").toUpperCase(); color: Theme.muted; font.pixelSize: Theme.fsXs; font.letterSpacing: 1; elide: Text.ElideNone }
        Label { width: parent.width; visible: (wd.input || "") !== ""; text: wd.input; color: Theme.muted; font.pixelSize: Theme.fsSmall; elide: Text.ElideRight }
        Label { width: parent.width; text: wd.result || ""; font.pixelSize: Theme.sp(34); font.weight: Font.Light; font.family: Theme.iconFont; elide: Text.ElideRight }
        Row { spacing: Theme.s2; topPadding: Theme.s1
            Rectangle { visible: (wd.numeric || "") !== "" && wd.numeric !== wd.result; height: Theme.sp(24); width: np.implicitWidth + Theme.s3 * 2; radius: height / 2; color: Theme.chipHover
                Label { id: np; anchors.centerIn: parent; text: "≈ " + wd.numeric; font.pixelSize: Theme.fsSmall; font.family: Theme.iconFont; elide: Text.ElideNone } }
            Btn { id: cp; height: Theme.sp(24); width: cl.implicitWidth + Theme.s3 * 2; radius: height / 2; onClicked: { Island.copy(wd.result || ""); Island.osd("custom", "", "Copied", -1, 1400, wd.result || ""); }
                Row { id: cl; anchors.centerIn: parent; spacing: Theme.s1
                    Glyph { text: ""; font.pixelSize: Theme.fsSmall; anchors.verticalCenter: parent.verticalCenter }
                    Label { text: "Copy"; font.pixelSize: Theme.fsSmall; elide: Text.ElideNone; anchors.verticalCenter: parent.verticalCenter } } } }
        Label { width: parent.width; visible: (wd.latex || "") !== ""; topPadding: Theme.s1; text: w.plain(wd.latex); color: Theme.muted; font.pixelSize: Theme.fsSmall; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
    }
}
