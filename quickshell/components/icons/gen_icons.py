#!/usr/bin/env python3
"""Generates IconData.js: original line icons on a 24x24 grid (stroke 1.75, round caps/joins).

Each icon is a list of path strings. Prefix: "~" fills in the filled variant, "!" is always filled,
"?" is drawn dim (inactive part). Keylines (ink incl. stroke): circle 20, square 18, wide 20x16, tall 16x20.
After building, every icon is rendered with rsvg-convert, its ink bounding box is measured and the
offset that centres it on (12,12) (or on a given optical target) is stored in OFF. Run: python3 gen_icons.py
"""
import json, math, os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SW = 1.75

def f(v): return ("%.2f" % v).rstrip("0").rstrip(".")
def circ(cx, cy, r): return "M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0z" % (f(cx - r), f(cy), f(r), f(r), f(2 * r), f(r), f(r), f(-2 * r))
def rr(x, y, w, h, r): return "M%s %sh%sa%s %s 0 0 1 %s %sv%sa%s %s 0 0 1 %s %sh%sa%s %s 0 0 1 %s %sv%sa%s %s 0 0 1 %s %sz" % (
    f(x + r), f(y), f(w - 2 * r), f(r), f(r), f(r), f(r), f(h - 2 * r), f(r), f(r), f(-r), f(r), f(-(w - 2 * r)), f(r), f(r), f(-r), f(-r), f(-(h - 2 * r)), f(r), f(r), f(r), f(-r))
def poly(pts, close=True): return "M" + "L".join("%s %s" % (f(x), f(y)) for x, y in pts) + ("z" if close else "")
def dot(cx, cy, r=1.15): return "!" + circ(cx, cy, r)
def pt(cx, cy, r, deg): a = math.radians(deg); return cx + r * math.cos(a), cy + r * math.sin(a)
def arc(cx, cy, r, a0, a1):
    x0, y0 = pt(cx, cy, r, a0); x1, y1 = pt(cx, cy, r, a1)
    return "M%s %sA%s %s 0 %d 1 %s %s" % (f(x0), f(y0), f(r), f(r), 1 if (a1 - a0) % 360 > 180 else 0, f(x1), f(y1))

def cloud(dy=0, s=1.0):
    # cloud outline; dy shifts, s scales around its centre
    def p(x, y): return (12 + (x - 12) * s, 12 + (y - 12) * s + dy)
    a = p(7.5, 18.5); b = p(17, 18.5); c = p(5.8, 12.4)
    r1 = 3.2 * s; r2 = 4 * s
    return "M%s %sH%sa%s %s 0 0 0 %s %sA%s %s 0 0 0 %s %sa%s %s 0 0 0 %s %sz" % (
        f(a[0]), f(a[1]), f(b[0]), f(r2), f(r2), f(0.7 * s), f(-7.95 * s), f(6.2 * s), f(6.2 * s), f(c[0] + 0.1), f(c[1]), f(r1), f(r1), f(1.6 * s), f(6.1 * s))

def gear():
    pts = []
    n = 8
    for i in range(n):
        c = i * 360 / n - 90
        for da, r in ((-13, 6.9), (-8, 9.0), (8, 9.0), (13, 6.9)):
            pts.append(pt(12, 12, r, c + da))
    return "~" + poly(pts), circ(12, 12, 2.9)

def sun(cx=12, cy=12, r0=3.7, r1=6.9, r2=9.1, n=8, only=None):
    out = [circ(cx, cy, r0)]
    for i in range(n):
        a = i * 360 / n - 90
        x0, y0 = pt(cx, cy, r1, a); x1, y1 = pt(cx, cy, r2, a)
        out.append("M%s %sL%s %s" % (f(x0), f(y0), f(x1), f(y1)))
    return out

I = {}
# ---- marks and arrows
I["close"] = ["M6.2 6.2L17.8 17.8M17.8 6.2L6.2 17.8"]
I["plus"] = ["M12 5.5V18.5M5.5 12H18.5"]
I["minus"] = ["M5.5 12H18.5"]
I["check"] = ["M5 12.25l4.5 4.5L19 7.25"]
I["chevron-right"] = ["M9 5.5L15.5 12L9 18.5"]
I["chevron-left"] = ["M15 5.5L8.5 12L15 18.5"]
I["chevron-down"] = ["M5.5 9L12 15.5L18.5 9"]
I["chevron-up"] = ["M5.5 15L12 8.5L18.5 15"]
I["arrow-up"] = ["M12 19.5V4.5M6 10.5L12 4.5L18 10.5"]
I["arrow-down"] = ["M12 4.5V19.5M6 13.5L12 19.5L18 13.5"]
I["expand"] = ["M14 4H20V10M10 20H4V14M20 4L13.5 10.5M4 20L10.5 13.5"]
I["collapse"] = ["M20 10H14V4M4 14H10V20M14 10L20.5 3.5M10 14L3.5 20.5"]
I["more"] = [dot(5.5, 12, 1.35), dot(12, 12, 1.35), dot(18.5, 12, 1.35)]
I["drag"] = [dot(9, 6, 1.3), dot(15, 6, 1.3), dot(9, 12, 1.3), dot(15, 12, 1.3), dot(9, 18, 1.3), dot(15, 18, 1.3)]
I["menu"] = ["M4 6.5H20M4 12H20M4 17.5H20"]
I["dot"] = [dot(12, 12, 2.6)]
I["circle"] = [circ(12, 12, 9.1)]
I["circle-fill"] = ["!" + circ(12, 12, 4)]
I["square"] = ["~" + rr(3.9, 3.9, 16.2, 16.2, 4)]
I["info"] = [circ(12, 12, 9.1), "M12 11V16.5", dot(12, 7.8, 1.2)]
I["check-circle"] = ["~" + circ(12, 12, 9.1), "M7.8 12.3l2.9 2.9L16.4 9.2"]
I["close-circle"] = ["~" + circ(12, 12, 9.1), "M9 9L15 15M15 9L9 15"]
I["warning"] = ["~M12 3.9L21.1 19.6H2.9Z", "M12 10V14.2", dot(12, 16.9, 1.1)]
# ---- media
I["play"] = ["~M7.4 5.4L17.6 12L7.4 18.6z"]
I["pause"] = ["~" + rr(6.6, 5, 3.6, 14, 1.2), "~" + rr(13.8, 5, 3.6, 14, 1.2)]
I["stop"] = ["~" + rr(6, 6, 12, 12, 2.6)]
I["next"] = ["~M5.4 5.6L14.4 12L5.4 18.4z", "M18.4 5.5V18.5"]
I["previous"] = ["~M18.6 5.6L9.6 12L18.6 18.4z", "M5.6 5.5V18.5"]
I["music"] = ["M9.5 17.5V6.2L19 4V15.5", "~" + circ(7, 17.5, 2.5), "~" + circ(16.5, 15.5, 2.5)]
I["retry"] = ["M20 12a8 8 0 1 1-2.35-5.65L20.5 9", "M20.5 4V9H15.5"]
I["refresh"] = I["retry"]
I["send"] = ["~M20.5 3.5L3.5 10.5L10.5 13.5L13.5 20.5z", "M10.5 13.5L20.5 3.5"]
I["sparkle"] = ["~M12 3C12.8 8.5 15.5 11.2 21 12C15.5 12.8 12.8 15.5 12 21C11.2 15.5 8.5 12.8 3 12C8.5 11.2 11.2 8.5 12 3z"]
I["search"] = [circ(10.5, 10.5, 6.6), "M15.2 15.2L20.2 20.2"]
I["settings"] = list(gear())
I["sliders"] = ["M4 7H20M4 17H20", "~" + circ(9, 7, 2.5), "~" + circ(15, 17, 2.5)]
I["edit"] = ["~M4.5 19.5L5.4 15.4L16.2 4.6a2.1 2.1 0 0 1 3 3L8.4 18.4z", "M14.4 6.4L17.6 9.6"]
I["trash"] = ["M4.5 7H19.5M9.5 7V4.5H14.5V7", "~M6.5 7L7.5 19.5H16.5L17.5 7", "M10.5 11V16M13.5 11V16"]
I["copy"] = ["~" + rr(8.5, 8.5, 12, 12, 2.6), "M15.5 8.5V6.1A2.6 2.6 0 0 0 12.9 3.5H6.1A2.6 2.6 0 0 0 3.5 6.1V12.9A2.6 2.6 0 0 0 6.1 15.5H8.5"]
I["pin"] = ["~M9 3.8H15L14.3 9.2L18 13.2H6L9.7 9.2z", "M12 13.2V20.5"]
I["link"] = ["M10 14a3.6 3.6 0 0 0 5.1 0l3.2-3.2a3.6 3.6 0 0 0-5.1-5.1L12 6.9", "M14 10a3.6 3.6 0 0 0-5.1 0L5.7 13.2a3.6 3.6 0 0 0 5.1 5.1L12 17.1"]
I["lock"] = ["~" + rr(5.1, 10.5, 13.8, 10, 2.6), "M8 10.5V7.6a4 4 0 0 1 8 0V10.5"]
I["power"] = ["M12 3.5V11.5", "M7 6.9a7.9 7.9 0 1 0 10 0"]
# ---- files and objects
I["file"] = ["~M6.5 3.9H13.5L19.1 9.5V19.5A1.6 1.6 0 0 1 17.5 21.1H6.5A1.6 1.6 0 0 1 4.9 19.5V5.5A1.6 1.6 0 0 1 6.5 3.9z", "M13.5 4V9.5H19"]
I["folder"] = ["~M3.9 7.4A2.3 2.3 0 0 1 6.2 5.1H9.8L12 7.7H17.8A2.3 2.3 0 0 1 20.1 10V16.6A2.3 2.3 0 0 1 17.8 18.9H6.2A2.3 2.3 0 0 1 3.9 16.6z"]
I["image"] = ["~" + rr(3.9, 3.9, 16.2, 16.2, 3.4), dot(9, 9, 1.5), "M4.5 16.2L9.4 11.6L13.6 15.6L16.2 13.4L19.5 16.4"]
I["video"] = ["~" + rr(3.4, 6, 12.6, 12, 2.8), "M16 10.4L20.4 7.6V16.4L16 13.6"]
I["audio"] = ["M5 10V14M8.5 7V17M12 4.5V19.5M15.5 8.5V15.5M19 10.5V13.5"]
I["archive"] = ["~" + rr(3.9, 4.6, 16.2, 4.4, 1.6), "M5.4 9V17.4A2 2 0 0 0 7.4 19.4H16.6A2 2 0 0 0 18.6 17.4V9", "M10 13H14"]
I["document"] = ["~M6.5 3.9H17.5A1.6 1.6 0 0 1 19.1 5.5V18.5A1.6 1.6 0 0 1 17.5 20.1H6.5A1.6 1.6 0 0 1 4.9 18.5V5.5A1.6 1.6 0 0 1 6.5 3.9z", "M8.5 9H15.5M8.5 12.5H15.5M8.5 16H12.5"]
I["tray"] = ["M3.9 13.5H8.2L9.6 16H14.4L15.8 13.5H20.1", "M5.9 5.2H18.1L20.1 13.5V17.6A2 2 0 0 1 18.1 19.6H5.9A2 2 0 0 1 3.9 17.6V13.5z"]
I["clipboard"] = ["~" + rr(5.1, 4.6, 13.8, 16, 2.6), "M9 4.6V3.6H15V4.6"]
I["paperclip"] = ["M19 11.2L11.5 18.7a4.2 4.2 0 0 1-6-6L13.4 4.8a2.8 2.8 0 0 1 4 4L9.6 16.6a1.4 1.4 0 0 1-2-2L14.5 7.7"]
I["calculator"] = ["~" + rr(5.1, 3.1, 13.8, 17.8, 2.6), "M8.6 7.4H15.4V9.6H8.6z", dot(9, 13.3, 1.05), dot(12, 13.3, 1.05), dot(15, 13.3, 1.05), dot(9, 17, 1.05), dot(12, 17, 1.05), dot(15, 17, 1.05)]
I["calendar"] = ["~" + rr(3.9, 5.1, 16.2, 15, 3.2), "M3.9 10H20.1", "M8 3.3V6.9M16 3.3V6.9"]
I["clock"] = [circ(12, 12, 9.1), "M12 7V12L15.4 14.1"]
I["timer"] = [circ(12, 13.4, 7.6), "M12 13.4V9.4", "M9.4 3.4H14.6", "M12 3.4V5.8", "M18.4 6.6L19.6 5.4"]
I["hourglass"] = ["M5.8 3.6H18.2M5.8 20.4H18.2", "M7.4 3.6V6.6C7.4 8.2 8.1 9.7 9.3 10.7L12 12L9.3 13.3C8.1 14.3 7.4 15.8 7.4 17.4V20.4", "M16.6 3.6V6.6C16.6 8.2 15.9 9.7 14.7 10.7L12 12L14.7 13.3C15.9 14.3 16.6 15.8 16.6 17.4V20.4"]
I["bell"] = ["~M5.6 17.6L6.8 16V11A5.2 5.2 0 0 1 17.2 11V16L18.4 17.6z", "M10 20.4a2.2 2.2 0 0 0 4 0", "M12 4.4V5.8"]
I["bell-off"] = ["~M5.6 17.6L6.8 16V11A5.2 5.2 0 0 1 17.2 11V16L18.4 17.6z", "M10 20.4a2.2 2.2 0 0 0 4 0", "M4 4L20 20"]
I["coffee"] = ["~M4.9 9.4H16.1V15A4.6 4.6 0 0 1 11.5 19.6H9.5A4.6 4.6 0 0 1 4.9 15z", "M16.1 10.8H17.4a2.6 2.6 0 0 1 0 5.2H16", "M8.2 3.8V6.2M12.8 3.8V6.2", "M5.2 21.4H15.8"]
I["lightbulb"] = ["~M9 17.5V16.4C9 15.2 8 14.4 7.2 13.2A5.6 5.6 0 1 1 16.8 13.2C16 14.4 15 15.2 15 16.4V17.5z", "M9.6 20.3H14.4"]
I["grid"] = ["~" + rr(3.9, 3.9, 7, 7, 2), "~" + rr(13.1, 3.9, 7, 7, 2), "~" + rr(3.9, 13.1, 7, 7, 2), "~" + rr(13.1, 13.1, 7, 7, 2)]
I["app"] = I["grid"]
I["window"] = ["~" + rr(3, 4.6, 18, 14.8, 3), "M3 9.4H21", dot(6.4, 7, 0.9), dot(9.2, 7, 0.9)]
I["workspace"] = ["~" + rr(3.4, 4.6, 7.6, 14.8, 2.4), "~" + rr(13, 4.6, 7.6, 6.4, 2.4), "~" + rr(13, 13, 7.6, 6.4, 2.4)]
I["display"] = ["~" + rr(3, 4.4, 18, 12.2, 2.6), "M12 16.6V20M8.4 20H15.6"]
I["camera"] = ["~M3.4 9.2A2.6 2.6 0 0 1 6 6.6H7.6L9 4.4H15L16.4 6.6H18A2.6 2.6 0 0 1 20.6 9.2V16.6A2.6 2.6 0 0 1 18 19.2H6A2.6 2.6 0 0 1 3.4 16.6z", circ(12, 12.9, 3.5)]
I["palette"] = ["~M12 3.5C7 3.5 3.5 7.1 3.5 11.7C3.5 16.6 7.6 20.5 12.3 20.5C13.7 20.5 14.2 19.6 14.2 18.8C14.2 17.5 13.2 17.2 13.2 16C13.2 15 14 14.4 15 14.4H17.2C19.1 14.4 20.5 13 20.5 11.1C20.5 6.9 16.8 3.5 12 3.5z", dot(7.8, 11.4, 1.1), dot(10.6, 7.6, 1.1), dot(15.2, 7.9, 1.1)]
I["brush"] = I["palette"]
I["plug"] = ["M8.5 3.5V8M15.5 3.5V8", "~M5.8 8H18.2V11.5A6.2 6.2 0 0 1 12 17.7A6.2 6.2 0 0 1 5.8 11.5z", "M12 17.7V20.5"]
# ---- system
I["cpu"] = ["~" + rr(6.6, 6.6, 10.8, 10.8, 2.2), "M10 3.5V6.6M14 3.5V6.6M10 17.4V20.5M14 17.4V20.5M3.5 10H6.6M3.5 14H6.6M17.4 10H20.5M17.4 14H20.5"]
I["ram"] = ["~" + rr(2.9, 7, 18.2, 9.6, 2), "M6.8 16.6V19.6M10.9 16.6V19.6M13.1 16.6V19.6M17.2 16.6V19.6", "M7 10.6V13M11.2 10.6V13M15.4 10.6V13"]
I["disk"] = ["~" + rr(3, 13.2, 18, 6.8, 2.6), "M5.2 13.2L7.6 5.6H16.4L18.8 13.2", dot(7.6, 16.6, 1.0), "M11.5 16.6H17"]
I["temp"] = ["~M10 14.2V5.4A2 2 0 0 1 14 5.4V14.2A4 4 0 1 1 10 14.2z", "M12 9.5V16.5"]
I["bolt"] = ["~M13.2 3L5.6 13.4H11L10.6 21L18.4 10.4H13z"]
I["bluetooth"] = ["M6.6 7.6L17.4 16.4L12 21V3L17.4 7.6L6.6 16.4"]
I["ethernet"] = ["~" + rr(9, 3.5, 6, 5, 1.4), "~" + rr(3.5, 15.5, 6, 5, 1.4), "~" + rr(14.5, 15.5, 6, 5, 1.4), "M12 8.5V12M6.5 15.5V12H17.5V15.5"]
I["mic"] = ["~" + rr(8.9, 3.3, 6.2, 11.4, 3.1), "M5.6 11A6.4 6.4 0 0 0 18.4 11", "M12 17.4V20.7M8.6 20.7H15.4"]
I["mic-off"] = ["~" + rr(8.9, 3.3, 6.2, 11.4, 3.1), "M5.6 11A6.4 6.4 0 0 0 18.4 11", "M12 17.4V20.7M8.6 20.7H15.4", "M4 4L20 20"]
I["sun"] = sun()
I["moon"] = ["~M20.2 14.2A8.6 8.6 0 1 1 9.8 3.8A6.9 6.9 0 0 0 20.2 14.2z"]
I["contrast"] = [circ(12, 12, 9.1), "!M12 2.9A9.1 9.1 0 0 0 12 21.1z"]
I["drop"] = ["~M12 3.6C12 3.6 5.6 10.2 5.6 14.6A6.4 6.4 0 0 0 18.4 14.6C18.4 10.2 12 3.6 12 3.6z"]
I["wind"] = ["M3.5 9.5H13.5A2.5 2.5 0 1 0 11 7", "M3.5 14.5H17.5A2.5 2.5 0 1 1 15 17", "M3.5 12H8"]
I["gauge"] = ["M3.6 17A8.5 8.5 0 1 1 20.4 17", "M12 14.4L15.8 9.8", dot(12, 14.6, 1.2)]
I["leaf"] = ["~M5.6 18.4C5 11.4 10 5.6 19.4 4.6C19.4 13.4 15 19 8 18.8z", "M5.2 20.4L12 13"]
I["balance"] = I["gauge"]
# ---- weather (cloud shapes share one outline, scaled and lifted when combined)
I["cloud"] = ["~" + cloud()]
I["cloud-sun"] = ["~" + cloud(3.2, 0.78), "M8 11.6A4.4 4.4 0 1 1 15.4 8", "M12 2.6V3.6M4.9 5.5L5.6 6.2M19.1 5.5L18.4 6.2M2.9 11.3H3.9"]
I["fog"] = ["~" + cloud(-2.8, 0.82), "M4.5 18.2H19.5M7.5 21.2H16.5"]
I["rain"] = ["~" + cloud(-2.2, 0.82), "M8 16.8L6.9 20M12.4 16.8L11.3 20M16.8 16.8L15.7 20"]
I["snow"] = ["~" + cloud(-2.2, 0.82), dot(8, 17.6, 1.05), dot(12.2, 20, 1.05), dot(16.4, 17.6, 1.05)]
I["storm"] = ["~" + cloud(-2.2, 0.82), "M12.6 15.2L10.2 18.8H13.6L11.8 21.6"]
I["thermometer"] = I["temp"]

# overrides for optical centring: name -> (target cx, cy). default (12,12)
TARGET = {"play": (12.5, 12), "next": (12.1, 12), "previous": (11.9, 12), "bolt": (12, 12), "sparkle": (12, 12)}

def svg(paths, extra=""):
    body = ""
    for p in paths:
        flag = p[0] if p[0] in "~!?" else ""
        d = p[1:] if flag else p
        fill = "black" if flag == "!" else "none"
        op = ' opacity=".3"' if flag == "?" else ""
        stroke = "" if flag == "!" else ' stroke="black" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"' % SW
        body += '<path d="%s" fill="%s"%s%s/>' % (d, fill, stroke, op)
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="192" height="192">%s%s</svg>' % (body, extra)

def measure(paths):
    import numpy as np
    from PIL import Image
    import io
    png = subprocess.run(["rsvg-convert", "-w", "192", "-h", "192"], input=svg(paths).encode(), capture_output=True, check=True).stdout
    a = np.array(Image.open(io.BytesIO(png)).convert("RGBA"))[:, :, 3].astype(float) / 255
    ys, xs = np.nonzero(a > 0.5)
    k = 8.0
    bb = ((xs.min() + xs.max() + 1) / 2 / k, (ys.min() + ys.max() + 1) / 2 / k, (xs.max() - xs.min() + 1) / k, (ys.max() - ys.min() + 1) / k)
    tot = a.sum(); yy, xx = np.mgrid[0:192, 0:192]
    cen = ((a * (xx + .5)).sum() / tot / k, (a * (yy + .5)).sum() / tot / k)
    return bb, cen

# dynamic icons: measured at their widest extent
def battery_paths(level, charging=False):
    p = ["~" + rr(2.9, 6.6, 16.2, 10.8, 2.8), "M21.6 10.4V13.6"]
    w = 11.8 * max(0.0, min(1.0, level))
    if w > 0.01: p.append("!" + rr(5.1, 8.8, max(w, 1.6), 6.4, 1.1))
    return p
BATTERY_FULL = battery_paths(1)
BOLT_SMALL = "M12.8 8.4L9.4 12.2H12L11.2 15.6L14.6 11.8H12z"

def wifi_paths(level):
    out = [dot(12, 19, 1.35)]
    for i, r in enumerate((5.2, 9.2, 13.2)):
        a = arc(12, 19, r, -132, -48)
        out.append(("" if level > i else "?") + a)
    return out
def volume_paths(level):
    out = ["~M4 9.6H7.6L12.4 5.4V18.6L7.6 14.4H4z"]
    if level <= 0: out += ["M16 9.8L20.4 14.2M20.4 9.8L16 14.2"]
    else:
        out.append("M15.6 9.2a4.2 4.2 0 0 1 0 5.6")
        out.append(("" if level >= 2 else "?") + "M18.2 6.4a8 8 0 0 1 0 11.2")
    return out

def main():
    out = {}
    names = dict(I)
    names["battery"] = BATTERY_FULL
    names["wifi"] = wifi_paths(3)
    names["volume"] = volume_paths(2)
    off = {}
    report = []
    for n, ps in names.items():
        bb, cen = measure(ps)
        t = TARGET.get(n, (12, 12))
        if n == "battery": t = (12.3, 12)
        dx, dy = round(t[0] - bb[0], 2), round(t[1] - bb[1], 2)
        if abs(dx) > 0.04 or abs(dy) > 0.04: off[n] = [dx, dy]
        report.append((n, bb))
    # volume levels 0/1 share the speaker; their arcs differ but the speaker anchors the position
    js = ["// Generated by gen_icons.py. Original line icons, 24x24 grid, stroke 1.75, round caps and joins.",
          "// Path prefix: ~ fills in the filled variant, ! always filled, ? drawn dim.", ".pragma library", "", "var STATIC = {"]
    js += ['  %s: %s,' % (json.dumps(n), json.dumps(ps)) for n, ps in I.items()]
    js += ["};", "", "var OFF = " + json.dumps(off) + ";", ""]
    js.append(open(os.path.join(HERE, "dynamic.js.in")).read()
              .replace("%BOLT%", BOLT_SMALL))
    open(os.path.join(HERE, "IconData.js"), "w").write("\n".join(js))
    for n, bb in report:
        if "-v" in sys.argv: print(n, [round(v, 2) for v in bb], off.get(n))
    print("icons:", len(I) + 3)

if __name__ == "__main__":
    main()
