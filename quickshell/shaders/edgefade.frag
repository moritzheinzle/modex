#version 440
// Soft fade of a layer's edges: feather in px for top, right, bottom, left.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 feather;   // top, right, bottom, left
} u;
layout(binding = 1) uniform sampler2D source;
void main() {
    vec2 p = qt_TexCoord0 * u.size;
    float a = 1.0;
    if (u.feather.x > 0.5) a *= smoothstep(0.0, u.feather.x, p.y);
    if (u.feather.z > 0.5) a *= smoothstep(0.0, u.feather.z, u.size.y - p.y);
    if (u.feather.y > 0.5) a *= smoothstep(0.0, u.feather.y, u.size.x - p.x);
    if (u.feather.w > 0.5) a *= smoothstep(0.0, u.feather.w, p.x);
    fragColor = texture(source, qt_TexCoord0) * a * u.qt_Opacity;
}
