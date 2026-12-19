#!/usr/bin/env python3
"""Lays out the painted mountains over the whole Valdmark map and writes the
SPECS block of scripts/painted_mountains.gd (between the LAYOUT markers).

Rules (docs/mountains/PLAN.md, "Розстановка на всю карту"):
- three zones from docs/campaign/MAP_SPEC.md: the south mountains (y 72-100),
  the north (y 0-24), the east ridge (x 88-100); a row past each edge;
- the farther from the river Siver (y ~50) the higher: snow peaks at the
  edges, ridges in the middle, green mountains and the low ridge nearest;
- packed (the footprints overlap, massifs, not stones on a field), but
  never on the sea, the river, the airfields' approaches, the passes, the
  fjord, the capital, the harbour, the Stone Tooth;
- one sun (from the north-west): each mountain shows the viewer coming
  from the river the picture whose painted light falls on the sun's side
  (mirrored where it falls on the other), turned a little at random.

Grid units: the map's percent, 0..100 = -32000..32000 m (x east, y south).
Run: python3 tools/mountain_test/layout_mountains.py [seed] [--plan out.png]
"""
import json, math, random, re, sys
import numpy as np

ROOT = __file__.rsplit("/tools/", 1)[0]
import os
HM = os.environ.get("VALDMARK_HM", "/tmp/height.f32")  # MountainWorld.VALDMARK_HEIGHT as raw float32 (2560^2, 31.25 m)

# model: (x0, z0, x1, z1, height) in model units, from src/mXX_light.glb
B = {"m02": [-3.689, -3.801, 3.955, 3.537, 2.542], "m03": [-3.958, -3.178, 3.789, 3.172, 2.781],
     "m04": [-4.059, -1.992, 3.584, 2.12, 1.94], "m05": [-4.119, -2.792, 2.77, 3.583, 1.801],
     "m06": [-4.405, -3.168, 2.95, 3.177, 1.938], "m07": [-5.615, -2.173, 1.756, 2.038, 1.804],
     "m08": [-3.338, -3.092, 3.088, 3.072, 1.971], "m09": [-2.986, -2.314, 4.119, 2.539, 1.749],
     "m10": [-3.878, -1.742, 3.076, 1.794, 1.293], "m11": [-3.55, -3.395, 3.53, 3.344, 2.661],
     "m12": [-2.792, -2.586, 4.029, 3.593, 1.62]}
# the painted light in each view, left (-) or right (+) of the picture
# (light.py: right half's brightness minus the left half's)
LAT = {"m02": (30, 32, -25, 25), "m03": (-29, -24, -20, 30), "m04": (-10, -32, -12, -36),
       "m05": (-14, -27, -21, -24), "m06": (25, -29, -21, 27), "m07": (2, 48, -7, 46),
       "m08": (-4, -23, -7, -15), "m09": (-6, -43, -7, 34), "m10": (12, -30, -12, 20),
       "m11": (-35, -13, -48, -44), "m12": (18, 32, -29, 32)}
VIEWS = ((0, 1), (1, 0), (0, -1), (-1, 0))  # front, right, back, left: the camera in the model's frame (x, z)
LONG = {"m04", "m07", "m09", "m10"}  # long ridges: only the front or the back towards the viewer
CLASS = {
    "snow": ["m02", "m03", "m08", "m09", "m11"],
    "ridge": ["m04", "m07"],
    "green": ["m05", "m06", "m12"],
    "low": ["m10"],
}
RARE = {"m11": 0.2, "m09": 0.7}
SCALE_LIM = (300.0, 950.0)
SUN = np.array([-0.55, -0.8]) / math.hypot(0.55, 0.8)  # daynight.sun_dir(), level


def g2w(gx, gy):
    return -32000.0 + gx * 640.0, -32000.0 + gy * 640.0


H = np.fromfile(HM, np.float32).reshape(2560, 2560)


def ground(wx, wz):
    i = int(np.clip((wz + 40000) / 31.25, 0, 2559))
    j = int(np.clip((wx + 40000) / 31.25, 0, 2559))
    return float(H[i, j])


# keep-outs: circles (gx, gy, r) and boxes (x0, y0, x1, y1), grid units
# (only the places themselves and narrow flight gaps, ~0.7-0.8 km: the rest
# of the belts is packed with mountains)
CIRCLES = [
    (62, 84, 3.0, "airfield"), (86, 76, 2.5, "transport airfield"), (55, 66, 3.5, "capital"),
    (34, 58, 4.0, "harbour"), (91, 29, 2.5, "Stone Tooth"), (40, 12, 2.5, "Citadel"),
    (84, 42, 2.5, "Wolf Ravine"), (62, 29, 2.5, "factory"), (52, 36, 3.0, "Krota"), (72, 36, 3.0, "Vels"),
]
# places added after the layout was made (story 3.0): the mountains over them
# are taken away, the rest stay where they were (the same seed, the same map)
LATE = [
    (61, 43, 2.5, "Pelmen's village"),
    (48, 86, 2.0, "S2 mountain post"),
]
BOXES = [
    (50, 83.4, 74, 84.6, "runway approaches"),  # our airfield, east-west
    (85.4, 64, 86.6, 88, "transport approaches"),  # north-south
    (-20, 45.5, 120, 55, "river"),
    (61.4, -12, 62.6, 26, "serpentine pass"),
    (20, 9.5, 42, 14.5, "fjord"),
    (46.9, 86, 48.1, 104, "west pass"), (61.4, 86, 62.6, 104, "airfield's pass"), (80.4, 86, 81.6, 104, "east pass"),
    (55, 60, 56.2, 83.4, "capital to airfield"),  # a gap from the capital down to the runway
]


def blocked(gx, gy, r):
    for cx, cy, cr, _ in CIRCLES:
        if math.hypot(gx - cx, gy - cy) < cr + r:
            return True
    for x0, y0, x1, y1, _ in BOXES:
        dx = max(x0 - gx, 0, gx - x1)
        dy = max(y0 - gy, 0, gy - y1)
        if math.hypot(dx, dy) < r * 1.15:
            return True
    return False


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# The chains (docs/mountains/chains_scheme.jpg, tools/mountain_test/
# chains_scheme.py): (zone, class, polyline in grid units). Zone s/n/e: the
# viewer comes from the river, from the north / the south / the west.
# Class: "S" the high ones, snow only on their tops; "R" rocky, no snow;
# "G" the green foothills nearest the river.
CHAINS = [
    # south, from the river out
    ("s", "G", [(37, 68), (42, 62), (48, 64)]), ("s", "G", [(64, 67), (69, 63)]),
    ("s", "G", [(74, 67), (80, 64), (85, 63)]), ("s", "G", [(90, 80), (95, 77), (99, 79)]),
    ("s", "R", [(39, 77), (46, 77), (53, 78)]), ("s", "R", [(65, 78), (72, 79), (79, 81)]),
    ("s", "S", [(31, 88), (38, 88), (45, 89)]), ("s", "S", [(50, 90), (55, 90), (59, 91)]),
    ("s", "S", [(66, 89), (71, 89), (76, 91)]), ("s", "S", [(84, 90), (90, 88), (96, 85)]),
    ("s", "S+", [(31, 96), (38, 95), (45, 96)]), ("s", "S+", [(50, 95), (55, 96), (59, 95)]),
    ("s", "S+", [(65, 95), (72, 96), (78, 95)]), ("s", "S+", [(84, 95), (92, 96), (99, 94)]),
    # north, the same
    ("n", "G", [(33, 41), (39, 37), (45, 39)]), ("n", "G", [(58, 42), (63, 39), (66, 40)]),
    ("n", "G", [(77, 41), (80, 37)]),
    ("n", "R", [(44, 24), (50, 22), (57, 23)]), ("n", "R", [(67, 23), (74, 22), (82, 24)]),
    ("n", "S", [(44, 12), (50, 11), (57, 13)]), ("n", "S", [(66, 12), (73, 11), (80, 13), (87, 12)]),
    ("n", "S+", [(44, 4), (51, 3), (58, 5)]), ("n", "S+", [(66, 5), (74, 3), (82, 4), (90, 3), (99, 5)]),
    ("n", "R", [(31, 5), (36, 4), (41, 6)]), ("n", "R", [(31, 19), (36, 18), (41, 19)]),
    # the east ridge, broken by the river's gorge
    ("e", "S+", [(96, 27), (97, 35), (96, 44)]), ("e", "S+", [(97, 58), (96, 66), (97, 73)]),
    ("e", "R", [(92, 34), (91, 41)]), ("e", "R", [(91, 60), (92, 68)]),
]
TOWARD = {"s": (0.0, -1.0), "n": (0.0, 1.0), "e": (-1.0, 0.0)}
# class: (height range m, models, the share of the height that keeps snow)
KINDS = {
    # (the tops, the lift under them included, against the planes' 2000 m
    # ceiling: the back ranges over it, a wall; the near snow just under it,
    # cleared by a hair; the rocky ones well under)
    "S+": ((1350, 1500), ["m02", "m03", "m08", "m09", "m11"], 0.26),
    "S": ((1010, 1140), ["m02", "m03", "m08", "m09", "m11"], 0.18),
    "R": ((850, 1050), ["m04", "m07", "m03", "m08", "m02", "m09"], 0.0),
    "G": ((480, 650), ["m05", "m06", "m12", "m10"], 0.0),
}
LOWER = {"S+": "S", "S": "R", "R": "G", "G": None}


def to_world_dir(l, yaw, mirror):
    lx, lz = l
    if mirror:
        lx = -lx
    c, s = math.cos(yaw), math.sin(yaw)
    return lx * c + lz * s, -lx * s + lz * c


def orient(m, toward, rng):
    """yaw, mirror: the viewer (from the river side) sees a picture lit on the sun's side."""
    u = np.array(toward, float)
    f = -u
    right = np.array([-f[1], f[0]])
    want = 1.0 if SUN @ right > 0 else -1.0
    views = [0, 2] if m in LONG else [0, 1, 2, 3]
    best = max(abs(LAT[m][v]) for v in views)
    opts = [v for v in views if abs(LAT[m][v]) >= 0.5 * best]
    v = rng.choice(opts)
    mirror = LAT[m][v] * want < 0
    c = VIEWS[v]
    # yaw that turns the picture's camera side towards the viewer
    yaw = min((math.radians(a) for a in range(0, 360)),
              key=lambda y: -np.dot(to_world_dir(c, y, mirror), u))
    yaw += rng.uniform(-0.4, 0.4)
    return yaw % math.tau, mirror


def pick(kind, rng, used):
    ms = KINDS[kind][1]
    w = [RARE.get(m, 1.0) / (1 + used.get(m, 0)) ** 1.5 for m in ms]
    return rng.choices(ms, w)[0]


def place(z, kind, gx, gy, rng, used, placed, tight):
    """One mountain of the class at the spot, or None (blocked, the sea)."""
    m = pick(kind, rng, used)
    x0, z0, x1, z1, hm = B[m]
    lo, hi = KINDS[kind][0]
    h = rng.uniform(lo, hi)
    sc = min(max(h / hm, SCALE_LIM[0]), SCALE_LIM[1])
    h = hm * sc
    rad = 0.42 * max(x1 - x0, z1 - z0) * sc / 640.0  # grid units
    e = rad * 0.5  # (the footprints stay inside the 64 km)
    if gx < e or gx > 100 - e or gy < e or gy > 100 - e or blocked(gx, gy, rad * 0.8):
        return None
    # (packed: the footprints overlap along a chain, one massif)
    if any(math.hypot(gx - p["g"][0], gy - p["g"][1]) < tight * (rad + p["r"]) for p in placed):
        return None
    wx, wz = g2w(gx, gy)
    ring = [ground(wx + math.cos(a) * rad * 640 * 0.7, wz + math.sin(a) * rad * 640 * 0.7) for a in np.linspace(0, math.tau, 9)]
    if ground(wx, wz) < 25 or min(ring) < 15:
        return None  # the sea
    yaw, mirror = orient(m, TOWARD[z], rng)
    cx, cz = (x0 + x1) / 2 * sc, (z0 + z1) / 2 * sc
    ox, oz = to_world_dir((cx, cz), yaw, mirror)
    cap = KINDS[kind][2]
    if cap > 0:
        cap *= 0.85 + 0.3 * rng.random()
    p = {"m": m, "g": (gx, gy), "r": rad, "scale": sc, "site": (wx - ox, wz - oz),
         "yaw": yaw, "mirror": mirror, "h": h, "z": z, "snow": cap, "kind": kind}
    used[m] = used.get(m, 0) + 1
    placed.append(p)
    return p


def belt(gx, gy):
    """(zone, class) of the mountain belt at the spot, or None (the valley)."""
    if gx >= 89 and 24 <= gy <= 76:
        return "e", ("S+" if gx >= 94 else "R")
    if gy >= 50:
        d = gy - 50
        bands = ((12, "G"), (22, "R"), (36, "S"), (43, "S+"))
        z = "s"
    else:
        d = 50 - gy
        bands = ((8, "G"), (20, "R"), (32, "S"), (42, "S+"))
        z = "n"
    k = None
    for lo, c in bands:
        if d >= lo:
            k = c
    return (z, k) if k else None


def layout(seed=7):
    """The belts from the river out packed with mountains: dense jittered
    candidates, the high ones first (they take their room), then each spot
    left falls to a lower, smaller class, so no holes stay."""
    rng = random.Random(seed)
    placed, used = [], {}
    cands = []
    y = -0.5
    row = 0
    while y <= 100.5:
        x = -0.5 + (0.45 if row % 2 else 0.0)
        while x <= 100.5:
            gx, gy = x + rng.uniform(-0.3, 0.3), y + rng.uniform(-0.3, 0.3)
            b = belt(gx, gy)
            if b:
                cands.append((gx, gy, b))
            x += 0.9
        y += 0.78
        row += 1
    rank = ["S+", "S", "R", "G"]
    for kind in rank:
        pts = [c for c in cands if c[2][1] == kind]
        rng.shuffle(pts)
        for gx, gy, (z, k) in pts:
            # this class here, or a lower one where it does not fit
            # (one class lower at most: no green hills among the snow)
            if not place(z, k, gx, gy, rng, used, placed, TIGHT) and LOWER[k]:
                place(z, LOWER[k], gx, gy, rng, used, placed, TIGHT)
    return [p for p in placed if not any(covers(p, *c[:3]) for c in LATE)]


def covers(p, cx, cy, r):
    """Does mountain p's footprint reach into the circle (cx, cy, r)?"""
    x0, z0, x1, z1, _ = B[p["m"]]
    sc = p["scale"]
    for i in range(7):
        for j in range(7):
            a, b = x0 + (x1 - x0) * i / 6, z0 + (z1 - z0) * j / 6
            ox, oz = to_world_dir((a * sc, b * sc), p["yaw"], p["mirror"])
            if math.hypot((p["site"][0] + ox + 32000) / 640 - cx, (p["site"][1] + oz + 32000) / 640 - cy) < r:
                return True
    return False


TIGHT = 0.72


# Composed massifs (sector 1, the airfield's valley): inside REGION the
# packed rows are taken away and the mountains below stand instead, set by
# hand: on each side of the valley one high peak with lower ones in front
# of it and beside it, their outlines overlapping (one massif, near and far
# planes, varied heights), not a grid of equal cones. The passes and the
# runway's approaches stay clear as before.
REGION = (47.0, 70.0, 79.0, 101.0)  # x0, y0, x1, y1, grid units
N, S_ = (0.0, -1.0), (0.0, 1.0)  # facing: the viewer to the north / the south
COMPOSED = [
    # the south wall, west of the airfield's pass: the horn and its front
    ("m11", 55.0, 93.5, 1450, N, 0.28),
    ("m08", 52.0, 89.6, 950, N, 0.15), ("m02", 58.4, 90.0, 1000, N, 0.16),
    ("m03", 51.0, 98.0, 1300, N, 0.24), ("m09", 57.6, 98.8, 1250, N, 0.22),
    # the south wall, east of the pass: the big one and its front
    ("m03", 70.0, 94.0, 1500, N, 0.30),
    ("m08", 66.0, 90.0, 1000, N, 0.16), ("m02", 74.2, 90.4, 1050, N, 0.17),
    ("m05", 69.6, 88.4, 620, N, 0.0),
    ("m02", 65.6, 98.6, 1200, N, 0.22), ("m09", 76.6, 98.0, 1250, N, 0.22),
    # the north wall, rocky, facing the airfield
    ("m07", 66.0, 76.4, 1050, S_, 0.0), ("m04", 72.6, 77.4, 900, S_, 0.0),
    ("m12", 61.4, 78.6, 650, S_, 0.0), ("m05", 69.0, 80.4, 560, S_, 0.0),
    ("m06", 76.2, 73.8, 800, S_, 0.0),
    ("m08", 50.6, 76.0, 1000, S_, 0.0), ("m10", 52.2, 80.6, 500, S_, 0.0),
    ("m06", 48.4, 72.2, 750, S_, 0.0),
    ("m05", 58.6, 73.0, 700, S_, 0.0), ("m06", 63.0, 71.8, 720, S_, 0.0),
    # low foothills at the south massifs' feet, nearest the runway
    ("m10", 55.6, 88.4, 480, N, 0.0), ("m12", 74.0, 87.6, 520, N, 0.0),
]


def in_region(p):
    x0, y0, x1, y1 = REGION
    return x0 <= p["g"][0] <= x1 and y0 <= p["g"][1] <= y1


def compose(placed, seed=11):
    """The packed mountains inside REGION replaced by COMPOSED."""
    rng = random.Random(seed)
    out = [p for p in placed if not in_region(p)]
    for m, gx, gy, h, toward, snow in COMPOSED:
        x0, z0, x1, z1, hm = B[m]
        sc = h / hm
        rad = 0.42 * max(x1 - x0, z1 - z0) * sc / 640.0
        if blocked(gx, gy, rad * 0.8):
            print("composed %s at %.1f, %.1f: blocked" % (m, gx, gy))
            continue
        yaw, mirror = orient(m, toward, rng)
        cx, cz = (x0 + x1) / 2 * sc, (z0 + z1) / 2 * sc
        ox, oz = to_world_dir((cx, cz), yaw, mirror)
        wx, wz = g2w(gx, gy)
        kind = "S+" if snow >= 0.24 else "S" if snow > 0 else "R" if h >= 800 else "G"
        out.append({"m": m, "g": (gx, gy), "r": rad, "scale": sc, "site": (wx - ox, wz - oz),
                    "yaw": yaw, "mirror": mirror, "h": h, "z": "a", "snow": snow, "kind": kind})
        if any(covers(out[-1], *c[:3]) for c in LATE):
            print("composed %s at %.1f, %.1f: over a late place" % (m, gx, gy))
            out.pop()
    return out


def specs_text(placed):
    zs = {"s": [], "n": [], "e": [], "a": []}
    for p in placed:
        zs[p["z"]].append(p)
    lines = []
    names = {"s": "the south", "n": "the north", "e": "the east ridge", "a": "the airfield's valley, composed"}
    for z in "snea":
        lines.append("\t# %s (%d)" % (names[z], len(zs[z])))
        for i, p in enumerate(sorted(zs[z], key=lambda p: (p["g"][0], p["g"][1]))):
            mir = ', "mirror": true' if p["mirror"] else ""
            snow = ', "snow": %.2f' % p["snow"] if p["snow"] > 0 else ""
            lines.append('\t{"id": "%s%d", "mesh": "%s", "scale": %.0f.0, "site": Vector2(%.1f, %.1f), "yaw": %.2f%s%s}, # ~%d m %s'
                         % (z, i + 1, p["m"], p["scale"], p["site"][0], p["site"][1], p["yaw"], mir, snow, p["h"], p["kind"]))
    return "\n".join(lines)


def plan(placed, path):
    from PIL import Image, ImageDraw, ImageFont
    sub = H[256:2304, 256:2304]  # the battle area, 2048 texels
    img = np.clip(sub / 900.0, 0, 1)
    rgb = np.stack([0.35 + 0.4 * img, 0.55 + 0.35 * img, 0.3 + 0.3 * img], -1)
    rgb[sub < 20] = [0.25, 0.45, 0.75]
    im = Image.fromarray((rgb * 255).astype(np.uint8)).resize((1400, 1400))
    # a margin for the rows past the edges
    pad = 120
    can = Image.new("RGB", (1400 + 2 * pad, 1400 + 2 * pad), (200, 200, 190))
    can.paste(im, (pad, pad))
    d = ImageDraw.Draw(can)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 11)
    P = lambda gx, gy: (pad + gx * 14.0, pad + gy * 14.0)
    for x0, y0, x1, y1, n in BOXES:
        d.rectangle([P(x0, y0), P(x1, y1)], outline=(255, 220, 0), width=2)
    for cx, cy, r, n in CIRCLES + LATE:
        a, b = P(cx - r, cy - r), P(cx + r, cy + r)
        d.ellipse([a, b], outline=(255, 0, 255), width=2)
        d.text(P(cx + r, cy), n, fill=(90, 0, 90), font=font)
    col = {"S+": (255, 255, 255), "S": (215, 225, 245), "R": (150, 100, 70), "G": (40, 120, 40)}
    for p in sorted(placed, key=lambda p: p["h"]):
        x0, z0, x1, z1, _ = B[p["m"]]
        sc = p["scale"]
        pts = []
        for a, b in ((x0, z0), (x1, z0), (x1, z1), (x0, z1)):
            ox, oz = to_world_dir((a * sc, b * sc), p["yaw"], p["mirror"])
            wx, wz = p["site"][0] + ox, p["site"][1] + oz
            pts.append(P((wx + 32000) / 640, (wz + 32000) / 640))
        d.polygon(pts, fill=col[p["kind"]], outline=(0, 0, 0))
    d.rectangle([P(0, 0), P(100, 100)], outline=(255, 0, 0), width=2)
    can.save(path)


if __name__ == "__main__":
    seed = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 7
    placed = compose(layout(seed))
    cnt = {}
    for p in placed:
        cnt[p["m"]] = cnt.get(p["m"], 0) + 1
    print(len(placed), "mountains", dict(sorted(cnt.items())), "mirrored", sum(p["mirror"] for p in placed))
    if "--plan" in sys.argv:
        plan(placed, sys.argv[sys.argv.index("--plan") + 1])
    if "--write" in sys.argv:
        f = ROOT + "/scripts/painted_mountains.gd"
        s = open(f).read()
        s = re.sub(r"(\t# LAYOUT BEGIN[^\n]*\n).*?(\t# LAYOUT END)", lambda mo: mo.group(1) + specs_text(placed) + "\n" + mo.group(2), s, flags=re.S)
        keep = "\n".join(['\tVector3(%.1f, %.1f, %.1f), # %s' % (*g2w(cx, cy), r * 640.0, n) for cx, cy, r, n in CIRCLES + LATE])
        s = re.sub(r"(const KEEP_CIRCLES := \[\n).*?(\n\])", lambda mo: mo.group(1) + keep + mo.group(2), s, flags=re.S)
        keep = "\n".join(['\tRect2(%.1f, %.1f, %.1f, %.1f), # %s' % (*g2w(x0, y0), (x1 - x0) * 640.0, (y1 - y0) * 640.0, n) for x0, y0, x1, y1, n in BOXES])
        s = re.sub(r"(const KEEP_BOXES := \[\n).*?(\n\])", lambda mo: mo.group(1) + keep + mo.group(2), s, flags=re.S)
        open(f, "w").write(s)
        print("written")
