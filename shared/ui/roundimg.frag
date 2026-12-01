#version 440
// A texture cropped to fill a rounded rectangle.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float radius;
    float aspect;   // image width / height
} u;
layout(binding = 1) uniform sampler2D source;
void main() {
    float box = u.size.x / max(u.size.y, 1.0);
    vec2 s = u.aspect > box ? vec2(box / u.aspect, 1.0) : vec2(1.0, u.aspect / box);
    vec2 uv = (qt_TexCoord0 - 0.5) * s + 0.5;
    vec2 p = (qt_TexCoord0 - 0.5) * u.size;
    float r = min(u.radius, 0.5 * min(u.size.x, u.size.y));
    vec2 q = abs(p) - 0.5 * u.size + r;
    float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
    fragColor = texture(source, uv) * clamp(0.5 - d, 0.0, 1.0) * u.qt_Opacity;
}
