#version 440
// The split group: up to five rounded boxes joined by a smooth minimum, so a pill can stretch, form necks and pinch off into drops
// (and flow back together). One quad covering the window; shadow, tint, highlight and rim like the glass surface.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 b0; vec4 b1; vec4 b2; vec4 b3; vec4 b4;   // x, y, w, h in quad px; w <= 0: unused
    float k;          // blend size px (0 = separate shapes)
    float rad;        // corner radius px
    float attach;     // 1: hangs from the screen edge (flat top, meniscus)
    float fk;         // meniscus size px
    vec4 tint;
    vec4 rimColor;
    vec4 shadowColor;
    float glassAmt;
    float rimK;
    float outlineW;
    float margin;
    float cut;        // 1: b0 is a surface drawn by someone else; only what grows out of it is drawn
} u;
vec4 over(vec4 top, vec4 bot) { return top + bot * (1.0 - top.a); }
vec4 pm(vec4 c, float k) { return vec4(c.rgb * c.a * k, c.a * k); }
float sdSE(vec2 p, vec2 b, float rt, float rb) {
    float r = p.y < 0.0 ? rt : rb;
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    vec2 qp = max(q, vec2(0.0));
    float corner = r > 0.5 ? pow(pow(qp.x, 2.6) + pow(qp.y, 2.6), 1.0 / 2.6) : length(qp);
    return min(max(q.x, q.y), 0.0) + corner - r;
}
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / max(k, 1e-3); return min(a, b) - h * h * k * 0.25; }
float box(vec2 p, vec4 b) {
    if (b.z <= 0.5) return 1e5;
    vec2 hb = b.zw * 0.5;
    float rt = u.attach > 0.5 ? 0.0 : u.rad;
    return sdSE(p - b.xy - hb, hb, rt, u.rad);
}
float sdf(vec2 p) {
    float d = box(p, u.b0);
    d = smin(d, box(p, u.b1), u.k); d = smin(d, box(p, u.b2), u.k); d = smin(d, box(p, u.b3), u.k); d = smin(d, box(p, u.b4), u.k);
    if (u.attach > 0.5) {
        float x0 = 1e5, x1 = -1e5;
        vec4 bs[5] = vec4[5](u.b0, u.b1, u.b2, u.b3, u.b4);
        for (int i = 0; i < 5; i++) if (bs[i].z > 0.5) { x0 = min(x0, bs[i].x); x1 = max(x1, bs[i].x + bs[i].z); }
        float ex = u.fk * 0.9;
        vec2 hs = vec2((x1 - x0) * 0.5 + ex, 200.0);
        vec2 qq = abs(p - vec2((x0 + x1) * 0.5, -200.0)) - hs;
        float dp = length(max(qq, vec2(0.0))) + min(max(qq.x, qq.y), 0.0);
        d = smin(d, dp, u.fk);
    }
    return d;
}
void main() {
    vec2 p = qt_TexCoord0 * u.size;
    float d = sdf(p);
    float cov = clamp(0.5 - d, 0.0, 1.0);
    float ds = sdf(p - vec2(0.0, u.margin * 0.28));
    float sh = ds > 0.0 ? pow(1.0 - smoothstep(0.0, u.margin * 0.95, ds), 2.2) : 1.0;
    if (u.cut > 0.5) { float own = clamp(box(p, u.b0) + 0.5, 0.0, 1.0); cov *= own; sh *= own; }
    vec4 col = pm(u.shadowColor, sh * (1.0 - cov));
    col = over(pm(u.tint, cov), col);
    float depth = max(-d, 0.0);
    float hl = u.glassAmt * (0.08 * pow(1.0 - smoothstep(0.0, 140.0, p.y), 2.0) + 0.07 * exp(-depth / 7.0));
    col = over(vec4(vec3(hl), hl) * cov, col);
    float band = (1.0 - smoothstep(0.2, 1.7, depth)) * cov;
    col = over(pm(u.rimColor, band * min(u.rimK, 1.0) * 0.75), col);
    if (u.outlineW > 0.0) col = over(pm(u.rimColor, (1.0 - smoothstep(u.outlineW - 0.6, u.outlineW + 0.4, depth)) * cov), col);
    fragColor = col * u.qt_Opacity;
}
