#!/usr/bin/env python3
"""The concepts' colour grading table (PROMPT_ART_DIRECTION 2.3).

Builds a 16^3 colour table (256 x 16 PNG: 16 slices of blue side by side,
red across a slice, green down it) that brings the game frame's tones and
hues near the zone concepts':

  * luminance: the game frames' histogram matched to the concepts' (the
    curve smoothed and blended 75% with the identity, so one frame's content
    doesn't bend it);
  * hue and saturation: per luminance band, the game's mean chroma (two
    opponent axes) moved to the concepts' mean at the new luminance, its
    spread scaled towards theirs.

Usage: make_grade_lut.py OUT.png GAME_SHOT.png [...]   (day frames, taken
with the grading off; the day concepts are docs/concepts/zones 1-4, 6, 7)
"""
import sys, os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CONCEPTS = ["zone_01_south_mountains", "zone_02_capital", "zone_03_harbour",
            "zone_04_river", "zone_06_north_mountains", "zone_07_citadel"]
W = np.array([0.3, 0.59, 0.11])


def pixels(path, h=336):
    im = Image.open(path).convert("RGB")
    im = im.resize((im.width * h // im.height, h), Image.BILINEAR)
    return np.asarray(im).reshape(-1, 3) / 255.0


def opp(c):
    y = c @ W
    return y, c[:, 0] - c[:, 1], 0.5 * (c[:, 0] + c[:, 1]) - c[:, 2]


def rgb(y, o1, o2):
    # solve r - g = o1, (r + g) / 2 - b = o2, 0.3 r + 0.59 g + 0.11 b = y
    m = np.array([[1, -1, 0], [0.5, 0.5, -1], W])
    return np.linalg.solve(m, np.stack([o1, o2, y]))  .T


def main():
    out, shots = sys.argv[1], sys.argv[2:]
    C = np.concatenate([pixels(os.path.join(ROOT, "docs/concepts/zones", n + ".png")) for n in CONCEPTS])
    G = np.concatenate([pixels(s) for s in shots])
    yc, c1, c2 = opp(C)
    yg, g1, g2 = opp(G)
    # luminance: histogram matching
    q = np.linspace(0, 1, 257)
    gq = np.quantile(yg, q)
    cq = np.quantile(yc, q)
    xs = np.linspace(0, 1, 256)
    curve = np.interp(xs, gq, cq, left=cq[0], right=cq[-1])
    curve = np.convolve(np.pad(curve, 12, mode="edge"), np.ones(25) / 25, mode="valid")
    curve = 0.25 * xs + 0.75 * curve
    # chroma per luminance band (16 bands), smoothed across the bands
    B = 16
    def band_stats(y, a, b):
        m = np.zeros((B, 2)); sd = np.zeros(B); n = np.zeros(B)
        k = np.clip((y * B).astype(int), 0, B - 1)
        for i in range(B):
            s = k == i
            n[i] = s.sum()
            if n[i] > 50:
                m[i] = a[s].mean(), b[s].mean()
                sd[i] = np.sqrt(a[s].var() + b[s].var())
        # empty bands: the nearest filled
        f = np.where(n > 50)[0]
        for i in range(B):
            if n[i] <= 50:
                j = f[np.abs(f - i).argmin()]
                m[i], sd[i] = m[j], sd[j]
        ker = np.array([0.25, 0.5, 0.25])
        for d in range(2):
            m[:, d] = np.convolve(np.pad(m[:, d], 1, mode="edge"), ker, mode="valid")
        sd = np.convolve(np.pad(sd, 1, mode="edge"), ker, mode="valid")
        return m, sd
    mg, sg = band_stats(yg, g1, g2)
    mc, scc = band_stats(yc, c1, c2)
    bc = (np.arange(B) + 0.5) / B
    def at(t, arr):
        return np.stack([np.interp(t, bc, arr[:, d]) for d in range(arr.shape[1])], -1) if arr.ndim == 2 else np.interp(t, bc, arr)
    # the table
    v = np.linspace(0, 1, 16)
    r, g, b = np.meshgrid(v, v, v, indexing="ij")
    grid = np.stack([r.ravel(), g.ravel(), b.ravel()], -1)
    y, o1, o2 = opp(grid)
    y2 = np.interp(y, xs, curve)
    k = np.clip(at(y2, scc) / np.maximum(at(y, sg), 1e-3), 0.6, 1.4)
    m0 = at(y, mg)
    m1 = at(y2, mc)
    # (the hue moved 60% of the way: the sunset concepts' warm rock would
    # otherwise turn the grey-violet stone brown)
    n1 = o1 + 0.6 * (m1[:, 0] + (o1 - m0[:, 0]) * k - o1)
    n2 = o2 + 0.6 * (m1[:, 1] + (o2 - m0[:, 1]) * k - o2)
    res = np.clip(rgb(y2, n1, n2), 0, 1)
    img = np.zeros((16, 256, 3))
    for i, (ri, gi, bi) in enumerate(np.ndindex(16, 16, 16)):
        img[gi, bi * 16 + ri] = res[i]
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(out)
    # report
    print("game  lum p5/25/50/75/95", np.percentile(yg, [5, 25, 50, 75, 95]).round(3))
    print("conc. lum p5/25/50/75/95", np.percentile(yc, [5, 25, 50, 75, 95]).round(3))
    print("curve at .2 .4 .6 .8 .9", np.interp([.2, .4, .6, .8, .9], xs, curve).round(3))


if __name__ == "__main__":
    main()
