#!/usr/bin/env python3
"""The airfield buildings' textures, cut from the artist's model sheet.

docs/art/kits/airfield_kit_01.png: nine rows (one building each), three
columns (front, side, three-quarter). This cuts the front and the side of
each textured building out of its cell, takes the sheet's cream background
away (a flood fill from the cell's edge: the snow, lavender-white, stays),
drops stray specks, and writes assets/airfield/<kind>_f.png and _s.png,
cropped to the drawing; and assets/airfield/roof.png, the flat roofs' snow
from the airfield plan. Alpha: 255 the drawing, 128 a window or lamp lit
in the drawing (the shader shows it dark by day, lit at night), 0 nothing.
AirfieldKit.TEX holds where each building's body lies in these crops - run
this again only together with a check of those numbers.

  python3 tools/airfield_tex.py
"""
import os
from collections import deque

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHEET = os.path.join(ROOT, "docs/art/kits/airfield_kit_01.png")
PLAN = os.path.join(ROOT, "docs/art/plans/airfield_plan.png")
# the flat roofs' snow: a patch of the HQ's roof on the plan (seen from
# above; the shader tiles it mirrored)
ROOF = (720, 247, 770, 277)
BAG = (135, 20, 168, 35)
VEH = os.path.join(ROOT, "docs/art/kits/vehicles_kit_01.webp")
TRUCK = {"s": (1440, 390, 1910, 650), "t": (1960, 395, 2410, 620)}
OUT = os.path.join(ROOT, "assets/airfield")
ROWS = [4, 224, 380, 602, 762, 924, 1102, 1241, 1364, 1531]
COLS = [4, 351, 683, 1020]
NAMES = ["hangar_l", "hangar_s", "hq", "barracks", "garage", "tanks", "revet", "aa", "mastsock"]
KEEP = {"hangar_l", "hangar_s", "hq", "barracks", "garage", "tanks"}
BG = np.array([254, 245, 230])


def cut(im, r, c):
    return cut_cell(im[ROWS[r] + 6:ROWS[r + 1] - 4, COLS[c] + 6:COLS[c + 1] - 4], BG, 12)


def cut_cell(cell, bg, warm):
    h, w, _ = cell.shape
    near = (np.abs(cell - bg).max(2) < 30) & ((cell[:, :, 0] - cell[:, :, 2]) > warm)
    seen = np.zeros((h, w), bool)
    q = deque()
    for y in range(h):
        for x in (0, w - 1):
            if near[y, x] and not seen[y, x]:
                seen[y, x] = True
                q.append((y, x))
    for x in range(w):
        for y in (0, h - 1):
            if near[y, x] and not seen[y, x]:
                seen[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < h and 0 <= xx < w and near[yy, xx] and not seen[yy, xx]:
                seen[yy, xx] = True
                q.append((yy, xx))
    solid = ~seen
    lab, n = ndimage.label(solid)
    size = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    solid = np.isin(lab, [i + 1 for i, s in enumerate(size) if s >= 40])
    # the lit windows and lamps: the warm yellow the sheet paints them
    rr, gg, bb = cell[:, :, 0], cell[:, :, 1], cell[:, :, 2]
    lit = (rr > 205) & (gg > 150) & (bb < 160) & (rr - bb > 70) & solid
    # (not the odd warm pixel on a crate: only whole windows and lamps)
    ll, ln = ndimage.label(ndimage.binary_closing(lit, iterations=1) & solid)
    lsz = ndimage.sum(np.ones_like(ll), ll, range(1, ln + 1))
    # (not the crates stacked in the bottom corners: their planks are the
    # same warm tone)
    yy, xx = np.mgrid[0:h, 0:w]
    bb0 = np.argwhere(solid)
    y0, x0 = bb0.min(0)
    y1, x1 = bb0.max(0) + 1
    fy = (yy - y0) / max(y1 - y0, 1)
    fx = (xx - x0) / max(x1 - x0, 1)
    lit = lit & ~((fy > 0.55) & ((fx < 0.1) | (fx > 0.9)))
    keep = [i + 1 for i, sz in enumerate(lsz) if sz >= 12]
    lit = lit & np.isin(ll, keep)
    a = np.where(solid, np.where(lit, 128, 255), 0).astype(np.uint8)
    img = Image.fromarray(np.dstack([cell.astype(np.uint8), a]), "RGBA")
    return img.crop(img.getbbox())


def main():
    im = np.asarray(Image.open(SHEET).convert("RGB")).astype(int)
    os.makedirs(OUT, exist_ok=True)
    for r, name in enumerate(NAMES):
        if name not in KEEP:
            continue
        for c, suf in ((0, "f"), (1, "s")):
            img = cut(im, r, c)
            img.save(os.path.join(OUT, "%s_%s.png" % (name, suf)))
            print(name, suf, img.size)
    # one sandbag of the revetment's middle course (side view), for every
    # bag of the revetments and the AA position
    bag = cut(im, NAMES.index("revet"), 1).crop(BAG)
    bag.save(os.path.join(OUT, "bag.png"))
    print("bag", bag.size)
    # our truck (Valdmark's, olive) from the vehicles sheet: side, top
    veh = np.asarray(Image.open(VEH).convert("RGB")).astype(int)
    for suf, (x0, y0, x1, y1) in TRUCK.items():
        img = cut_cell(veh[y0:y1, x0:x1], np.array([252, 247, 241]), 5)
        img.save(os.path.join(OUT, "truck_%s.png" % suf))
        print("truck", suf, img.size)
    roof = Image.open(PLAN).convert("RGB").crop(ROOF)
    roof.save(os.path.join(OUT, "roof.png"))
    print("roof", roof.size)


if __name__ == "__main__":
    main()
