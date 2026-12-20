#!/usr/bin/env python3
"""Lays the painted mountains out along generated ridges, not evenly over
the belts: a ridge map (ridged noise, stretched along the river so the
ranges run with the valley, bent by a domain warp) rises from the river out;
its crests get the mountains, packed so their feet merge into one massif,
the highest classes on the highest crests; between them V valleys stay open.

Reuses layout_mountains.py (models, keep-outs, the sun's orientation, the
plan picture, the SPECS writer).

Run: VALDMARK_HM=height.f32 python3 tools/mountain_test/layout_ridges.py [seed]
       [--plan out.png] [--write]
"""
import math, random, sys
import numpy as np

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import layout_mountains as L

N = 401  # ridge map: 0..100 grid units, 0.25 a cell (160 m)
G = np.linspace(0.0, 100.0, N)
GX, GY = np.meshgrid(G, G)  # [y, x]


def perlin(x, y, seed):
    """Gradient noise -1..1 (vectorised, a hashed gradient per lattice point)."""
    x0, y0 = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    fx, fy = x - x0, y - y0

    def grad(ix, iy, dx, dy):
        h = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
        h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
        a = (h & 0xFFFF) / 65536.0 * math.tau
        return np.cos(a) * dx + np.sin(a) * dy

    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    v = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    n00 = grad(x0, y0, fx, fy)
    n10 = grad(x0 + 1, y0, fx - 1, fy)
    n01 = grad(x0, y0 + 1, fx, fy - 1)
    n11 = grad(x0 + 1, y0 + 1, fx - 1, fy - 1)
    return (n00 + (n10 - n00) * u + (n01 - n00) * v + (n00 - n10 - n01 + n11) * u * v) * 1.41


def ridges(seed):
    """0..1: sharp crests (1) between soft valleys (0)."""
    # bend the lattice (the ranges wander) and stretch it along x (they run
    # east-west, with the river; the east ridge's turned below)
    wx = perlin(GX / 22.0, GY / 22.0, seed + 11) * 6.0
    wy = perlin(GX / 22.0 + 7.3, GY / 22.0, seed + 12) * 6.0
    x, y = GX + wx, GY + wy
    out = np.zeros_like(GX)
    amp, tot = 1.0, 0.0
    for o, (sx, sy) in enumerate(((26.0, 9.0), (12.0, 5.0), (5.0, 2.6))):
        n = perlin(x / sx, y / sy, seed + o)
        r = (1.0 - np.abs(n)) ** 2.2
        if o:
            r *= 0.5 + 0.5 * out / max(tot, 1e-6)  # (detail on the crests, not the valleys)
        out += r * amp
        tot += amp
        amp *= 0.45
    return out / tot


def ridges_east(seed):
    """The same, run north-south, for the east ridge."""
    global GX, GY
    GX, GY = GY, GX
    try:
        return ridges(seed + 100).T
    finally:
        GX, GY = GY, GX


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def field(seed):
    """0..1 the mountains' height at each cell, and its zone (s/n/e/'')."""
    r = ridges(seed)
    re_ = ridges_east(seed)
    d = np.abs(GY - 50.0)
    south = GY >= 50
    # the belt rises from the river out: none near the river, foothills,
    # then the high ranges at the edges (the south from 10 units, the north
    # from 7: it is narrower)
    lo = np.where(south, 7.0, 5.0)
    span = np.where(south, 32.0, 34.0)
    prof = smooth(lo, lo + 6.0, d) * (0.45 + 0.55 * smooth(lo + 2.0, lo + span, d))
    v = r * prof
    zone = np.where(south, "s", "n")
    # the east ridge: x 89+, y 24-76, its ranges north-south
    pe = smooth(88.0, 93.0, GX) * smooth(22.0, 27.0, GY) * (1 - smooth(73.0, 78.0, GY)) * (0.6 + 0.4 * smooth(92, 98, GX))
    take = re_ * pe > v
    v = np.where(take, re_ * pe, v)
    zone = np.where(take, "e", zone)
    # the sea: nothing there
    ww = -32000.0 + GX * 640.0
    wz = -32000.0 + GY * 640.0
    gi = np.clip(((wz + 40000) / 31.25).astype(int), 0, 2559)
    gj = np.clip(((ww + 40000) / 31.25).astype(int), 0, 2559)
    v = np.where(L.H[gi, gj] < 25.0, 0.0, v)
    return v, zone


def footprint(p, k=0.8):
    """Points around mountain p's foot (an ellipse k of its box), grid units."""
    x0, z0, x1, z1, _ = L.B[p["m"]]
    sc = p["scale"] * p["wide"]
    cx, cz, ax, az = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2 * k, (z1 - z0) / 2 * k
    out = []
    for f in (1.0, 0.6):
        for a in np.linspace(0, math.tau, 16, endpoint=False):
            ox, oz = L.to_world_dir(((cx + ax * f * math.cos(a)) * sc, (cz + az * f * math.sin(a)) * sc), p["yaw"], p["mirror"])
            out.append(((p["site"][0] + ox + 32000) / 640, (p["site"][1] + oz + 32000) / 640))
    return out


def clear(p):
    """The foot (an ellipse 0.8 of the model's box) keeps off the places:
    each place's points tested inside the ellipse, grown by their radius."""
    x0, z0, x1, z1, _ = L.B[p["m"]]
    sc = p["scale"] * p["wide"]
    cx, cz, ax, az = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2 * 0.8, (z1 - z0) / 2 * 0.8
    c, s_ = math.cos(p["yaw"]), math.sin(p["yaw"])

    def hit(gx, gy, r):
        wx, wz = L.g2w(gx, gy)
        dx, dz = wx - p["site"][0], wz - p["site"][1]
        lx, lz = (dx * c - dz * s_) / sc, (dx * s_ + dz * c) / sc
        if p["mirror"]:
            lx = -lx
        rl = r * 640.0 / sc
        return ((lx - cx) / (ax + rl)) ** 2 + ((lz - cz) / (az + rl)) ** 2 < 1.0

    for gx, gy, r, _ in L.CIRCLES + L.LATE:
        if hit(gx, gy, r):
            return False
    for bx0, by0, bx1, by1, n in L.BOXES:
        if n == "river":
            continue
        for gx in np.arange(bx0, bx1 + 0.01, 0.25):
            for gy in np.arange(by0, by1 + 0.01, 0.25):
                if hit(gx, gy, 0.3):
                    return False
    return True


# The keep-outs only the places themselves: the circles a fifth of their
# first radii (L divided them by 1.5 already), the boxes a fifth across and
# along, about their centres; the water (the river, the fjord) as it is.
# No centre test (L.blocked): every mountain stands where the ridges put it,
# then those whose foot lands on a place are made smaller or narrower to
# fit, or taken away (clear, fit).
SHRINK = 5.0
WATER = ("river", "fjord")
L.CIRCLES[:] = [(x, y, r * 1.5 / SHRINK, n) for x, y, r, n in L.CIRCLES]
L.LATE[:] = [(x, y, r * 1.5 / SHRINK, n) for x, y, r, n in L.LATE]
L.BOXES[:] = [b if b[4] in WATER else ((b[0] + b[2]) / 2 - (b[2] - b[0]) / 2 / SHRINK, (b[1] + b[3]) / 2 - (b[3] - b[1]) / 2 / SHRINK,
                                       (b[0] + b[2]) / 2 + (b[2] - b[0]) / 2 / SHRINK, (b[1] + b[3]) / 2 + (b[3] - b[1]) / 2 / SHRINK, b[4]) for b in L.BOXES]
# ...but the places that need level ground round them (the runways' length,
# the flat sites the story builds on) keep that much, and the objects the
# first list missed get their own: the river's gorge through the east ridge
# (its arch and truss), the viaduct's road over the pass, Wolf Ravine.
MIN_R = {"airfield": 1.6, "transport airfield": 2.0, "capital": 1.6, "Krota": 2.0, "Vels": 2.0,
         "Wolf Ravine": 3.0}  # (the ground kept as the map has it within 40 % of it: the gully's banks)
L.CIRCLES[:] = [(x, y, max(r, MIN_R.get(n, 0.0)), n) for x, y, r, n in L.CIRCLES]
L.BOXES += [(89.0, 50.4, 101.0, 52.6, "river gorge"), (60.5, 17.0, 63.5, 25.0, "viaduct")]
L.blocked = lambda gx, gy, r: False


def resize(p, f, wd):
    """Mountain p f times its size, wd its width over height, on its spot."""
    x0, z0, x1, z1, hm = L.B[p["m"]]
    p["scale"] *= f
    p["wide"] = wd
    p["h"] = hm * p["scale"]
    p["r"] = 0.42 * max(x1 - x0, z1 - z0) * p["scale"] * wd / 640.0
    wx, wz = L.g2w(*p["g"])
    ox, oz = L.to_world_dir(((x0 + x1) / 2 * p["scale"] * wd, (z0 + z1) / 2 * p["scale"] * wd), p["yaw"], p["mirror"])
    p["site"] = (wx - ox, wz - oz)


def fit(p):
    """Smaller or narrower until the foot keeps off the places, or False."""
    if clear(p):
        return True
    s0, w0 = p["scale"], p["wide"]
    for f, wd in ((1.0, 1.15), (0.85, 1.2), (0.85, 1.0), (0.7, 1.1), (0.7, 1.0), (0.55, 1.0)):
        p["scale"] = s0
        resize(p, f, min(w0, wd))
        if p["scale"] >= L.SCALE_LIM[0] and clear(p):
            return True
    return False


# the field's value -> the class (the highest crests the snow peaks)
CUTS = ((0.62, "S+"), (0.50, "S"), (0.38, "R"), (0.24, "G"))
TIGHT = 0.5  # along a crest (L.TIGHT 0.72): the feet overlap, one wall
TIGHT_FLANK = 0.68  # the flanks' fill


def layout(seed=7):
    rng = random.Random(seed)
    v, zone = field(seed)
    placed, used = [], {}
    # candidates: the cells that are local crests along y or x, or high
    # enough anyway; the highest first, each taking its room
    cands = []
    for i in range(1, N - 1, 2):
        for j in range(1, N - 1, 2):
            val = v[i, j]
            if val < CUTS[-1][0]:
                continue
            # (a crest across the range: the highest within ~0.8 km north
            # and south, or east and west on the east ridge; the valleys
            # between stay open, V-shaped by the mountains' own slopes)
            if zone[i, j] == "e":
                crest = val >= v[i, max(j - 5, 0):j + 6].max() - 0.015
            else:
                crest = val >= v[max(i - 5, 0):i + 6, j].max() - 0.015
            # (the flanks, second: a class lower, filling in between)
            cands.append((0 if crest else 1, -val - rng.uniform(0, 0.03), G[j] + rng.uniform(-0.15, 0.15), G[i] + rng.uniform(-0.15, 0.15), zone[i, j]))
    cands.sort()
    # the pass through Korven's range: its walls first, rocky, either side
    # of the viaduct (a saddle, the road between)
    cands[:0] = [(0, -1.0, 56.8, 21.0, "n"), (0, -1.0, 67.2, 21.0, "n")]
    for flank, val, gx, gy, z in cands:
        val = -val
        kind = "R" if val > 0.99 else next(k for c, k in CUTS if val - 0.03 >= c or c == CUTS[-1][0])
        if flank:
            kind = L.LOWER[kind] or kind
        for k in (kind, L.LOWER[kind]):
            if k is None:
                break
            p = L.place(z, k, gx, gy, rng, used, placed, TIGHT_FLANK if flank else TIGHT)
            if p and not fit(p):
                placed.pop()
                used[p["m"]] -= 1
                p = None
            if p:
                break
    placed = [p for p in placed if not any(L.covers(p, *c[:3]) for c in L.LATE)]
    return placed, v


def plan(placed, v, path):
    """L.plan's picture with the ridge map shaded under the mountains."""
    from PIL import Image
    L.plan(placed, path)
    im = Image.open(path).convert("RGB")
    a = np.asarray(im).astype(np.float32)
    pad = 120
    rv = np.asarray(Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8)).resize((1400, 1400))).astype(np.float32) / 255.0
    sub = a[pad:pad + 1400, pad:pad + 1400]
    # (darker where the ridge map is high, under the footprints too)
    sub *= (1.0 - 0.45 * rv)[..., None]
    a[pad:pad + 1400, pad:pad + 1400] = sub
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(path)


if __name__ == "__main__":
    seed = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 7
    placed, v = layout(seed)
    cnt = {}
    for p in placed:
        cnt[p["z"] + p["kind"]] = cnt.get(p["z"] + p["kind"], 0) + 1
    print(len(placed), "mountains", dict(sorted(cnt.items())), "top max", max(p["h"] for p in placed))
    if "--plan" in sys.argv:
        plan(placed, v, sys.argv[sys.argv.index("--plan") + 1])
    if "--write" in sys.argv:
        L.layout = lambda seed=7: placed
        sys.argv = [sys.argv[0], str(seed), "--write"]
        exec(open(L.__file__).read().split('if __name__ == "__main__":')[1].replace("\n    ", "\n"), vars(L))
