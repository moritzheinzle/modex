#!/usr/bin/env python3
"""Measures every icon from a nested-niri screenshot of the icon sheet (see components/icons and shell.qml of the sheet).

usage: icon_sheet_check.py names.txt screenshot.png scale [offset per cols]
Cells are 64 logical px, the icon box is at (20,6) size 24 -> centre (32,18). Reports the ink bounding-box centre
offset and the centroid offset per icon in logical px; fails over 0.75 px (bbox) at 24 px.
"""
import sys
import numpy as np
from PIL import Image

ASYM = {"play", "next", "previous", "bolt", "bluetooth", "send", "pin", "moon", "leaf", "edit", "cloud", "cloud-sun", "wind", "paperclip", "music", "file"}  # centroid is not the optical centre for these

def measure(names, png, scale, limit=0.75, cols=14):
    im = np.array(Image.open(png).convert("RGB")).astype(float)
    bg = np.array([0x20, 0x24, 0x28], float)
    rows, bad = [], []
    for i, n in enumerate(names):
        cx0 = int((8 + (i % cols) * 64) * scale); cy0 = int((8 + (i // cols) * 64) * scale)
        reg = im[cy0:cy0 + int(40 * scale), cx0:cx0 + int(64 * scale)]
        a = np.abs(reg - bg).sum(axis=2) / (3 * 255 * 0.85)
        a = np.clip(a, 0, 1)
        ys, xs = np.nonzero(a > 0.2)
        if len(xs) == 0:
            rows.append((n, None, None)); bad.append((n, "blank")); continue
        bx = (xs.min() + xs.max() + 1) / 2 / scale - 32; by = (ys.min() + ys.max() + 1) / 2 / scale - 18
        yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
        t = a.sum(); gx = (a * (xx + .5)).sum() / t / scale - 32; gy = (a * (yy + .5)).sum() / t / scale - 18
        rows.append((n, (bx, by), (gx, gy)))
        if max(abs(bx), abs(by)) > limit: bad.append((n, "bbox %.2f,%.2f" % (bx, by)))
    return rows, bad

if __name__ == "__main__":
    names = [x for x in open(sys.argv[1]).read().split("\n") if x]
    off, per, cols = (int(v) for v in sys.argv[4:7]) if len(sys.argv) > 6 else (0, 1000, 14)
    rows, bad = measure(names[off:off + per], sys.argv[2], float(sys.argv[3]), cols=cols)
    worst = max((max(abs(r[1][0]), abs(r[1][1])) for r in rows if r[1]), default=0)
    cw = max((max(abs(r[2][0]), abs(r[2][1])) for r in rows if r[2] and r[0].split(":")[0] not in ASYM), default=0)
    print("icons %d, worst bbox offset %.2f px, worst centroid offset (symmetric shapes) %.2f px" % (len(rows), worst, cw))
    for n, why in bad: print("FAIL", n, why)
    sys.exit(1 if bad else 0)
