#version 440
// Inner screen frame: one continuous rounded aperture around all four edges of the output.
// Draws the frame body, subtle inner rim, soft inward shadow, material texture (glass/paper/bevel/outline),
// optional AI perimeter light, and smoothly parts the inner rim/shadow wherever an island or dock merges out.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 geom;        // W, H, topH, sideW
    float radius;     // inner viewport corner radius
    vec4 tint;        // frame surface colour
    vec4 tint2;       // optional vertical gradient colour (bevel)
    vec4 rimColor;
    vec4 shadowColor;
    float glassAmt;
    float rimK;
    float grain;
    float outlineW;
    float bevel;
    float gradAmt;
    float frost;
    float rimAmt;     // 0..1 AI light along the inner frame
    float phase;      // synced with Light.cycles
    float rimPlain;
    vec4 colA;
    vec4 colB;
    vec4 colC;
    vec4 spanL;       // left island merge: x0, x1, amt (0..1), bottomY
    vec4 spanC;       // centre island merge: x0, x1, amt (0..1), fillet
    vec4 spanR;       // right island merge: x0, x1, amt (0..1), bottomY
    vec4 spanB;       // bottom dock merge: x0, x1, amt (0..1), fillet
} u;

float sdBoxSE(vec2 p, vec2 b, float r) {
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    vec2 qp = max(q, vec2(0.0));
    float corner = r > 0.5 ? pow(pow(qp.x, 2.6) + pow(qp.y, 2.6), 1.0 / 2.6) : length(qp);
    return min(max(q.x, q.y), 0.0) + corner - r;
}

vec4 over(vec4 top, vec4 bot) { return top + bot * (1.0 - top.a); }
vec4 pm(vec4 c, float k) { return vec4(c.rgb * c.a * k, c.a * k); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float spanMask(float coord, float a, float b, float pad) {
    return smoothstep(a - pad, a + 1.5, coord) * (1.0 - smoothstep(b - 1.5, b + pad, coord));
}

void main() {
    float W = max(u.geom.x, 1.0);
    float H = max(u.geom.y, 1.0);
    float topH = u.geom.z;
    float sideW = u.geom.w;
    vec2 q = qt_TexCoord0 * vec2(W, H);

    vec2 center = vec2(W * 0.5, (topH + H - sideW) * 0.5);
    vec2 halfS = max(vec2(W * 0.5 - sideW, (H - topH - sideW) * 0.5), vec2(1.0));
    vec2 p = q - center;

    // d > 0 inside the frame, d < 0 inside the open desktop viewport
    float d = sdBoxSE(p, halfS, u.radius);

    // Fast discard well inside the transparent desktop viewport (beyond shadow/glow reach)
    if (d < -28.0) {
        fragColor = vec4(0.0);
        return;
    }

    float cov = clamp(d + 0.5, 0.0, 1.0);
    float depth = max(d, 0.0);
    float outD = max(-d, 0.0);

    // Compute merge suppression where islands/dock emerge out of the inner frame
    float sup = 0.0;
    float nearTop = 1.0 - smoothstep(8.0, 24.0, abs(q.y - topH));
    float nearBot = 1.0 - smoothstep(8.0, 24.0, abs(q.y - (H - sideW)));
    float nearLeft = 1.0 - smoothstep(8.0, 24.0, abs(q.x - sideW));
    float nearRight = 1.0 - smoothstep(8.0, 24.0, abs(q.x - (W - sideW)));

    if (u.spanC.z > 0.005) {
        float pad = max(u.spanC.w * 0.55, 8.0);
        sup = max(sup, spanMask(q.x, u.spanC.x, u.spanC.y, pad) * nearTop * u.spanC.z);
    }
    if (u.spanL.z > 0.005) {
        float pad = 16.0;
        float topM = spanMask(q.x, u.spanL.x - sideW, u.spanL.y, pad) * nearTop;
        float sideM = spanMask(q.y, topH - 4.0, u.spanL.w, pad) * nearLeft;
        sup = max(sup, max(topM, sideM) * u.spanL.z);
    }
    if (u.spanR.z > 0.005) {
        float pad = 16.0;
        float topM = spanMask(q.x, u.spanR.x, u.spanR.y + sideW, pad) * nearTop;
        float sideM = spanMask(q.y, topH - 4.0, u.spanR.w, pad) * nearRight;
        sup = max(sup, max(topM, sideM) * u.spanR.z);
    }
    if (u.spanB.z > 0.005) {
        float pad = max(u.spanB.w * 0.55, 8.0);
        sup = max(sup, spanMask(q.x, u.spanB.x, u.spanB.y, pad) * nearBot * u.spanB.z);
    }
    float edgeKeep = 1.0 - clamp(sup, 0.0, 1.0);

    vec4 col = vec4(0.0);

    // Soft inward shadow cast from the inner frame onto the desktop viewport
    float sh = (1.0 - cov) * pow(1.0 - smoothstep(0.0, 14.0, outD), 2.2) * 0.72 * edgeKeep;
    col = pm(u.shadowColor, sh);

    // Frame body
    float vGrad = clamp(q.y / max(topH, 1.0), 0.0, 1.0);
    vec4 body = u.gradAmt > 0.0 ? mix(u.tint, u.tint2, vGrad * u.gradAmt) : u.tint;
    body.a = clamp(body.a + u.frost * 0.16, 0.0, 1.0);
    col = over(pm(body, cov), col);

    // Material details (grain / frost / bevel / glass sheen)
    if (u.grain > 0.0 || u.frost > 0.0) {
        float n = (hash(floor(q)) - 0.5) * (0.07 * u.grain + 0.05 * u.frost);
        col.rgb += vec3(n) * col.a;
    }
    if (u.glassAmt > 0.01) {
        float topSheen = u.glassAmt * 0.07 * pow(1.0 - clamp(q.y / max(topH, 1.0), 0.0, 1.0), 2.0);
        float innerGlow = u.glassAmt * 0.06 * exp(-depth / 5.5) * edgeKeep;
        float hl = topSheen + innerGlow;
        col = over(vec4(vec3(hl), hl) * cov, col);
    }
    if (u.bevel > 0.0) {
        float bb = (1.0 - smoothstep(u.bevel - 0.5, u.bevel + 0.5, depth)) * cov * edgeKeep;
        bool lightSide = p.y > halfS.y - u.radius || p.x > halfS.x - u.radius;
        vec4 bc = lightSide ? vec4(1.0, 1.0, 1.0, 0.78) : vec4(0.0, 0.0, 0.0, 0.52);
        col = over(pm(bc, bb), col);
    }

    // Crisp inner rim along the rounded viewport edge
    float band = (1.0 - smoothstep(0.2, 1.6, depth)) * cov * edgeKeep;
    float rimFade = mix(0.85, 0.35, clamp((q.x / W * 0.4 + q.y / H * 0.6), 0.0, 1.0));
    col = over(pm(u.rimColor, band * min(rimFade * u.rimK, 1.0)), col);

    if (u.outlineW > 0.0) {
        float ob = (1.0 - smoothstep(u.outlineW - 0.6, u.outlineW + 0.4, depth)) * cov * edgeKeep;
        col = over(pm(u.rimColor, ob), col);
    }

    // AI light flowing around the inner frame perimeter (exact arc length)
    if (u.rimAmt > 0.001) {
        float r = min(u.radius, min(halfS.x, halfS.y));
        float Lt = 2.0 * (halfS.x - r), Lr = 2.0 * (halfS.y - r);
        float hp = 1.5707963;
        float ar = hp * r;
        float o1 = Lt, o2 = o1 + ar, o3 = o2 + Lr, o4 = o3 + ar, o5 = o4 + Lt, o6 = o5 + ar, o7 = o6 + Lr;
        float per = max(o7 + ar, 1.0);
        bool rt = p.x >= 0.0, bt = p.y >= 0.0;
        vec2 qp = abs(p) - halfS + r;
        float s;
        if (qp.x > 0.0 && qp.y > 0.0) {
            if (rt && !bt) s = o1 + r * atan(qp.x, qp.y);
            else if (rt && bt) s = o3 + r * atan(qp.y, qp.x);
            else if (!rt && bt) s = o5 + r * atan(qp.x, qp.y);
            else s = o7 + r * atan(qp.y, qp.x);
        } else if (qp.x > qp.y) {
            s = rt ? (o2 + clamp(p.y + halfS.y - r, 0.0, Lr)) : (o6 + clamp(halfS.y - r - p.y, 0.0, Lr));
        } else {
            s = !bt ? clamp(p.x + halfS.x - r, 0.0, Lt) : (o4 + clamp(halfS.x - r - p.x, 0.0, Lt));
        }
        float tt = s / per + u.phase;
        float ang = 6.2831853 * tt;
        vec3 wv = vec3(0.5 + 0.5 * cos(ang), 0.5 + 0.5 * cos(ang - 2.0943951), 0.5 + 0.5 * cos(ang - 4.1887902));
        wv = wv * wv;
        vec3 rc = (wv.x * u.colA.rgb + wv.y * u.colB.rgb + wv.z * u.colC.rgb) / (wv.x + wv.y + wv.z);
        if (u.rimPlain > 0.5) rc = u.colA.rgb;
        float core = (1.0 - smoothstep(0.9, 1.8, depth)) * cov * edgeKeep;
        float glowIn = u.rimPlain > 0.5 ? 0.0 : exp(-depth / 4.0) * cov * 0.24 * edgeKeep;
        float glowOut = u.rimPlain > 0.5 ? 0.0 : exp(-outD / 6.5) * (1.0 - cov) * 0.28 * edgeKeep;
        float ra = clamp((core * 0.85 + glowIn + glowOut) * u.rimAmt, 0.0, 1.0);
        col = over(vec4(rc * ra, ra), col);
    }

    fragColor = col * u.qt_Opacity;
}
