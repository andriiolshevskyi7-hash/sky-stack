#!/usr/bin/env python3
"""The bridges' textures, cut from the artist's model sheet.

docs/art/kits/bridges_kit_01.png: three columns (side, top, three-quarter);
rows: the steel truss bridge, the low concrete one, the stone arch one (each
whole, then ruined), the pontoon, and the props (barrier, booth, AA). This
cuts, the sheet's background taken away as for the airfield
(airfield_tex.cut_cell):
  assets/bridges/<type>_s.png  the side view, whole
  assets/bridges/<type>_r.png  the side view, ruined, in the same frame
                               (column x, row y the same point of both)
  assets/bridges/<type>_t.png  a stretch of the deck seen from above, tiled
                               along the deck
  assets/bridges/barrier.png, booth.png  the props' side views
Alpha: 255 the drawing, 128 a lamp lit in the drawing (dark by day), 0
nothing. BridgeKit.TYPES holds where the modules lie in these frames (pixel
columns and rows) - run this again only together with a check of those.

  python3 tools/bridge_tex.py
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from airfield_tex import cut_cell  # noqa: E402
from scipy import ndimage  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHEET = os.path.join(ROOT, "docs/art/kits/bridges_kit_01.png")
OUT = os.path.join(ROOT, "assets/bridges")
BG = np.array([254, 248, 238])
# the side views' rows on the sheet (top, bottom): whole, ruined
SIDE = {
    "truss": ((40, 140), (185, 295)),
    "conc": ((338, 422), (460, 551)),
    "stone": ((584, 684), (707, 813)),
    "pont": ((849, 894), None),
}
# a plain stretch of each deck seen from above (x0, y0, x1, y1)
TOP = {
    "truss": (700, 64, 748, 109),
    "conc": (650, 363, 727, 405),
    "stone": (687, 614, 787, 661),
    "pont": (600, 850, 680, 890),
}
PROPS = {"barrier": (60, 920, 220, 1016), "booth": (222, 920, 322, 1016)}


def clean(img, lamps=True):
    """The background shut in by the drawing (inside a truss, under a span:
    the fill from the edge never reaches it) away, and the lamps marked:
    alpha 128 on each lamp's globe (a compact ring of orange round a
    light middle; not the rust along the truss)."""
    a = np.asarray(img).astype(int).copy()
    rgb, al = a[:, :, :3], a[:, :, 3]
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    lit = np.zeros(al.shape, bool)
    if lamps:
        orange = (r > 165) & (r - b > 75) & (g > 70) & (al > 0)
        near = ndimage.binary_dilation(orange, iterations=2)
        glob = near & ((orange) | (rgb.min(2) > 170)) & (al > 0)
        lab, n = ndimage.label(glob)
        for i, sl in enumerate(ndimage.find_objects(lab)):
            hgt, wid = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
            m = lab[sl] == i + 1
            if 5 <= hgt <= 16 and 5 <= wid <= 16 and m.sum() >= 18:
                # (the globe filled: its light middle too)
                f = ndimage.binary_fill_holes(m)
                lit[sl] |= f & (al[sl] > 0)
    # (the sheet's white is neutral or warm; its snow lavender, blue over
    # red: neutral near-white in clusters is background - shut in, or the
    # halo the sheet's upscaling left round every drawing)
    light = (rgb.min(2) > 226) & (b - r < 5) & (np.abs(r - g) < 12)
    lab, n = ndimage.label(light & (al > 0))
    for i, sl in enumerate(ndimage.find_objects(lab)):
        m = lab[sl] == i + 1
        if m.sum() >= 6:
            al[sl][m & ~lit[sl]] = 0
    al[lit] = 128
    a[:, :, 3] = al
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def main():
    im = np.asarray(Image.open(SHEET).convert("RGB")).astype(int)
    os.makedirs(OUT, exist_ok=True)
    for name, (whole, ruined) in SIDE.items():
        # the same frame for both: the ruined one shifted so its left
        # abutment lies on the whole one's (the rows its lamps start at)
        h = whole[1] - whole[0]
        a = clean(cut_cell(im[whole[0]:whole[1], 4:530], BG, 6, crop=False))
        a.save(os.path.join(OUT, "%s_s.png" % name))
        print(name, "s", a.size)
        if ruined:
            wa = np.asarray(a)[:, 15:70, 3] > 0
            best = None
            for dy in range(-12, 13):
                y0 = ruined[0] + dy
                r = clean(cut_cell(im[y0:y0 + h, 4:530], BG, 6, crop=False))
                ra = np.asarray(r)[:, 15:70, 3] > 0
                sc = (wa == ra).mean()
                if best is None or sc > best[0]:
                    best = (sc, dy, r)
            # (the debris below the waterline cut off: the water hides it)
            best[2].save(os.path.join(OUT, "%s_r.png" % name))
            print(name, "r", best[2].size, "dy", best[1], "match %.3f" % best[0])
        x0, y0, x1, y1 = TOP[name]
        t = np.asarray(clean(Image.fromarray(np.dstack([im[y0:y1, x0:x1], np.full((y1 - y0, x1 - x0), 255)]).astype(np.uint8), "RGBA"))).copy()
        # (a solid deck: only its lamps marked)
        t[:, :, 3] = np.where(t[:, :, 3] == 128, 128, 255)
        t = Image.fromarray(t, "RGBA")
        t.save(os.path.join(OUT, "%s_t.png" % name))
        print(name, "t", t.size)
    for name, (x0, y0, x1, y1) in PROPS.items():
        p = cut_cell(im[y0:y1, x0:x1], BG, 6)
        p.save(os.path.join(OUT, "%s.png" % name))
        print(name, p.size)


if __name__ == "__main__":
    main()
