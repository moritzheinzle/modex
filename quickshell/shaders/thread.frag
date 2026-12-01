#version 440
// The thread: 4 very fine filaments along a horizontal axis. One line when spread = 0, a slow braid when thinking.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // item px
    float t;        // light time (s)
    float readyLen; // px of the resting hairline
    float lenMin;   // breathing range while thinking
    float lenMax;
    float wide;     // 0 readyLen .. 1 breathing braid
    float spread;   // 0 one line .. 1 full braid
    float amp;      // braid amplitude px
    float energy;   // brightness 0..1.6
    float pluckT;   // 0..1 envelope, >= 1 off
    float pluckX;   // px
    float pluckA;   // px
    float bead;     // 0..1 along the line, < 0 off
    float sag;      // 0..1 slack
    float toneMix;
    vec4 tone;
    vec4 colA;
    vec4 colB;
    vec4 colC;
} u;

vec3 pal(float x) {
    float a = 6.2831853 * x;
    vec3 w = vec3(0.5 + 0.5 * cos(a), 0.5 + 0.5 * cos(a - 2.0943951), 0.5 + 0.5 * cos(a - 4.1887902));
    w = w * w;
    return (w.x * u.colA.rgb + w.y * u.colB.rgb + w.z * u.colC.rgb) / (w.x + w.y + w.z);
}

void main() {
    vec2 p = qt_TexCoord0 * u.size;
    float cy = floor(u.size.y * 0.5 + 0.5);
    float br = 0.5 + 0.34 * sin(u.t * 0.83) + 0.16 * sin(u.t * 1.37 + 1.3);
    float len = mix(u.readyLen, mix(u.lenMin, u.lenMax, br), u.wide);
    float x01 = p.x / max(len, 1.0);
    vec4 col = vec4(0.0);
    if (x01 >= -0.02 && x01 <= 1.02) {
        float xc = clamp(x01, 0.0, 1.0);
        float endF = smoothstep(0.0, 0.14, xc) * smoothstep(1.0, 0.86, xc);
        float taper = pow(max(sin(3.14159265 * xc), 0.0), 0.8);
        float dxp = abs(p.x - u.pluckX);
        float env = u.pluckT < 1.0 ? (1.0 - u.pluckT) * (1.0 - u.pluckT) : 0.0;
        float front = u.pluckT * 150.0;
        float wave = u.pluckA * env * sin(dxp * 0.2 - u.pluckT * 13.0) * exp(-dxp * 0.022) * smoothstep(front, front - 25.0, dxp);
        float slack = u.sag * u.amp * 0.55 * (1.0 - (2.0 * xc - 1.0) * (2.0 * xc - 1.0));
        float beadOn = (u.bead >= 0.0 && u.bead <= 1.0) ? sqrt(sin(3.14159265 * u.bead)) : 0.0;
        float bx = u.bead * len;
        for (int i = 0; i < 4; i++) {
            float fi = float(i);
            float th = 6.2831853 * 1.5 * xc - u.t * 0.9 + fi * 1.5707963;
            float th2 = 6.2831853 * 2.3 * xc + u.t * 0.55 + fi * 2.1;
            float y = u.spread * u.amp * taper * (0.72 * sin(th) + 0.28 * sin(th2)) + wave + slack;
            float depth = mix(1.0, 0.5 + 0.5 * cos(th), u.spread);
            float d = abs(p.y - (cy + y));
            float hw = mix(1.0, 0.62, u.spread);
            float line = 1.0 - smoothstep(hw - 0.3, hw + 0.4, d);
            float glow = exp(-d * d / 24.0) * 0.14 * (1.0 + 0.6 * u.spread);
            float bd = beadOn * exp(-((p.x - bx) * (p.x - bx)) / 160.0 - d * d / 30.0);
            vec3 c = pal(xc * 0.6 + u.spread * fi * 0.25 + u.t * 0.02);
            c = mix(c, u.tone.rgb, u.toneMix);
            c = mix(c, vec3(1.0), clamp(bd * 0.8, 0.0, 0.8));
            float a = clamp((line * 0.95 + glow + bd) * mix(1.0, 0.45 + 0.55 * depth, u.spread) * endF * u.energy, 0.0, 1.0);
            col = vec4(c * a, a) + col * (1.0 - a);
        }
    }
    fragColor = col * u.qt_Opacity;
}
