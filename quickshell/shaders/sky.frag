#version 440
// Animated weather sky: gradient, sun glow, noise clouds, rain, snow, fog and lightning in one pass.
// Everything is procedural; time is advanced by the QML side only while the widget is visible.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float radius;
    float time;
    float night;     // 0 day, 1 night
    float cloud;     // cloud cover 0..1
    float rain;      // 0..1
    float snow;      // 0..1
    float fog;       // 0..1
    float thunder;   // 0..1
    float sun;       // 0..1 sun (or moon) visibility
} u;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; } return s; }
float sdRound(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r; }

void main() {
    vec2 px = qt_TexCoord0 * u.size;
    vec2 uv = qt_TexCoord0;
    float asp = u.size.x / u.size.y;
    float d = sdRound(px - u.size * 0.5, u.size * 0.5, u.radius);
    float cov = clamp(0.5 - d, 0.0, 1.0);

    // sky gradient, greyer when overcast
    vec3 dayTop = vec3(0.16, 0.45, 0.86), dayBot = vec3(0.60, 0.80, 0.96);
    vec3 nightTop = vec3(0.04, 0.06, 0.18), nightBot = vec3(0.14, 0.16, 0.34);
    vec3 top = mix(dayTop, nightTop, u.night), bot = mix(dayBot, nightBot, u.night);
    float grey = clamp(u.cloud * 0.55 + u.rain * 0.4 + u.fog * 0.5 + u.thunder * 0.3, 0.0, 0.85);
    vec3 greyTop = mix(vec3(0.46, 0.52, 0.60), vec3(0.10, 0.12, 0.18), u.night);
    vec3 greyBot = mix(vec3(0.70, 0.74, 0.80), vec3(0.20, 0.22, 0.30), u.night);
    top = mix(top, greyTop * (1.0 - 0.35 * u.thunder), grey);
    bot = mix(bot, greyBot * (1.0 - 0.25 * u.thunder), grey);
    vec3 col = mix(top, bot, smoothstep(0.0, 1.0, uv.y));

    // sun or moon
    vec2 sp = vec2(0.78 * asp, 0.26);
    vec2 q = vec2(uv.x * asp, uv.y) - sp;
    float r = length(q);
    float disc = smoothstep(0.075, 0.068, r);
    float glow = exp(-r * 5.0) * 0.55 + exp(-r * 14.0) * 0.5;
    vec3 sunCol = mix(vec3(1.0, 0.93, 0.62), vec3(0.92, 0.94, 1.0), u.night);
    col += sunCol * glow * u.sun * (1.0 - 0.6 * grey);
    col = mix(col, sunCol, disc * u.sun);

    // stars at night
    if (u.night > 0.5 && u.cloud < 0.7) {
        vec2 sg = uv * vec2(asp, 1.0) * 40.0;
        vec2 sid = floor(sg), sf = fract(sg) - 0.5;
        vec2 soff = (vec2(hash(sid + 1.0), hash(sid + 2.0)) - 0.5) * 0.6;
        float st = step(0.965, hash(sid)) * smoothstep(0.11, 0.0, length(sf - soff)) * (0.55 + 0.45 * sin(u.time * 1.3 + hash(sid + 3.0) * 6.28));
        col += vec3(st) * (1.0 - u.cloud) * 0.8;
    }

    // clouds
    float spd = u.time * 0.018;
    vec2 cp = vec2(uv.x * asp * 2.2 - spd, uv.y * 3.4);
    float n = fbm(cp + vec2(0.0, 2.0));
    float thr = mix(0.78, 0.30, u.cloud);
    float cl = smoothstep(thr, thr + 0.22, n) * smoothstep(1.05, 0.15, uv.y + 0.18);
    vec3 cCol = mix(vec3(1.0), vec3(0.62, 0.66, 0.72), clamp(u.rain + u.thunder, 0.0, 1.0));
    cCol = mix(cCol, cCol * vec3(0.30, 0.34, 0.46), u.night);
    cCol *= 1.0 - 0.18 * smoothstep(0.35, 0.8, n);
    col = mix(col, cCol, cl * clamp(u.cloud * 1.1 + 0.05, 0.0, 1.0));

    // fog bands
    if (u.fog > 0.01) {
        float f = fbm(vec2(uv.x * asp * 1.4 + u.time * 0.012, uv.y * 7.0));
        col = mix(col, vec3(0.80, 0.83, 0.86) * (1.0 - 0.6 * u.night), clamp(u.fog * (0.35 + 0.6 * f), 0.0, 0.92));
    }

    // rain: slanted streaks in a few cells that fall with time
    if (u.rain > 0.01) {
        for (int k = 0; k < 2; k++) {
            float fk = float(k);
            vec2 rp = vec2(uv.x * asp + uv.y * 0.18, uv.y) * vec2(34.0 + 14.0 * fk, 6.0 + 2.0 * fk);
            rp.y += u.time * (5.0 + 2.0 * fk);
            vec2 id = floor(rp), fr = fract(rp);
            float h = hash(id + fk * 17.0);
            float on = step(1.0 - u.rain * 0.55, h);
            float streak = smoothstep(0.08, 0.0, abs(fr.x - 0.5)) * smoothstep(0.0, 0.35, fr.y) * smoothstep(1.0, 0.45, fr.y);
            col = mix(col, vec3(0.78, 0.86, 1.0), on * streak * 0.6);
        }
    }
    // snow: soft flakes drifting down
    if (u.snow > 0.01) {
        for (int k = 0; k < 3; k++) {
            float fk = float(k);
            vec2 sp2 = vec2(uv.x * asp, uv.y) * vec2(9.0 + 6.0 * fk, 5.0 + 3.0 * fk);
            sp2.y -= u.time * (0.35 + 0.18 * fk);
            sp2.x += sin(u.time * 0.4 + fk * 2.0 + floor(sp2.y) ) * 0.25;
            vec2 id = floor(sp2), fr = fract(sp2) - 0.5;
            float h = hash(id + fk * 5.0);
            vec2 off = vec2(hash(id + 7.0), hash(id + 9.0)) - 0.5;
            float fl = smoothstep(0.10 - 0.015 * fk, 0.0, length(fr - off * 0.5)) * step(1.0 - u.snow * 0.5, h);
            col = mix(col, vec3(1.0), fl * 0.9);
        }
    }
    // lightning: a short flash every few seconds plus a faint bolt
    if (u.thunder > 0.01) {
        float ph = fract(u.time * 0.17);
        float fl = smoothstep(0.0, 0.02, ph) * smoothstep(0.10, 0.02, ph) + 0.6 * smoothstep(0.16, 0.18, ph) * smoothstep(0.24, 0.18, ph);
        col += vec3(0.55, 0.6, 0.75) * fl * 0.55 * u.thunder;
        float bx = 0.34 * asp + sin(uv.y * 14.0) * 0.03 + (hash(vec2(floor(u.time * 0.17), 1.0)) - 0.5) * 0.4;
        float bolt = smoothstep(0.006, 0.0, abs(uv.x * asp - bx)) * smoothstep(0.1, 0.35, uv.y) * smoothstep(0.9, 0.5, uv.y);
        col += vec3(0.9, 0.92, 1.0) * bolt * fl * 1.2 * u.thunder;
    }
    col *= 1.0 - 0.18 * smoothstep(0.55, 1.0, uv.y) * u.night;
    fragColor = vec4(col, 1.0) * cov * u.qt_Opacity;
}
