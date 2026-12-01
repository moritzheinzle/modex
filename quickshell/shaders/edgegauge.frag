#version 440
// An edge light: a thin rounded stroke of light just inside a screen edge, filled from the bottom, with a soft glow. No
// backing shape; only a very soft shadow of the same shape keeps it readable on light wallpapers. Nothing animates by itself.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;          // quad size px (the stroke plus room for the glow)
    float len;          // length of the stroke px
    float thick;        // thickness of the stroke px
    float inset;        // distance from the screen edge px
    float reach;        // where glow and shadow have faded to nothing, px
    float side;         // > 0.5: right screen edge
    float fill;         // 0..1
    vec4 accent;
    vec4 shadow;
} u;
// distance to a vertical capsule from y0 to y1 (end centres)
float capsule(vec2 p, float cx, float y0, float y1, float r) { return length(vec2(p.x - cx, p.y - clamp(p.y, y0, y1))) - r; }
vec4 over(vec4 top, vec4 bot) { return top + bot * (1.0 - top.a); }
vec4 pm(vec3 c, float a) { return vec4(c * a, a); }
void main() {
    vec2 q = qt_TexCoord0 * u.size;
    vec2 p = vec2(u.side > 0.5 ? u.size.x - q.x : q.x, q.y - 0.5 * u.size.y);
    float r = 0.5 * u.thick, cx = u.inset + r, hl = max(0.5 * u.len - r, 0.0);
    float d = capsule(p, cx, -hl, hl, r);
    float f = clamp(u.fill, 0.0, 1.0);
    float df = capsule(p, cx, hl - 2.0 * hl * f, hl, r);
    float lit = smoothstep(0.0, 0.02, f);
    float fadeT = 1.0 - smoothstep(0.35 * u.reach, u.reach, max(d, 0.0));
    float fadeF = 1.0 - smoothstep(0.35 * u.reach, u.reach, max(df, 0.0));

    vec4 col = pm(u.shadow.rgb, u.shadow.a * exp(-pow(max(d, 0.0) / (0.42 * u.reach), 2.0)) * fadeT);
    col = over(pm(u.accent.rgb, 0.22 * clamp(0.5 - d, 0.0, 1.0)), col);
    float glow = (0.30 * exp(-max(df, 0.0) / 3.0) + 0.14 * exp(-max(df, 0.0) / 9.0)) * fadeF * lit;
    col = over(pm(u.accent.rgb, glow * u.accent.a), col);
    col = over(pm(u.accent.rgb, clamp(0.5 - df, 0.0, 1.0) * lit * u.accent.a), col);
    fragColor = col * u.qt_Opacity;
}
