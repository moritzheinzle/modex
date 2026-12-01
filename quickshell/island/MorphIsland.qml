import QtQuick
import "../core"
import "../components"

// One morphing glass island. Targets (tx, tw, th) are set by the window; the surface springs to them.
// Only surface geometry, opacity and transform animate; content is laid out once at its target size.
// Height changes wait for the window buffer (gate), so no layer-surface resize happens during a morph.
Item {
    id: mi
    property real tx: 0
    property real tw: 0
    property real th: 0
    property real ty: 0
    property bool gate: true              // window buffer already big enough for th
    property bool flatTL: false
    property bool flatTR: false
    property bool flatBL: false
    property bool flatBR: false
    property bool attachTL: flatTL
    property bool attachTR: flatTR
    property real cutTop: 0
    property bool plate: true
    property real contentOpacity: 1
    property real dim: 1                  // 1 normal; < 1 dimmed and slightly smaller (a centre state is open)
    property string edge: "centre"        // which edge the island is anchored to: left | right | centre
    property color tint: Theme.surface
    property real rimAmt: 0
    property Item backdrop: null
    property alias surf: surf
    property alias inner: inner          // clipped to the surface while it morphs
    property alias hovered: surf.hovered
    default property alias content: inner.data
    readonly property bool animating: moveTimer.running
    // input mask: union of start and end while moving, exact shape once settled
    property real mx: tx
    property real my: ty
    property real mw: tw
    property real mh: th
    Item { id: maskItem; x: mi.mx; y: mi.my; width: mi.mw; height: mi.mh }
    property alias maskItem: maskItem

    property real ah: th
    function retarget() {
        const x0 = surf.x, y0 = surf.y, x1 = tx, w0 = surf.width, h0 = surf.height;
        const nx = Math.min(x0, x1), nr = Math.max(x0 + w0, x1 + tw), ny = Math.min(y0, ty), nb = Math.max(y0 + h0, ty + th);
        mx = nx; my = ny; mw = nr - nx; mh = nb - ny;
        moveTimer.restart();
    }
    onTxChanged: retarget()
    onTyChanged: retarget()
    onTwChanged: retarget()
    onThChanged: { if (gate) ah = th; retarget(); }
    onGateChanged: if (gate) { ah = th; retarget(); }
    Timer { id: moveTimer; interval: 900; onTriggered: { mi.mx = mi.tx; mi.my = mi.ty; mi.mw = mi.tw; mi.mh = mi.th; } }

    readonly property real k: Theme.springK * 1.25
    GlassSurface {
        id: surf
        y: mi.ty
        x: mi.tx
        width: mi.tw
        height: mi.ah
        plate: mi.plate
        backdrop: mi.backdrop
        radius: Theme.corner(height)
        tl: mi.flatTL ? 0 : radius
        tr: mi.flatTR ? 0 : radius
        bl: mi.flatBL ? 0 : radius
        br: mi.flatBR ? 0 : radius
        attachTL: mi.attachTL
        attachTR: mi.attachTR
        cutTop: mi.cutTop
        tint: mi.tint
        Behavior on tint { enabled: Theme.motion; ColorAnimation { duration: 160 } }
        rimAmt: mi.rimAmt
        opacity: 0.55 + 0.45 * ((mi.dim - 0.97) / 0.03)
        scale: mi.dim
        transformOrigin: mi.edge === "left" ? Item.TopLeft : mi.edge === "right" ? Item.TopRight : Item.Top
        Behavior on x { enabled: Theme.motion; SpringAnimation { spring: mi.k; damping: Theme.springDamp; epsilon: 0.25 } }
        Behavior on width { enabled: Theme.motion; SpringAnimation { spring: mi.k; damping: Theme.springDamp; epsilon: 0.25 } }
        Behavior on height { enabled: Theme.motion; SpringAnimation { spring: mi.k; damping: Theme.springDamp; epsilon: 0.25 } }
        Behavior on opacity { enabled: Theme.motion; NumberAnimation { duration: Theme.dur } }
        Behavior on scale { enabled: Theme.motion; NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic } }
        // content never leaves the glass while it morphs (the shadow is drawn by the surface, outside this)
        Item { id: inner; anchors.fill: parent; clip: true; opacity: mi.contentOpacity; enabled: mi.contentOpacity > 0.5 }
    }
}
