#version 440
// Vertical liquid-drop edge gauge pill attached to the left or right screen edge.
// Pure uniform-driven SDF (0 FPS at rest): C2 superellipse corners, C2 concave liquid
// meniscus fillets flaring into the screen edge, translucent body, inner rim, soft shadow,
// recessed track and glowing rounded level fill bar.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;         // animated pill width, height in px
    float margin;      // transparent margin (top, bottom, screen-facing side) in px
    float side;        // > 0.5: right screen edge, < 0.5: left screen edge
    float expand;      // 0..1 morph progress (0 resting, 1 expanded)
    float radius;      // outer corner radius in px
    float filletK;     // concave meniscus fillet size in px
    float fillFrac;    // 0..1 fill level
    float glassAmt;    // glass sheen strength
    float rimK;        // rim strength scale
    float outlineW;    // outline theme border width in px (0 = off)
    float press;       // 0..1 gel press response
    vec4 track;        // centerX (inward from edge), topY (from pill top), width, height in px
    vec4 tint;         // glass body colour
    vec4 rimColor;     // rim colour
    vec4 shadowColor;  // soft shadow colour
    vec4 accentColor;  // fill bar colour
    vec4 trackColor;   // recessed track colour
} u;

// Superellipse rounded rectangle for the pill body extending behind the screen edge (p.x <= 0).
float sdBody(vec2 p, float W, float bY, float r) {
    vec2 b = vec2((W + 100.0) * 0.5, bY);
    vec2 q0 = p - vec2((W - 100.0) * 0.5, 0.0);
    float rr = q0.x < 0.0 ? 0.0 : min(r, min(b.x, b.y));
    vec2 q = abs(q0) - b + rr;
    vec2 qp = max(q, vec2(0.0));
    float corner = (rr > 0.5 && (qp.x > 1e-4 || qp.y > 1e-4))
        ? pow(pow(max(qp.x, 0.0), 2.6) + pow(max(qp.y, 0.0), 2.6), 1.0 / 2.6)
        : length(qp);
    return min(max(q.x, q.y), 0.0) + corner - rr;
}

// Pill SDF unioned with a finite edge slab using C2 cubic smooth-min for concave liquid menisci.
float sdPill(vec2 p, float W, float bY, float r, float k) {
    float d = sdBody(p, W, bY, r);
    float fk = min(k, W);
    if (fk > 0.5) {
        vec2 wb = vec2(100.0, bY + fk);
        vec2 wq = abs(p - vec2(-100.0, 0.0)) - wb;
        float dp = length(max(wq, vec2(0.0))) + min(max(wq.x, wq.y), 0.0);
        float h = max(fk - abs(d - dp), 0.0) / fk;
        d = min(d, dp) - h * h * h * fk * (1.0 / 6.0);
    }
    return d;
}

float sdCapsule(vec2 p, vec2 b, float r) {
    float rr = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + rr;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - rr;
}

vec4 over(vec4 top, vec4 bot) { return top + bot * (1.0 - top.a); }
vec4 pm(vec4 c, float k) { return vec4(c.rgb * c.a * k, c.a * k); }

void main() {
    float W = max(u.size.x, 1.0);
    float H = max(u.size.y, 4.0);
    float bY = H * 0.5;
    vec2 isz = vec2(W + u.margin, H + 2.0 * u.margin);
    vec2 px = qt_TexCoord0 * isz;

    // p.x: inward distance from screen edge (0 at edge, W at outer face); p.y: centered vertically.
    float pIn = (u.side > 0.5) ? (isz.x - px.x) : px.x;
    vec2 p = vec2(pIn, px.y - isz.y * 0.5);

    float d = sdPill(p, W, bY, u.radius, u.filletK) - u.press * 1.1;
    float cov = clamp(0.5 - d, 0.0, 1.0);
    float depth = max(-d, 0.0);

    vec4 col = vec4(0.0);

    // Soft shadow on screen-facing side and beneath the drop, strictly outside the pill body.
    float shReach = max(min(u.margin * 0.36, 15.0), 4.0);
    vec2 shOff = vec2(u.margin * 0.06, u.margin * 0.09);
    float ds = sdPill(p - shOff, W, bY, u.radius, u.filletK);
    float sh = ds > 0.0 ? pow(1.0 - smoothstep(0.0, shReach, ds), 2.2) : 1.0;
    col = pm(u.shadowColor, sh * (1.0 - cov));

    // Translucent glass body.
    col = over(pm(u.tint, cov), col);

    // Vertical top sheen, outer-edge refraction highlight, and gel press lift.
    float uvX = clamp(p.x / W, 0.0, 1.0);
    float uvY = clamp((p.y + bY) / H, 0.0, 1.0);
    float edgeGlow = exp(-depth / 6.0);
    float hl = u.glassAmt * (0.08 * pow(1.0 - uvY, 2.0) + 0.055 * edgeGlow) + 0.04 * u.press;
    col = over(vec4(vec3(hl), hl) * cov, col);

    // Subtle rim highlight along the curved outer silhouette and concave menisci (omits screen edge).
    float band = (1.0 - smoothstep(0.2, 1.65, depth)) * cov;
    float scrX = (u.side > 0.5) ? (1.0 - uvX) : uvX;
    float rimFade = mix(1.0, 0.24, smoothstep(0.0, 0.95, clamp((scrX * 0.55 + uvY) / 1.55, 0.0, 1.0)));
    col = over(pm(u.rimColor, band * min(rimFade * u.rimK, 1.0)), col);

    if (u.glassAmt > 0.05) {
        float fres = pow(1.0 - smoothstep(0.0, 7.5, depth), 3.0) * cov * 0.14 * u.glassAmt;
        col = over(vec4(vec3(fres), fres), col);
    }
    if (u.outlineW > 0.0) {
        float ob = (1.0 - smoothstep(u.outlineW - 0.6, u.outlineW + 0.4, depth)) * cov;
        col = over(pm(u.rimColor, ob), col);
    }

    // Recessed vertical track and rounded bottom-up fill bar (crisp even in the 7 px resting tab).
    float tCX = u.track.x;
    float tTop = -bY + u.track.y;
    float tW = max(u.track.z, 1.5);
    float tH = max(u.track.w, 4.0);
    float tBot = tTop + tH;
    float trR = tW * 0.5;

    float dTrack = sdCapsule(p - vec2(tCX, tTop + tH * 0.5), vec2(trR, tH * 0.5), trR);
    float trackCov = clamp(0.5 - dTrack, 0.0, 1.0) * cov;
    col = over(pm(u.trackColor, trackCov), col);

    float frac = clamp(u.fillFrac, 0.0, 1.0);
    float fillVis = smoothstep(0.0, 0.015, frac);
    if (fillVis > 0.001) {
        float fH = max(tW, tH * frac);
        float dFill = sdCapsule(p - vec2(tCX, tBot - fH * 0.5), vec2(trR, fH * 0.5), trR);
        float fillCov = min(clamp(0.5 - dFill, 0.0, 1.0), trackCov) * fillVis;
        float glow = exp(-max(dFill, 0.0) / 3.4) * (0.20 + 0.06 * (1.0 - u.expand)) * cov * fillVis;
        col = over(vec4(u.accentColor.rgb * glow, glow * u.accentColor.a), col);
        col = over(pm(u.accentColor, fillCov), col);
    }

    fragColor = col * u.qt_Opacity;
}
