#version 440
// Liquid glass body: rounded-rect SDF with soft shadow, tint, inner highlight, gradient rim,
// pointer specular and an optional moving colour rim. One quad; no per-frame CPU work.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;        // shape size in px
    float margin;     // transparent margin around the shape (shadow room)
    vec4 radii;       // tl, tr, br, bl
    vec4 tint;
    vec4 rimColor;
    vec4 shadowColor;
    vec2 pointer;     // pointer in shape px
    float glow;       // 0..1 pointer present
    float glassAmt;   // 0 solid .. 1 glass: scales highlight and specular
    float rimAmt;     // 0..1 colour rim strength
    float phase;      // colour rim phase
    vec4 colA;
    vec4 colB;
    vec4 colC;
    float grain;      // static paper grain
    float outlineW;   // >0: outline material stroke width in px
    float rimK;       // rim strength scale
    float lens;       // liquid: coloured inner edge refraction
    float bevel;      // retro raised border width in px
    float hardShadow; // retro hard offset shadow (px offset, 0 = soft shadow)
    float gradAmt;    // vertical tint -> tint2 gradient amount
    vec4 tint2;
} u;

float sdBox(vec2 p, vec2 b, vec4 rr) {
    float r = p.x < 0.0 ? (p.y < 0.0 ? rr.x : rr.w) : (p.y < 0.0 ? rr.y : rr.z);
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}
vec4 over(vec4 top, vec4 bot) { return top + bot * (1.0 - top.a); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec4 pm(vec4 c, float k) { return vec4(c.rgb * c.a * k, c.a * k); }

void main() {
    vec2 isz = u.size + vec2(2.0 * u.margin);
    vec2 p = qt_TexCoord0 * isz - isz * 0.5;
    vec2 b = u.size * 0.5;
    float d = sdBox(p, b, u.radii);
    float cov = clamp(0.5 - d, 0.0, 1.0);
    vec2 uv = (p + b) / max(u.size, vec2(1.0));

    vec4 col = vec4(0.0);
    // shadow, only outside the body, offset downwards
    float ds = sdBox(p - vec2(0.0, u.margin * 0.28), b, u.radii);
    float sh = ds > 0.0 ? pow(1.0 - smoothstep(0.0, u.margin * 0.95, ds), 2.2) : 1.0;
    if (u.hardShadow > 0.0) { float dh = sdBox(p - vec2(u.hardShadow), b, u.radii); sh = clamp(0.5 - dh, 0.0, 1.0); }
    col = pm(u.shadowColor, sh * (1.0 - cov));
    // body
    vec4 body = u.gradAmt > 0.0 ? mix(u.tint, u.tint2, clamp(uv.y, 0.0, 1.0) * u.gradAmt) : u.tint;
    col = over(pm(body, cov), col);
    if (u.bevel > 0.0) {
        float l = p.x + b.x, r = b.x - p.x, t = p.y + b.y, bt = b.y - p.y;
        float m = min(min(l, r), min(t, bt));
        bool lightSide = (m == l) || (m == t);
        float bb = (1.0 - smoothstep(u.bevel - 0.5, u.bevel + 0.5, -d)) * cov;
        vec4 bc = lightSide ? vec4(1.0, 1.0, 1.0, 0.9) : vec4(0.0, 0.0, 0.0, 0.62);
        col = over(pm(bc, bb), col);
    }
    if (u.grain > 0.0) { float n = (hash(floor(p)) - 0.5) * 0.07 * u.grain; col.rgb += vec3(n) * col.a; }
    // inner top highlight and diagonal sheen
    float hl = u.glassAmt * (0.10 * pow(1.0 - uv.y, 2.0) + 0.05 * smoothstep(0.9, 0.0, uv.x * 0.7 + uv.y * 0.9));
    float edge = exp(-max(-d, 0.0) / 7.0);
    hl += u.glassAmt * 0.07 * edge;
    col = over(vec4(vec3(hl), hl) * cov, col);
    // pointer specular
    vec2 pp = p + b - u.pointer;
    float g = exp(-dot(pp, pp) / (2.0 * 80.0 * 80.0)) * u.glow;
    col = over(vec4(vec3(0.16 * g), 0.16 * g) * u.glassAmt * cov, col);
    // gradient rim: bright top-left fading to bottom-right
    float band = (1.0 - smoothstep(0.2, 1.7, -d)) * cov;
    float t = clamp((uv.x * 0.55 + uv.y) / 1.55, 0.0, 1.0);
    float rk = mix(1.0, 0.16, smoothstep(0.0, 0.95, t)) * (1.0 + 1.6 * g);
    col = over(pm(u.rimColor, band * min(rk * u.rimK, 1.0)), col);
    if (u.lens > 0.0) {
        float lb = exp(-max(-d - 1.5, 0.0) / 2.6) * cov * step(1.5, -d);
        vec3 lc = mix(vec3(0.45, 0.8, 1.0), vec3(1.0, 0.5, 0.85), uv.x);
        col = over(vec4(lc * 0.16 * lb * u.lens, 0.16 * lb * u.lens), col);
    }
    if (u.outlineW > 0.0) {
        float ob = (1.0 - smoothstep(u.outlineW - 0.6, u.outlineW + 0.4, -d)) * cov;
        col = over(pm(u.rimColor, ob), col);
    }
    // moving colour rim while the assistant listens or thinks
    if (u.rimAmt > 0.001) {
        float a = atan(p.y, p.x);
        float w = 0.5 + 0.5 * sin(a * 2.0 + u.phase);
        float w2 = 0.5 + 0.5 * sin(a * 3.0 - u.phase * 1.3 + 1.7);
        vec4 c = mix(mix(u.colA, u.colB, w), u.colC, w2 * 0.6);
        float inner = (1.0 - smoothstep(0.3, 2.6, -d)) * cov;
        float outer = d > 0.0 ? exp(-d / 7.0) * (1.0 - cov) * 0.55 : 0.0;
        col = over(pm(c, (inner + outer) * u.rimAmt), col);
    }
    fragColor = col * u.qt_Opacity;
}
