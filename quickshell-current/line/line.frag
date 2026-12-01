#version 440
// The living line: one SDF fragment shader draws the whole edge of the output as a liquid.
// Frame = screen minus a rounded inner box (the edge slab). Its contour is offset by a travelling wave and the gauges, both
// functions of the arc length s along the contour (so they flow around the corners at constant speed). The pointer swell is a
// hanging bead and each of up to four panels is a body (superellipse, near-vertical sides, generous convex bottom). Slab,
// bead and bodies are joined with a cubic smooth minimum, which makes the concave meniscus where liquid meets the edge
// (tangent to the edge line, C2) and allows pinch-off: a body can detach and float 8 px from the edge.
// Every input is a uniform; nothing here animates by itself.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 geom;     // W, H, base thickness, inner radius
    vec4 win;      // window origin x, y and size w, h (screen px)
    vec4 swell;    // s, amplitude, sigma, edge of the pointer (gravity)
    vec4 wave;     // s, amplitude, sigma
    vec4 pe;       // edge of each panel (0 top 1 right 2 bottom 3 left) + 10 when it may float free
    vec4 po;       // how open each panel is (0..1.2)
    vec4 p0; vec4 p1; vec4 p2; vec4 p3;   // centre along the edge, half length, depth, detach (0 attached .. 1 floating)
    vec4 g0; vec4 g1; vec4 g2; vec4 g3;   // gauge: s from, s to, fraction, strength
    vec4 cut0; vec4 cut1; vec4 cut2; vec4 cut3;  // rects (x0 y0 x1 y1) another surface draws instead
    vec4 cLine; vec4 cLit; vec4 cCool;
    vec4 fx;       // flow amount, flow phase (0..1), meniscus radius, visibility
    vec4 fx2;      // glow, shadow, rim, flow wavelength
} u;

const float PI = 3.14159265;
float smx(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / max(k, 1e-3); return max(a, b) + h * h * h * k / 6.0; }
float cd(float a, float b, float P) { float d = a - b; d -= P * floor(d / P + 0.5); return abs(d); }
float sgn(float a, float b, float P) { float d = a - b; d -= P * floor(d / P + 0.5); return d; }
float pn3(float a, float b) { return pow(max(a * a * a + b * b * b, 1e-9), 1.0 / 3.0); }
// first order distance to a superellipse |x/a|^n + |y/b|^n = 1 (negative inside)
float superD(vec2 p, float a, float b, float n) {
    float u = abs(p.x) / a, v = abs(p.y) / b;
    float g = pow(max(pow(u, n) + pow(v, n), 1e-8), 1.0 / n);
    float gl = length(vec2(pow(u, n - 1.0) / a, pow(v, n - 1.0) / b)) / max(pow(g, n - 1.0), 1e-4);
    return (g - 1.0) / max(gl, 1e-4);
}
const float GAP = 9.0;
// one panel body. Local axes: x along the edge, y inward from the screen edge.
void panel(vec4 p, float e0, float o, vec2 q, float W, float H, float B, float men, inout float F) {
    if (p.z < 0.05) return;
    float fl = step(9.5, e0), e = e0 - 10.0 * fl;
    float x, y;
    if (e < 0.5) { x = q.x; y = q.y; }
    else if (e < 1.5) { x = q.y; y = W - q.x; }
    else if (e < 2.5) { x = q.x; y = H - q.y; }
    else { x = q.y; y = q.x; }
    float det = p.w;
    float yb = B + p.z + det * GAP;                       // outer end of the body
    float hh = max(min(p.z * 0.5, mix(130.0, 1e4, fl)), 1.0);
    float y0 = yb - hh;
    float a = max(p.y, 1.0);
    float n = mix(2.0, 4.6, smoothstep(24.0, 150.0, min(2.0 * hh, 2.0 * a)));
    float ext = smoothstep(0.35, 0.9, o) * (1.0 - det);   // straight sides up to the edge once the body has filled
    float ey = y - y0;
    float yy = ey > 0.0 ? ey : ey * (1.0 - ext);
    float Fb = -superD(vec2(x - p.x, yy), a, hh, n);
    float k = 2.4 * men * smoothstep(0.0, 8.0, p.z) * (1.0 - det) * (1.0 - det);
    F = k > 0.01 ? smx(F, Fb, k) : max(F, Fb);
}
float gauge(vec4 g, float s, float P) {
    if (g.w < 0.001 || g.z < 0.001) return 0.0;
    float len = abs(g.y - g.x), dir = sign(g.y - g.x);
    float t = (s - g.x) * dir;
    t = t - P * floor(t / P + 0.5) * 0.0;
    float on = smoothstep(-2.0, 2.0, t) * (1.0 - smoothstep(-2.0, 2.0, t - len * g.z));
    return on * g.w;
}

void main() {
    vec2 q = u.win.xy + qt_TexCoord0 * u.win.zw;
    // regions another surface draws
    vec4 cs[4] = vec4[4](u.cut0, u.cut1, u.cut2, u.cut3);
    for (int i = 0; i < 4; i++) if (q.x >= cs[i].x && q.x < cs[i].z && q.y >= cs[i].y && q.y < cs[i].w) { fragColor = vec4(0.0); return; }

    float W = u.geom.x, H = u.geom.y, B = u.geom.z, R = u.geom.w;
    vec2 c = q - 0.5 * vec2(W, H);
    vec2 core = 0.5 * vec2(W, H) - vec2(B + R);
    vec2 d = abs(c) - core;
    float sd = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - R;      // > 0 in the frame, < 0 in the hole

    // arc length along the rounded contour, clockwise from the top left
    float Lt = 2.0 * core.x, Lr = 2.0 * core.y, ar = 0.5 * PI * R, P = 2.0 * Lt + 2.0 * Lr + 4.0 * ar;
    bool rt = c.x > 0.0, bt = c.y > 0.0;
    float s;
    if (d.x > 0.0 && d.y > 0.0) {
        if (!bt && rt) s = Lt + R * atan(d.x, d.y);
        else if (bt && rt) s = Lt + ar + Lr + R * atan(d.y, d.x);
        else if (bt && !rt) s = 2.0 * Lt + Lr + 2.0 * ar + R * atan(d.x, d.y);
        else s = 2.0 * Lt + 2.0 * Lr + 3.0 * ar + R * atan(d.y, d.x);
    } else if (d.x > d.y) {
        s = rt ? Lt + ar + (c.y + core.y) : 2.0 * Lt + 3.0 * ar + Lr + (core.y - c.y);
    } else {
        s = bt ? Lt + 2.0 * ar + Lr + (core.x - c.x) : c.x + core.x;
    }

    // contour offsets: travelling wave and gauges (functions of the arc length)
    float wg = u.wave.z;
    float wv = u.wave.y * exp(-pow(cd(s, u.wave.x, P) / wg, 2.0));
    float ga = max(max(gauge(u.g0, s, P), gauge(u.g1, s, P)), max(gauge(u.g2, s, P), gauge(u.g3, s, P)));
    float F = sd + wv + 1.6 * ga;
    float men = u.fx.z;

    // pointer swell: a bead hanging from the line; rounder and narrower at the neck the further it extends
    if (u.swell.y > 0.15) {
        float amp = u.swell.y;
        float eg = u.swell.w;                              // gravity: top hangs (long), bottom rises as a dome (flat), sides symmetric
        float stretch = eg < 0.5 ? 1.18 : (eg > 1.5 && eg < 2.5 ? 0.86 : 1.0);
        float b = (0.55 * amp + 2.5) * stretch;
        float aa = (0.55 * amp + 2.5) * (1.9 - 0.95 * amp / (amp + 14.0)) * (1.0 / sqrt(stretch));
        float dpt = -sd;
        float Fb = -superD(vec2(sgn(s, u.swell.x, P), dpt - (amp - b)), aa, b, 2.0);
        F = smx(F, Fb, 2.4 * men * smoothstep(0.0, 5.0, amp));
    }
    vec4 pa[4] = vec4[4](u.p0, u.p1, u.p2, u.p3);
    float pes[4] = float[4](u.pe.x, u.pe.y, u.pe.z, u.pe.w);
    float pos[4] = float[4](u.po.x, u.po.y, u.po.z, u.po.w);
    float dm = 0.0;
    for (int i = 0; i < 4; i++) { panel(pa[i], pes[i], pos[i], q, W, H, B, men, F); dm = max(dm, pa[i].z); }

    float g = max(length(vec2(dFdx(F), dFdy(F))), 1e-3);
    float cov = clamp(F / g + 0.5, 0.0, 1.0);

    // light along the contour: AI flow
    float fl = 0.0;
    if (u.fx.x > 0.001) {
        float ph = fract(s / u.fx2.w - u.fx.y);
        fl = u.fx.x * pow(0.5 + 0.5 * cos(2.0 * PI * ph), 5.0);
    }
    // body: flat colour, a faint inner glow towards the face, a fine lit edge, flow and gauge light
    vec3 col = u.cLine.rgb;
    float inner = exp(-max(F, 0.0) / 3.5);
    col += u.cCool.rgb * u.fx2.x * 0.5 * inner;
    col += u.cCool.rgb * 0.05 * exp(-max(F, 0.0) / 40.0) * step(0.5, dm);
    float edge = (1.0 - smoothstep(0.2, 1.5, F)) * u.fx2.z;
    col = mix(col, u.cLit.rgb, clamp(edge * 0.55, 0.0, 1.0));
    col = mix(col, u.cLit.rgb, clamp(ga, 0.0, 1.0) * 0.9 * (0.4 + 0.6 * smoothstep(0.0, 6.0, F)));
    col += mix(u.cLit.rgb, u.cCool.rgb, 0.5 + 0.5 * sin(s * 0.01)) * fl * (0.3 + 0.7 * inner);
    float a = cov * u.cLine.a;
    vec4 body = vec4(col * a, a);
    // soft shadow and flow halo outside the body (towards the screen)
    float out0 = max(-F, 0.0);
    float sh = u.fx2.y * exp(-out0 / 9.0) * (1.0 - cov);
    vec3 halo = (mix(u.cLit.rgb, u.cCool.rgb, 0.5)) * fl * 0.55 * exp(-out0 / 7.0) * (1.0 - cov);
    vec4 outc = body + vec4(halo + vec3(0.0), (halo.r + halo.g + halo.b) / 3.0 * 0.0) + vec4(0.0, 0.0, 0.0, sh);
    outc.rgb += halo;
    outc.a = clamp(outc.a + (halo.r + halo.g + halo.b) * 0.12, 0.0, 1.0);
    fragColor = outc * u.fx.w * u.qt_Opacity;
}
