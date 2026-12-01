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
    vec4 bdRect;      // surface top-left in screen px (xy), screen size px (zw)
    vec4 txtCol;      // text colour (rgb) the contrast is enforced against
    float refr;       // lens displacement in px at the rim (0 = refraction off)
    float disp;       // chromatic dispersion 0..1
    float press;      // gel response 0..1
    float capMix;     // 0 wallpaper backdrop .. 1 captured windows backdrop
    float frost;      // extra milky veil 0..1
    float topClamp;   // never sample the backdrop above this screen y (resting island)
    float enforce;    // 1: raise tint so text keeps 4.5:1
    float rimPlain;   // 1: plain accent line instead of the colour gradient
    vec4 attach;      // x: top-left, y: top-right, z: bottom-left, w: bottom-right concave meniscus into edge/frame
    float filletK;    // meniscus blend size in px
    float cutTop;     // local y above which the frame already draws the surface (0 = off)
} u;
layout(binding = 1) uniform sampler2D backdrop;
layout(binding = 2) uniform sampler2D capture;

// Rounded box with superellipse corners (curvature continuous into the straight sides), plus a liquid meniscus that joins
// a corner lying on the screen edge or inner frame: a smooth union with the edge slab, tangent to the edge and to the side.
float sdBoxSE(vec2 p, vec2 b, vec4 rr) {
    float r = p.x < 0.0 ? (p.y < 0.0 ? rr.x : rr.w) : (p.y < 0.0 ? rr.y : rr.z);
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    vec2 qp = max(q, vec2(0.0));
    float corner = r > 0.5 ? pow(pow(qp.x, 2.6) + pow(qp.y, 2.6), 1.0 / 2.6) : length(qp);
    return min(max(q.x, q.y), 0.0) + corner - r;
}
float sdBox(vec2 p, vec2 b, vec4 rr) {
    float d = sdBoxSE(p, b, rr);
    float k = u.filletK;
    float ex = k * 0.9;
    if (u.attach.x + u.attach.y > 0.5) {
        float x0 = -b.x - u.attach.x * ex, x1 = b.x + u.attach.y * ex;
        vec2 hs = vec2((x1 - x0) * 0.5, 200.0);
        vec2 qq = abs(p - vec2((x0 + x1) * 0.5, -b.y + u.cutTop - 200.0)) - hs;
        float dp = length(max(qq, vec2(0.0))) + min(max(qq.x, qq.y), 0.0);
        float h = max(k - abs(d - dp), 0.0) / k;
        d = min(d, dp) - h * h * k * 0.25;
    }
    if (u.attach.z + u.attach.w > 0.5) {
        float x0 = -b.x - u.attach.z * ex, x1 = b.x + u.attach.w * ex;
        vec2 hs = vec2((x1 - x0) * 0.5, 200.0);
        vec2 qq = abs(p - vec2((x0 + x1) * 0.5, b.y + 200.0)) - hs;
        float dp = length(max(qq, vec2(0.0))) + min(max(qq.x, qq.y), 0.0);
        float h = max(k - abs(d - dp), 0.0) / k;
        d = min(d, dp) - h * h * k * 0.25;
    }
    return d;
}
vec4 over(vec4 top, vec4 bot) { return top + bot * (1.0 - top.a); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 bdAt(vec2 scr) {
    vec2 q = vec2(scr.x, max(scr.y, u.topClamp)) / max(u.bdRect.zw, vec2(1.0));
    q = clamp(q, vec2(0.002), vec2(0.998));
    return mix(texture(backdrop, q).rgb, texture(capture, q).rgb, u.capMix);
}
float lumLin(vec3 c) { vec3 l = c * c; return dot(l, vec3(0.2126, 0.7152, 0.0722)); }
vec4 pm(vec4 c, float k) { return vec4(c.rgb * c.a * k, c.a * k); }

void main() {
    vec2 isz = u.size + vec2(2.0 * u.margin);
    vec2 p = qt_TexCoord0 * isz - isz * 0.5;
    vec2 b = u.size * 0.5;
    float d = sdBox(p, b, u.radii) - u.press * 1.4;     // gel: the shape swells a little while pressed
    float cov = clamp(0.5 - d, 0.0, 1.0);
    vec2 uv = (p + b) / max(u.size, vec2(1.0));
    bool lens3d = u.refr > 0.01;
    vec2 scr = u.bdRect.xy + p + b;                       // this fragment in screen px

    // surface normal of the shape (points outwards)
    vec2 e = vec2(0.75, 0.0);
    vec2 nrm = normalize(vec2(sdBox(p + e.xy, b, u.radii) - sdBox(p - e.xy, b, u.radii),
                              sdBox(p + e.yx, b, u.radii) - sdBox(p - e.yx, b, u.radii)) + vec2(1e-5));
    float depth = max(-d, 0.0);

    // backdrop luminance estimate (stands in for the compositor blur) and content-lit shadow
    vec3 bgc = vec3(0.0);
    float bgl = 0.5;
    if (lens3d) {
        vec2 c0 = scr;
        bgc = (bdAt(c0) * 2.0 + bdAt(c0 + vec2(26.0, 0.0)) + bdAt(c0 - vec2(26.0, 0.0)) + bdAt(c0 + vec2(0.0, 26.0)) + bdAt(c0 - vec2(0.0, 26.0))) / 6.0;
        bgl = lumLin(bgc);
    }

    vec4 col = vec4(0.0);
    // shadow, only outside the body, offset downwards; lit by what is behind it
    float ds = sdBox(p - vec2(0.0, u.margin * 0.28), b, u.radii);
    float sh = ds > 0.0 ? pow(1.0 - smoothstep(0.0, u.margin * 0.95, ds), 2.2) : 1.0;
    if (u.hardShadow > 0.0) { float dh = sdBox(p - vec2(u.hardShadow), b, u.radii); sh = clamp(0.5 - dh, 0.0, 1.0); }
    vec4 shc = u.shadowColor;
    if (lens3d && u.hardShadow <= 0.0) {
        vec3 under = bdAt(scr + vec2(0.0, u.margin * 0.6));
        shc.rgb = mix(shc.rgb, under * 0.28, 0.55);
        shc.a *= mix(0.55, 1.35, clamp(lumLin(under) * 1.6, 0.0, 1.0));
    }
    col = pm(shc, sh * (1.0 - cov));

    // refracted backdrop: displaced along the normal, strongest in the outer 14 px, with dispersion
    if (lens3d) {
        float prof = 1.0 - smoothstep(0.0, 14.0, depth);
        prof = prof * prof;
        float k = u.refr * prof;
        float dd = u.disp * 0.5;
        vec3 rc;
        rc.r = bdAt(scr - nrm * k * (1.0 + dd)).r;
        rc.g = bdAt(scr - nrm * k).g;
        rc.b = bdAt(scr - nrm * k * (1.0 - dd)).b;
        // a little vibrancy on what shines through
        float gl = dot(rc, vec3(0.299, 0.587, 0.114));
        rc = clamp(mix(vec3(gl), rc, 1.18), 0.0, 1.0);
        float ra = clamp(prof * 0.92 + 0.10 * u.capMix, 0.0, 1.0) * cov;
        col = over(vec4(rc * ra, ra), col);
    }

    // body: the tint is only raised as far as needed to keep the text readable on this backdrop
    vec4 body = u.gradAmt > 0.0 ? mix(u.tint, u.tint2, clamp(uv.y, 0.0, 1.0) * u.gradAmt) : u.tint;
    if (lens3d && u.enforce > 0.5) {
        float lt = lumLin(u.txtCol.rgb), ltint = lumLin(body.rgb);
        float lo = body.a, hi = 1.0;
        float lm = mix(bgl, ltint, lo);
        float cr = (max(lm, lt) + 0.05) / (min(lm, lt) + 0.05);
        if (cr < 4.5) {
            for (int i = 0; i < 7; i++) {
                float mid = 0.5 * (lo + hi);
                float lq = mix(bgl, ltint, mid);
                float c2 = (max(lq, lt) + 0.05) / (min(lq, lt) + 0.05);
                if (c2 >= 4.5) hi = mid; else lo = mid;
            }
            body.a = hi;
        }
    }
    body.a = clamp(body.a + u.frost * 0.16, 0.0, 1.0);
    col = over(pm(body, cov), col);
    if (u.bevel > 0.0) {
        float l = p.x + b.x, r = b.x - p.x, t = p.y + b.y, bt = b.y - p.y;
        float m = min(min(l, r), min(t, bt));
        bool lightSide = (m == l) || (m == t);
        float bb = (1.0 - smoothstep(u.bevel - 0.5, u.bevel + 0.5, -d)) * cov;
        vec4 bc = lightSide ? vec4(1.0, 1.0, 1.0, 0.9) : vec4(0.0, 0.0, 0.0, 0.62);
        col = over(pm(bc, bb), col);
    }
    if (u.grain > 0.0 || u.frost > 0.0) { float n = (hash(floor(p)) - 0.5) * (0.07 * u.grain + 0.05 * u.frost); col.rgb += vec3(n) * col.a; }
    // inner top highlight and diagonal sheen
    float hl = u.glassAmt * (0.10 * pow(1.0 - uv.y, 2.0) + 0.05 * smoothstep(0.9, 0.0, uv.x * 0.7 + uv.y * 0.9));
    float edge = exp(-max(-d, 0.0) / 7.0);
    hl += u.glassAmt * 0.07 * edge + 0.05 * u.press;
    col = over(vec4(vec3(hl), hl) * cov, col);
    // pointer specular: a soft pool plus a highlight on the rim that faces the pointer
    vec2 pp = p + b - u.pointer;
    float g = exp(-dot(pp, pp) / (2.0 * 80.0 * 80.0)) * u.glow;
    col = over(vec4(vec3(0.16 * g), 0.16 * g) * u.glassAmt * cov, col);
    if (lens3d && u.glow > 0.001) {
        vec2 toP = normalize(u.pointer - (p + b) + vec2(1e-4));
        float facing = pow(max(dot(nrm, -toP), 0.0), 5.0);
        float rimB = (1.0 - smoothstep(0.0, 4.0, depth)) * cov;
        float sp = facing * rimB * g * 1.4;
        col = over(vec4(vec3(sp * 0.9), sp * 0.9), col);
    }
    // gradient rim: bright top-left fading to bottom-right
    float band = (1.0 - smoothstep(0.2, 1.7, -d)) * cov;
    float t = clamp((uv.x * 0.55 + uv.y) / 1.55, 0.0, 1.0);
    float rk = mix(1.0, 0.16, smoothstep(0.0, 0.95, t)) * (1.0 + 1.6 * g);
    col = over(pm(u.rimColor, band * min(rk * u.rimK, 1.0)), col);
    if (lens3d) {            // fresnel: the rim brightens where the glass turns away
        float fres = pow(1.0 - smoothstep(0.0, 9.0, depth), 3.0) * cov;
        float f = fres * 0.20 * u.glassAmt;
        col = over(vec4(vec3(f), f), col);
    }
    if (u.lens > 0.0 && !lens3d) {
        float lb = exp(-max(-d - 1.5, 0.0) / 2.6) * cov * step(1.5, -d);
        vec3 lc = mix(vec3(0.45, 0.8, 1.0), vec3(1.0, 0.5, 0.85), uv.x);
        col = over(vec4(lc * 0.16 * lb * u.lens, 0.16 * lb * u.lens), col);
    }
    if (u.outlineW > 0.0) {
        float ob = (1.0 - smoothstep(u.outlineW - 0.6, u.outlineW + 0.4, -d)) * cov;
        col = over(pm(u.rimColor, ob), col);
    }
    // colour rim of the assistant: 1.5 px core plus a soft glow, one smooth gradient along the exact perimeter
    // (arc length, not angle), so speed and width are even on the long sides and in the corners
    if (u.rimAmt > 0.001) {
        vec4 rr = min(u.radii, vec4(min(b.x, b.y)));
        float Lt = 2.0 * b.x - rr.x - rr.y, Lr = 2.0 * b.y - rr.y - rr.z, Lb = 2.0 * b.x - rr.z - rr.w, Ll = 2.0 * b.y - rr.w - rr.x;
        float hp = 1.5707963;
        float o1 = Lt, o2 = o1 + hp * rr.y, o3 = o2 + Lr, o4 = o3 + hp * rr.z, o5 = o4 + Lb, o6 = o5 + hp * rr.w, o7 = o6 + Ll;
        float per = max(o7 + hp * rr.x, 1.0);
        bool rt = p.x >= 0.0, bt = p.y >= 0.0;
        float r = rt ? (bt ? rr.z : rr.y) : (bt ? rr.w : rr.x);
        vec2 q = abs(p) - b + r;
        float s;
        if (q.x > 0.0 && q.y > 0.0) {
            if (rt && !bt) s = o1 + r * atan(q.x, q.y);
            else if (rt && bt) s = o3 + r * atan(q.y, q.x);
            else if (!rt && bt) s = o5 + r * atan(q.x, q.y);
            else s = o7 + r * atan(q.y, q.x);
        } else if (q.x > q.y) {
            if (rt) s = o2 + clamp(p.y + b.y - rr.y, 0.0, Lr);
            else s = o6 + clamp(b.y - rr.w - p.y, 0.0, Ll);
        } else {
            if (!bt) s = clamp(p.x + b.x - rr.x, 0.0, Lt);
            else s = o4 + clamp(b.x - rr.z - p.x, 0.0, Lb);
        }
        float tt = s / per + u.phase;
        float ang = 6.2831853 * tt;
        vec3 wv = vec3(0.5 + 0.5 * cos(ang), 0.5 + 0.5 * cos(ang - 2.0943951), 0.5 + 0.5 * cos(ang - 4.1887902));
        wv = wv * wv;
        vec3 rc = (wv.x * u.colA.rgb + wv.y * u.colB.rgb + wv.z * u.colC.rgb) / (wv.x + wv.y + wv.z);
        if (u.rimPlain > 0.5) rc = u.colA.rgb;
        float core = (1.0 - smoothstep(1.05, 1.65, -d)) * cov;
        float glowIn = u.rimPlain > 0.5 ? 0.0 : exp(-max(-d, 0.0) / 4.2) * cov * 0.22;
        float glowOut = (u.rimPlain > 0.5 || d <= 0.0) ? 0.0 : exp(-d / 5.0) * (1.0 - cov) * 0.26;
        float ra = clamp((core * 0.92 + glowIn + glowOut) * u.rimAmt, 0.0, 1.0);
        col = over(vec4(rc * ra, ra), col);
    }
    float clipY = 1.0;
    if (u.attach.x + u.attach.y > 0.5 || u.cutTop > 0.5)
        clipY *= smoothstep(-b.y + u.cutTop - 0.5, -b.y + u.cutTop + 0.5, p.y);
    if (u.attach.z + u.attach.w > 0.5)
        clipY *= 1.0 - smoothstep(b.y - 0.5, b.y + 0.5, p.y);
    fragColor = col * clipY * u.qt_Opacity;
}
