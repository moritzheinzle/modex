import QtQuick
import Quickshell
import "../core"
import "icons/IconReg.js" as Reg
// Text that centres by cap height: the item centre is the centre of the capital letters (not of the line box),
// so a Label and an Icon with the same centre line look aligned. Numbers are tabular.
Text {
    id: l
    property bool capCenter: true
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.fs
    font.features: { "tnum": 1 }
    textFormat: Text.PlainText
    elide: Text.ElideRight
    renderType: Text.NativeRendering
    FontMetrics { id: fm; font: l.font }
    readonly property real cap: fm.capHeight > 0 ? fm.capHeight : font.pixelSize * 0.727
    // line box centre minus cap centre, rounded to whole device pixels
    readonly property real capOffset: {
        const dpr = l.Window.window ? l.Window.window.devicePixelRatio : 1;
        return capCenter ? Math.round(((fm.ascent + fm.descent) / 2 - (fm.ascent - cap / 2)) * dpr) / dpr : 0;
    }
    // scene y of the middle of the capital letters (single line)
    function capCenterY() { return mapToItem(null, 0, height / 2).y + capOffset; }
    transform: Translate { y: l.capOffset }
    readonly property bool _test: Quickshell.env("MODEX_TEST") === "1"
    Component.onCompleted: if (_test) Reg.addLabel(l)
    Component.onDestruction: if (_test) Reg.delLabel(l)
}
