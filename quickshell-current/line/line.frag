#version 440
// One SDF fragment shader draws everything that hangs from the screen edges: the panel drops, and in the "line" rest mode a
// thin line at the top. The edge is a rectangle just outside the screen (inside it for the line), so at rest nothing shows.
// A panel is a drop: near-vertical sides, a continuous convex lower end (superelliptic corners and a slight belly), joined to
// the edge by a concave fillet that is tangent to both. It may pinch off and float free. No rim, outline or inner glow; only
// a soft shadow, and a coloured light around the open assistant. Every input is a uniform; nothing here animates by itself.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 geom;     // W, H
    vec4 base;     // thickness of the edge slab: top, right, bottom, left (negative = off screen)
    vec4 win;      // window origin x, y and size w, h (screen px)
    vec4 swell;    // s, amplitude, velocity, edge of the pointer droplet
    vec4 wave;     // s, amplitude, sigma
    vec4 pe;       // edge of each panel (0 top 1 right 2 bottom 3 left) + 10 when it may float free
    vec4 po;       // how open each panel is (0..1.2)
    vec4 p0; vec4 p1; vec4 p2; vec4 p3;   // centre along the edge, half length, depth, detach (0 attached .. 1 floating)
    vec4 g0; vec4 g1; vec4 g2; vec4 g3; vec4 g4;   // gauge: s from, s to, fraction, strength
    vec4 cut0; vec4 cut1; vec4 cut2; vec4 cut3;  // rects (x0 y0 x1 y1) another surface draws instead
    vec4 cFill; vec4 cLit; vec4 cA; vec4 cB; vec4 cC;
    vec4 fx;       // rim amount, rim phase (0..1), join radius, visibility
    vec4 fx2;      // shadow, corner radius, index of the assistant's panel (-1 none)
} u;

const float PI = 3.14159265;
const float GAP = 9.0;
const float N = 2.25;     // exponent of the corners: curvature starts and ends smoothly
float cd(float a, float b, float P) { float d = a - b; d -= P * floor(d / P + 0.5); return abs(d); }
float sgn(float a, float b, float P) { float d = a - b; d -= P * floor(d / P + 0.5); return d; }
float plen(vec2 v) {
    float m = max(v.x, v.y);
    if (m < 1e-5) return 0.0;
    vec2 n = max(v / m, vec2(1e-5));
    return m * pow(pow(n.x, N) + pow(n.y, N), 1.0 / N);
}
// union of two distances (negative inside) with a concave fillet of radius r
float join(float a, float b, float r) {
    if (r < 0.05) return min(a, b);
    return max(r, min(a, b)) - plen(max(vec2(r - a, r - b), 0.0));
}
// one drop. Local axes: x along the edge, y inward from the screen edge. Returns the body distance and the join radius.
float drop(vec4 p, float e0, vec2 q, float W, float H, float men, float rcWant, out float r, out float y, out float edgeB) {
    float fl = step(9.5, e0), e = e0 - 10.0 * fl;
    float x;
    if (e < 0.5) { x = q.x; y = q.y; edgeB = u.base.x; }
    else if (e < 1.5) { x = q.y; y = W - q.x; edgeB = u.base.y; }
    else if (e < 2.5) { x = q.x; y = H - q.y; edgeB = u.base.z; }
    else { x = q.y; y = q.x; edgeB = u.base.w; }
    float det = clamp(p.w, 0.0, 1.0), h = p.z, a = max(p.y, 1.0), B = max(edgeB, 0.0);
    r = min(men, h * 0.45) * (1.0 - det) * (1.0 - det);
    float rc = max(min(min(rcWant, a * 0.9), h - r * 0.7), 0.5);
    float rt = max(min(rc, h * 0.5) * det, 0.5);
    float t = clamp((x - p.x) / a, -1.0, 1.0);
    float sag = min(h * 0.08, 14.0) * (1.0 - 0.6 * det) * smoothstep(4.0, 30.0, rcWant);
    float yb = B + h + det * GAP - sag * t * t;
    float top = mix(-200.0, B + det * GAP, det);
    float mid = 0.5 * (top + yb);
    float rr = y > mid ? rc : rt;
    vec2 d = vec2(abs(x - p.x) - a, y > mid ? y - yb : top - y) + rr;
    return plen(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - rr;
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

    float W = u.geom.x, H = u.geom.y;
    // distance to the edge slab: negative in it, positive in the open screen
    vec4 dd = vec4(q.y - u.base.x, (W - q.x) - u.base.y, (H - q.y) - u.base.z, q.x - u.base.w);
    float D = min(min(dd.x, dd.y), min(dd.z, dd.w));
    // arc length along the edge, clockwise from the top left
    float s = D == dd.x ? q.x : D == dd.y ? W + q.y : D == dd.z ? W + H + (W - q.x) : 2.0 * W + H + (H - q.y);
    float P = 2.0 * W + 2.0 * H;

    // contour offsets: travelling wave and gauges (only used on the visible line, gauges also on their own)
    float wv = u.wave.y * exp(-pow(cd(s, u.wave.x, P) / max(u.wave.z, 1.0), 2.0));
    float ga = max(max(gauge(u.g0, s, P), gauge(u.g1, s, P)), max(max(gauge(u.g2, s, P), gauge(u.g3, s, P)), gauge(u.g4, s, P)));
    D -= wv + 5.0 * ga;

    // the droplet that follows the pointer along the line
    if (u.swell.y > 0.15) {
        float amp = u.swell.y, b = 0.5 * amp + 2.0, a = b * 2.2 * (1.0 + 0.18 * clamp(abs(u.swell.z) / 55.0, 0.0, 1.0));
        float ds = sgn(s, u.swell.x, P);
        vec2 e = vec2(ds / a, (D - (amp - b)) / b);
        float Fb = (length(e) - 1.0) * b;
        D = join(D, Fb, min(u.fx.z, amp * 1.6));
    }

    vec4 pa[4] = vec4[4](u.p0, u.p1, u.p2, u.p3);
    float pes[4] = float[4](u.pe.x, u.pe.y, u.pe.z, u.pe.w);
    float shadowD = 1e5, aiD = 1e5, aiY = 0.0;
    for (int i = 0; i < 4; i++) {
        if (pa[i].z < 0.05) continue;
        float r, y, eb;
        float body = drop(pa[i], pes[i], q, W, H, u.fx.z, u.fx2.y, r, y, eb);
        float joined = join(D, body, r);
        if (abs(float(i) - u.fx2.z) < 0.5) { aiD = join(y - eb, body, r); aiY = y - max(eb, 0.0); }
        D = joined;
        shadowD = min(shadowD, body + (1.0 - smoothstep(4.0, 40.0, pa[i].z)) * 40.0);
    }

    float F = -D;
    float g = max(length(vec2(dFdx(F), dFdy(F))), 1e-3);
    if (cut) { fragColor = vec4(0.0); return; }
    float cov = clamp(F / g + 0.5, 0.0, 1.0);

    vec3 col = u.cFill.rgb;
    float alpha = u.cFill.a;
    // the resting line (only when the top edge reaches into the screen) fades into the drop where one hangs from it
    if (u.base.x > 0.0) {
        float line = smoothstep(0.0, u.fx.z, shadowD) * (1.0 - smoothstep(u.base.x + u.wave.y + 2.0, u.base.x + u.wave.y + 6.0, q.y));
        col = mix(col, u.cLit.rgb, line);
        alpha = mix(alpha, 0.75, line);
    }
    float gAmt = clamp(ga, 0.0, 1.0);
    col = mix(col, u.cLit.rgb, gAmt);
    alpha = mix(alpha, 1.0, gAmt);

    // coloured light around the assistant: along its contour, fading out before the screen edge
    float rim = 0.0, halo = 0.0;
    vec3 rimCol = vec3(0.0);
    if (u.fx.x > 0.001 && aiD < 1e4) {
        float on = u.fx.x * smoothstep(2.0, max(u.fx.z * 1.4, 8.0), aiY) * smoothstep(2.0, 1.0, abs(aiD + F));
        float th = fract((q.x * 0.9 + q.y * 0.5) / 620.0 - u.fx.y) * 3.0;
        rimCol = th < 1.0 ? mix(u.cA.rgb, u.cB.rgb, th) : th < 2.0 ? mix(u.cB.rgb, u.cC.rgb, th - 1.0) : mix(u.cC.rgb, u.cA.rgb, th - 2.0);
        rim = on * exp(-pow(max(F, 0.0) / 2.2, 2.0));
        halo = on * 0.42 * exp(-max(-F, 0.0) / 9.0);
    }
    col = mix(col, rimCol, rim);
    alpha = mix(alpha, 1.0, rim);

    float a = cov * alpha;
    vec4 body = vec4(col * a, a);
    float sh = u.fx2.x * exp(-max(shadowD, 0.0) / 13.0) * (1.0 - cov);
    vec4 outc = body + vec4(0.0, 0.0, 0.0, sh * (1.0 - a));
    float ha = halo * (1.0 - cov);
    outc = vec4(rimCol * ha, ha) + outc * (1.0 - ha);
    fragColor = outc * u.fx.w * u.qt_Opacity;
}
