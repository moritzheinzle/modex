#version 440
// Assistant orb: soft orbiting colour blobs in a glass-like sphere with a halo.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float amp;      // 0 idle .. 1 thinking
    vec4 colA;
    vec4 colB;
    vec4 colC;
} u;
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0;
    float r = length(p);
    float t = u.time;
    float k = 0.55 + 0.45 * u.amp;
    vec2 b1 = 0.34 * k * vec2(cos(t * 1.0), sin(t * 1.3));
    vec2 b2 = 0.34 * k * vec2(cos(t * 1.7 + 2.1), sin(t * 0.9 + 1.0));
    vec2 b3 = 0.30 * k * vec2(cos(t * 1.2 + 4.0), sin(t * 1.9 + 3.0));
    float s = 0.10 + 0.05 * u.amp;
    float w1 = exp(-dot(p - b1, p - b1) / s);
    float w2 = exp(-dot(p - b2, p - b2) / s);
    float w3 = exp(-dot(p - b3, p - b3) / s);
    vec3 base = mix(u.colA.rgb, u.colB.rgb, 0.5 + 0.5 * sin(t * 0.7)) * 0.55;
    vec3 c = base + u.colA.rgb * w1 * 0.9 + u.colB.rgb * w2 * 0.9 + u.colC.rgb * w3 * 0.9;
    float disc = 1.0 - smoothstep(0.66, 0.74, r);
    float halo = exp(-max(r - 0.7, 0.0) * 5.0) * (1.0 - disc) * (0.35 + 0.35 * u.amp);
    float spec = smoothstep(0.30, 0.0, length(p - vec2(-0.26, -0.30))) * 0.45;
    float rim = smoothstep(0.52, 0.72, r) * disc * 0.35;
    vec3 rgb = c * disc + vec3(spec) * disc + vec3(rim);
    vec3 hc = mix(u.colA.rgb, u.colB.rgb, 0.5);
    float a = clamp(disc + halo, 0.0, 1.0);
    vec3 outc = rgb + hc * halo;
    fragColor = vec4(min(outc, vec3(1.0)) * a, a) * u.qt_Opacity;
}
