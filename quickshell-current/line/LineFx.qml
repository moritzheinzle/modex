import QtQuick
import "../core"

// The drops of one output drawn into one window. Every window of an output binds the same field, so edges, strips and panel
// surfaces show one continuous shape; `origin` is where this window sits on the output.
ShaderEffect {
    id: shader
    required property var field
    property point origin: Qt.point(0, 0)
    property bool cuts: true                 // strips step aside where a panel surface draws
    property int selfIdx: -1                 // a panel surface only yields to the surfaces below it (lower index), so overlaps are drawn once
    readonly property vector4d none: Qt.vector4d(0, 0, 0, 0)
    property vector4d geom: field.geom
    property vector4d base: field.baseV
    property vector4d win: Qt.vector4d(origin.x, origin.y, width, height)
    property vector4d swell: field.swellV
    property vector4d wave: field.waveV
    property vector4d pe: field.edgesV
    property vector4d po: field.openV
    property vector4d p0: field.pV0
    property vector4d p1: field.pV1
    property vector4d p2: field.pV2
    property vector4d p3: field.pV3
    property vector4d g0: field.gV0
    property vector4d g1: field.gV1
    property vector4d g2: field.gV2
    property vector4d g3: field.gV3
    property vector4d g4: field.gV4
    property vector4d cut0: (cuts && (selfIdx < 0 || 0 < selfIdx)) ? field.cutV0 : none
    property vector4d cut1: (cuts && (selfIdx < 0 || 1 < selfIdx)) ? field.cutV1 : none
    property vector4d cut2: (cuts && (selfIdx < 0 || 2 < selfIdx)) ? field.cutV2 : none
    property vector4d cut3: (cuts && (selfIdx < 0 || 3 < selfIdx)) ? field.cutV3 : none
    property vector4d cFill: Qt.vector4d(Pal.fill.r, Pal.fill.g, Pal.fill.b, Pal.fill.a)
    property vector4d cLit: Qt.vector4d(Pal.accent.r, Pal.accent.g, Pal.accent.b, 1)
    property vector4d cA: Qt.vector4d(Pal.trio[0][0], Pal.trio[0][1], Pal.trio[0][2], 1)
    property vector4d cB: Qt.vector4d(Pal.trio[1][0], Pal.trio[1][1], Pal.trio[1][2], 1)
    property vector4d cC: Qt.vector4d(Pal.trio[2][0], Pal.trio[2][1], Pal.trio[2][2], 1)
    property vector4d fx: field.fxV                  // rim amount, rim phase, join radius, visibility
    property vector4d fx2: Qt.vector4d(Pal.light ? 0.20 : 0.34, Cfg.corner, field.aiBody, 0)
    blending: true
    fragmentShader: Qt.resolvedUrl("line.frag.qsb")
}
