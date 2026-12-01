#version 440
// The assistant's living glow: slow colour lobes drifting around a rounded rectangle and bleeding softly outward,
// with only a narrow wash inward so text stays clear. No rim line: the profile is smooth on both sides of the edge.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // of the panel
    float margin;   // quad extends this far beyond the panel
    float radius;
    float t;        // flow phase
    float level;    // 0..1 voice level
    float amt;      // overall strength
    float soft;     // 1 on light themes
} u;
float lobe(float a, float n, float sp, float ph) {
    return pow(0.5 + 0.5 * cos(a * n - u.t * sp + ph), 3.0);
}
void main() {
    vec2 full = u.size + 2.0 * u.margin;
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    vec2 h = 0.5 * u.size;
    float r = min(u.radius, min(h.x, h.y));
    vec2 q = abs(p) - h + r;
    float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
    float a = atan(p.y / max(h.y, 1.0), p.x / max(h.x, 1.0));   // runs once around, whatever the shape
    float w0 = lobe(a, 1.0, 1.00, 0.0), w1 = lobe(a, 2.0, -0.73, 2.1), w2 = lobe(a, 1.0, -1.31, 4.0), w3 = lobe(a, 3.0, 0.57, 1.0);
    vec3 c0 = vec3(0.22, 0.52, 1.00), c1 = vec3(0.68, 0.34, 1.00), c2 = vec3(1.00, 0.30, 0.60), c3 = vec3(0.20, 0.88, 0.95);
    float sum = w0 + w1 + w2 + w3 + 0.12;
    vec3 col = (c0 * (w0 + 0.03) + c1 * (w1 + 0.03) + c2 * (w2 + 0.03) + c3 * (w3 + 0.03)) / sum;
    float swell = clamp(0.35 + 0.45 * max(max(w0, w1), max(w2, w3)) + 0.2 * sin(a * 2.0 + u.t * 0.8), 0.0, 1.0);
    float reach = u.margin * (0.30 + 0.34 * swell + 0.34 * u.level);
    float inner = 5.0 + 7.0 * swell + 6.0 * u.level;
    float g;
    if (d > 0.0) g = exp(-pow(d / reach, 1.35)) * (1.0 - smoothstep(0.55 * u.margin, 0.96 * u.margin, d));
    else g = exp(-pow(-d / inner, 1.35)) * 0.85;
    float k = clamp(g * (0.62 + 0.62 * swell + 0.35 * u.level) * u.amt, 0.0, 0.95);
    col = mix(col, col * 0.86, u.soft);
    fragColor = vec4(col * k, k * 0.9) * u.qt_Opacity;
}
