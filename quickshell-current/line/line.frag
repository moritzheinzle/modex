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
    vec4 cRim;     // rim colour (rgba)
    vec4 fx;       // flow amount, flow phase (0..1), meniscus radius, visibility
    vec4 fx2;      // glow, shadow, rim, flow wavelength
    vec4 topBar;   // topThickness, notchMode, notchH, modeLiquid
    vec4 nL;       // centreX, halfW, height, openSuppress
    vec4 nC;       // centreX, halfW, height, openSuppress
    vec4 nR;       // centreX, halfW, height, openSuppress
} u;

const float PI = 3.14159265;
float smx(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / max(k, 1e-3); return max(a, b) + h * h * h * k / 6.0; }
float cd(float a, float b, float P) { float d = a - b; d -= P * floor(d / P + 0.5); return abs(d); }
float sgn(float a, float b, float P) { float d = a - b; d -= P * floor(d / P + 0.5); return d; }
// first order distance to a superellipse |x/a|^n + |y/b|^n = 1 (negative inside), normalized to avoid pow overflow
float superD(vec2 p, float a, float b, float n) {
    float u = abs(p.x) / a;
    float v = abs(p.y) / b;
    float m = max(u, v);
    if (m < 1e-6) return -min(a, b);
    float ru = max(u / m, 1e-6);
    float rv = max(v / m, 1e-6);
    float g = m * pow(pow(ru, n) + pow(rv, n), 1.0 / n);
    float gu = max(u / g, 1e-6);
    float gv = max(v / g, 1e-6);
    float gl = length(vec2(pow(gu, n - 1.0) / a, pow(gv, n - 1.0) / b));
    return (g - 1.0) / max(gl, 1e-4);
}
const float GAP = 9.0;
// one panel body. Local axes: x along the edge, y inward from the screen edge.
void panel(vec4 p, float e0, float o, vec2 q, float W, float H, float B, float men, float modeLiquid, inout float F, inout float neck) {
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
    float n = mix(2.0, mix(5.0, 4.2, modeLiquid), smoothstep(24.0, 150.0, min(2.0 * hh, 2.0 * a)));
    float ext = max(smoothstep(0.35, 0.9, o), smoothstep(42.0, 90.0, p.z)) * (1.0 - det); // straight sides up to the edge once filled
    float ey = y - y0;
    float yy = ey > 0.0 ? ey : ey * (1.0 - ext);
    float Fb = -superD(vec2(x - p.x, yy), a, hh, n);
    float k = mix(1.5, 2.2, modeLiquid) * men * smoothstep(0.0, 8.0, p.z) * (1.0 - det) * (1.0 - det);
    if (k > 0.01) {
        float hMen = max(k - abs(F - Fb), 0.0) / k;
        neck = max(neck, hMen * smoothstep(0.0, 4.0, k));
        F = smx(F, Fb, k);
    } else {
        F = max(F, Fb);
    }
}
// one top status hanging liquid drop unioned seamlessly into the top border with wide C2 concave meniscus necks
void notch(vec4 n, vec2 q, float Bt, float men, float modeLiquid, inout float F, inout float neck) {
    float sup = clamp(n.w, 0.0, 1.0);
    float h = max((Bt + max(n.z - 2.0, 0.0)) * (1.0 - sup), 0.0);
    if (n.y <= 0.5 || h <= Bt + 0.5) return;
    float a = max(n.y + 12.0, 1.0);
    float nExp = mix(4.2, 2.8, modeLiquid);
    float Fn = -superD(vec2(q.x - n.x, max(q.y, 0.0)), a, h, nExp);
    float protrude = max(h - Bt, 1.0);
    float kn = mix(10.0, 22.0, modeLiquid) * smoothstep(0.0, 10.0, protrude);
    if (kn > 0.01) {
        float hMen = max(kn - abs(F - Fn), 0.0) / kn;
        neck = max(neck, hMen * smoothstep(0.0, 4.0, kn));
        F = smx(F, Fn, kn);
    } else {
        F = max(F, Fn);
    }
}
float gauge(vec4 g, float s, float P) {
    if (g.w < 0.001 || g.z < 0.001 || abs(g.y - g.x) < 0.5) return 0.0;
    float len = abs(g.y - g.x), dir = sign(g.y - g.x);
    float fill = len * clamp(g.z, 0.0, 1.0);
    float mid = 0.5 * fill;
    float u0 = (s - g.x) * dir - mid;
    float t = u0 - P * floor(u0 / P + 0.5) + mid;
    float on = smoothstep(-2.0, 2.0, t) * (1.0 - smoothstep(-2.0, 2.0, t - fill));
    return on * g.w;
}

void main() {
    if (u.fx.w <= 0.001) { fragColor = vec4(0.0); return; }
    vec2 q = u.win.xy + qt_TexCoord0 * u.win.zw;
    // regions another surface draws; deferred until after dFdx/dFdy so quad edges remain seam-free
    bool cut = false;
    vec4 cs[4] = vec4[4](u.cut0, u.cut1, u.cut2, u.cut3);
    for (int i = 0; i < 4; i++) if (q.x >= cs[i].x && q.x < cs[i].z && q.y >= cs[i].y && q.y < cs[i].w) cut = true;

    float W = u.geom.x, H = u.geom.y, B = u.geom.z, R = u.geom.w;
    float Bt = max(u.topBar.x, B);
    float modeLiquid = clamp(u.topBar.w, 0.0, 1.0);
    vec2 c = q - vec2(0.5 * W, 0.5 * (Bt + H - B));
    vec2 core = vec2(0.5 * W - B - R, 0.5 * (H - Bt - B) - R);
    vec2 d = abs(c) - core;
    float sd = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - R;      // > 0 in the frame, < 0 in the hole

    // arc length along the rounded contour, clockwise from the top left
    float Lt = 2.0 * core.x, Lr = 2.0 * core.y, ar = 0.5 * PI * R, P = max(2.0 * Lt + 2.0 * Lr + 4.0 * ar, 1.0);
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
    float wg = max(u.wave.z, 1.0);
    float wv = u.wave.y * exp(-pow(cd(s, u.wave.x, P) / wg, 2.0));
    float ga = max(max(gauge(u.g0, s, P), gauge(u.g1, s, P)), max(gauge(u.g2, s, P), gauge(u.g3, s, P)));
    float F = sd + wv + 1.6 * ga;
    float men = u.fx.z;
    float neck = 0.0;

    // integrated top status micro-notches (Left, Centre, Right)
    if (u.topBar.y > 0.5) {
        notch(u.nL, q, Bt, men, modeLiquid, F, neck);
        notch(u.nC, q, Bt, men, modeLiquid, F, neck);
        notch(u.nR, q, Bt, men, modeLiquid, F, neck);
    }

    // moveable glossy liquid droplet along the border (Liquid Drop mode only)
    if (modeLiquid > 0.5 && u.swell.y > 0.15) {
        float amp = u.swell.y;
        float eg = u.swell.w;
        float stretch = eg < 0.5 ? 1.42 : (eg > 1.5 && eg < 2.5 ? 0.78 : 1.0);
        float vel = u.swell.z;
        float velBoost = 1.0 + 0.18 * clamp(abs(vel) / 55.0, 0.0, 1.0);
        float b = (0.56 * amp + 2.6) * stretch;
        float aa = (0.56 * amp + 2.6) * (1.85 - 0.9 * amp / (amp + 14.0)) / sqrt(stretch) * velBoost;
        float ds = sgn(s, u.swell.x, P);
        float dpt = -F;
        float skewX = ds - 0.09 * clamp(vel, -45.0, 45.0) * clamp(dpt / max(amp, 1.0), 0.0, 1.0);
        float Fb = -superD(vec2(skewX, dpt - (amp - b)), aa, b, 2.0);
        float ks = min(1.3 * men, 2.0 * amp + 5.0) * smoothstep(0.0, 5.0, amp);
        if (ks > 0.01) {
            float hMen = max(ks - abs(F - Fb), 0.0) / ks;
            neck = max(neck, hMen * smoothstep(0.0, 4.0, ks));
            F = smx(F, Fb, ks);
        } else {
            F = max(F, Fb);
        }
    }

    float Fbase = F;
    vec4 pa[4] = vec4[4](u.p0, u.p1, u.p2, u.p3);
    float pes[4] = float[4](u.pe.x, u.pe.y, u.pe.z, u.pe.w);
    float pos[4] = float[4](u.po.x, u.po.y, u.po.z, u.po.w);
    float dm = 0.0;
    for (int i = 0; i < 4; i++) { panel(pa[i], pes[i], pos[i], q, W, H, B, men, modeLiquid, F, neck); dm = max(dm, pa[i].z); }

    vec2 grad = vec2(dFdx(F), dFdy(F));
    float gLen = length(grad);
    float g = max(gLen, 1e-3);
    vec2 nrm = -grad / max(gLen, 1e-4);
    if (cut) { fragColor = vec4(0.0); return; }
    float cov = clamp(F / g + 0.5, 0.0, 1.0);

    // light along the contour: AI flow
    float fl = 0.0;
    if (u.fx.x > 0.001) {
        float ph = fract(s / max(u.fx2.w, 1.0) - u.fx.y);
        fl = u.fx.x * pow(0.5 + 0.5 * cos(2.0 * PI * ph), 5.0);
    }
    // body: pure frame colour, whisper-quiet hairline rim (0.08..0.12), subtle specular neck sheen in liquid mode
    vec3 col = u.cLine.rgb;
    float inner = exp(-max(F, 0.0) / 3.5);
    float rimW = mix(1.0, 1.2, modeLiquid);
    float edge = (1.0 - smoothstep(0.15, rimW, F)) * u.fx2.z;
    vec3 rimTint = mix(u.cRim.rgb, mix(u.cCool.rgb, u.cLit.rgb, 0.35), 0.20 * modeLiquid);
    float rimStr = mix(0.08, 0.12, modeLiquid);
    col = mix(col, rimTint, clamp(edge * rimStr, 0.0, 0.12));
    // specular liquid sheen along curved meniscus necks in liquid mode
    float specDir = 0.55 + 0.45 * clamp(dot(nrm, normalize(vec2(-0.4, 0.9))), 0.0, 1.0);
    float specBand = exp(-max(F, 0.0) / 3.8) * smoothstep(-0.8, 0.5, F);
    float spec = modeLiquid * neck * specBand * specDir;
    col = mix(col, mix(u.cCool.rgb, vec3(1.0), 0.72), clamp(spec * 0.22, 0.0, 0.22));

    float wLit = clamp(abs(wv) / 7.0, 0.0, 1.0) * clamp(u.wave.y / 6.0, 0.0, 1.0);
    col = mix(col, mix(u.cCool.rgb, u.cLit.rgb, 0.65), wLit * 0.55 * (0.4 + 0.6 * inner));
    float gAmt = clamp(ga, 0.0, 1.0);
    col = mix(col, u.cLit.rgb, gAmt * (0.62 + 0.32 * smoothstep(0.0, 4.5, F)));
    col += mix(u.cLit.rgb, u.cCool.rgb, 0.5 + 0.5 * sin(s * 0.01)) * fl * (0.3 + 0.7 * inner);
    float a = cov * u.cLine.a;
    vec4 body = vec4(col * a, a);
    // crisp drop shadow only on emerging drawers, plus glow halo for waves/gauges/AI flow
    float out0 = max(-F, 0.0);
    float drawerProx = smoothstep(0.15, 3.5, F - Fbase) * smoothstep(1.0, 20.0, dm);
    float sh = u.fx2.y * drawerProx * exp(-out0 / 7.0) * (1.0 - cov);
    vec3 haloCol = mix(u.cLit.rgb, u.cCool.rgb, 0.5) * fl * 0.55 * exp(-out0 / 7.0)
                 + u.cLit.rgb * gAmt * 0.34 * exp(-out0 / 6.0)
                 + mix(u.cCool.rgb, u.cLit.rgb, 0.65) * wLit * 0.25 * exp(-out0 / 6.0);
    vec3 halo = haloCol * (1.0 - cov);
    float haloA = clamp(max(halo.r, max(halo.g, halo.b)) * 0.85, 0.0, 1.0);
    vec4 outc = body + vec4(0.0, 0.0, 0.0, sh * (1.0 - a));
    outc.rgb += halo;
    outc.a = clamp(outc.a + haloA * (1.0 - outc.a), 0.0, 1.0);
    fragColor = outc * u.fx.w * u.qt_Opacity;
}
