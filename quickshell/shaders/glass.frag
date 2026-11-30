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
} u;

float sdBox(vec2 p, vec2 b, vec4 rr) {
    float r = p.x < 0.0 ? (p.y < 0.0 ? rr.x : rr.w) : (p.y < 0.0 ? rr.y : rr.z);
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}
vec4 over(vec4 top, vec4 bot) { return top + bot * (1.0 - top.a); }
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
    col = pm(u.shadowColor, sh * (1.0 - cov));
    // body
    col = over(pm(u.tint, cov), col);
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
    col = over(pm(u.rimColor, band * min(rk, 1.0)), col);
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
