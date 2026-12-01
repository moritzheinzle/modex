.pragma library
// accent plus two hue neighbours, as rgb triples 0..1 (same palette for the rim and the thread)
function toHsl(r, g, b) {
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn;
    let h = 0, s = 0;
    if (d > 1e-6) {
        s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
        if (mx === r) h = ((g - b) / d + (g < b ? 6 : 0)) / 6; else if (mx === g) h = ((b - r) / d + 2) / 6; else h = ((r - g) / d + 4) / 6;
    }
    return [h, s, l];
}
function hue2(p, q, t) { t = ((t % 1) + 1) % 1; if (t < 1 / 6) return p + (q - p) * 6 * t; if (t < 1 / 2) return q; if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6; return p; }
function fromHsl(h, s, l) {
    if (s < 1e-6) return [l, l, l];
    const q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q;
    return [hue2(p, q, h + 1 / 3), hue2(p, q, h), hue2(p, q, h - 1 / 3)];
}
function trio(r, g, b, light) {
    const a = toHsl(r, g, b);
    const s = Math.max(0.55, a[1]);
    const lo = light ? 0.36 : 0.6, hi = light ? 0.5 : 0.74;
    const l = Math.min(hi, Math.max(lo, a[2]));
    return [[r, g, b], fromHsl(a[0] + 0.09, s, l), fromHsl(a[0] - 0.09, s, l)];
}
