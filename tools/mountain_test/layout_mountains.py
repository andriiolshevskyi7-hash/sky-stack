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
HM = "/tmp/claude-0/s/878708323845/scratchpad/height.f32"  # MountainWorld.VALDMARK_HEIGHT as raw float32 (2560^2, 31.25 m)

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
CIRCLES = [
    (62, 84, 5.5, "airfield"), (86, 76, 4.0, "transport airfield"), (55, 66, 8.0, "capital"),
    (34, 58, 6.0, "harbour"), (91, 29, 4.5, "Stone Tooth"), (40, 12, 3.5, "Citadel"),
    (84, 42, 4.0, "Wolf Ravine"), (62, 29, 4.0, "factory"), (52, 36, 5.0, "Krota"), (72, 36, 5.0, "Vels"),
]
BOXES = [
    (49, 81.5, 75, 86.5, "runway approaches"),  # our airfield, east-west
    (84.2, 64, 87.8, 88, "transport approaches"),  # north-south
    (-20, 45.5, 120, 55, "river"),
    (60.0, -12, 64.0, 26, "serpentine pass"),
    (20, 9.5, 42, 14.5, "fjord"),
    (46.0, 86, 49.0, 104, "west pass"), (60.5, 86, 63.5, 104, "airfield's pass"), (79.5, 86, 82.5, 104, "east pass"),
]


def blocked(gx, gy, r):
    for cx, cy, cr, _ in CIRCLES:
        if math.hypot(gx - cx, gy - cy) < cr + r:
            return True
    for x0, y0, x1, y1, _ in BOXES:
        dx = max(x0 - gx, 0, gx - x1)
        dy = max(y0 - gy, 0, gy - y1)
        if math.hypot(dx, dy) < r:
            return True
    return False


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def zone(gx, gy):
    """(target height m, the way towards the river (x, y)) or None."""
    if gx < 29 or gx > 104 or gy < -4 or gy > 104.5:
        return None
    d = abs(gy - 50.0)
    hy = 520.0 + 1380.0 * smooth(22.0, 50.0, d)
    if gy >= 71:
        return hy, (0.0, -1.0)
    if gy <= 25:
        return hy, (0.0, 1.0)
    if gx >= 88:
        he = 650.0 + 950.0 * smooth(88.0, 101.0, gx)
        he *= 0.65 + 0.35 * smooth(4.0, 16.0, d)
        return he, (-1.0, 0.0)
    return None


def pick_model(h, rng, used):
    if h >= 1150:
        cls = "snow" if rng.random() < 0.85 else "ridge"
    elif h >= 850:
        cls = rng.choices(["ridge", "snow", "green"], [0.55, 0.3, 0.15])[0]
    elif h >= 600:
        cls = rng.choices(["green", "ridge", "low"], [0.7, 0.15, 0.15])[0]
    else:
        cls = rng.choices(["green", "low"], [0.6, 0.4])[0]
    ms = CLASS[cls]
    # (the horn and the wide massif stand out: fewer of them)
    w = [RARE.get(m, 1.0) / (1 + used.get(m, 0)) ** 1.5 for m in ms]
    return rng.choices(ms, w)[0]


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


def layout(seed=7, k_gap=0.6):
    rng = random.Random(seed)
    cands = []
    for _ in range(60000):
        gx, gy = rng.uniform(29, 107), rng.uniform(-8, 108)
        z = zone(gx, gy)
        if z:
            cands.append((gx, gy, z))
    # the high ones first (they take their room), then down to the river
    cands.sort(key=lambda c: -c[2][0] * rng.uniform(0.85, 1.15))
    placed = []
    used = {}
    for gx, gy, (h, toward) in cands:
        m = pick_model(h, rng, used)
        x0, z0, x1, z1, hm = B[m]
        sc = min(max(h * rng.uniform(0.9, 1.1) / hm, SCALE_LIM[0]), SCALE_LIM[1])
        rad = 0.42 * max(x1 - x0, z1 - z0) * sc / 640.0  # grid units
        if blocked(gx, gy, rad * 0.8):
            continue
        # (packed where high; the green ones nearer the river spaced more, the
        # plain showing between them)
        kg = k_gap + 0.3 * (1.0 - smooth(650.0, 1150.0, h))
        if any(math.hypot(gx - p["g"][0], gy - p["g"][1]) < kg * (rad + p["r"]) for p in placed):
            continue
        wx, wz = g2w(gx, gy)
        ring = [ground(wx + math.cos(a) * rad * 640 * 0.7, wz + math.sin(a) * rad * 640 * 0.7) for a in np.linspace(0, math.tau, 9)]
        if ground(wx, wz) < 25 or min(ring) < 15:
            continue  # the sea
        yaw, mirror = orient(m, toward, rng)
        # the site is the model's origin: put the footprint's centre on the spot
        cx, cz = (x0 + x1) / 2 * sc, (z0 + z1) / 2 * sc
        ox, oz = to_world_dir((cx, cz), yaw, mirror)
        placed.append({"m": m, "g": (gx, gy), "r": rad, "scale": sc, "site": (wx - ox, wz - oz),
                       "yaw": yaw, "mirror": mirror, "h": hm * sc})
        used[m] = used.get(m, 0) + 1
    return placed


def specs_text(placed):
    zs = {"s": [], "n": [], "e": []}
    for p in placed:
        gy = p["g"][1]
        zs["s" if gy >= 71 else "n" if gy <= 25 else "e"].append(p)
    lines = []
    names = {"s": "the south", "n": "the north", "e": "the east ridge"}
    for z in "sne":
        lines.append("\t# %s (%d)" % (names[z], len(zs[z])))
        for i, p in enumerate(sorted(zs[z], key=lambda p: (p["g"][0], p["g"][1]))):
            mir = ', "mirror": true' if p["mirror"] else ""
            lines.append('\t{"id": "%s%d", "mesh": "%s", "scale": %.0f.0, "site": Vector2(%.1f, %.1f), "yaw": %.2f%s}, # ~%d m'
                         % (z, i + 1, p["m"], p["scale"], p["site"][0], p["site"][1], p["yaw"], mir, p["h"]))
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
    for cx, cy, r, n in CIRCLES:
        a, b = P(cx - r, cy - r), P(cx + r, cy + r)
        d.ellipse([a, b], outline=(255, 0, 255), width=2)
        d.text(P(cx + r, cy), n, fill=(90, 0, 90), font=font)
    col = {"snow": (255, 255, 255), "ridge": (150, 100, 70), "green": (40, 120, 40), "low": (170, 160, 90)}
    kind = {m: k for k, ms in CLASS.items() for m in ms}
    for p in sorted(placed, key=lambda p: p["h"]):
        x0, z0, x1, z1, _ = B[p["m"]]
        sc = p["scale"]
        pts = []
        for a, b in ((x0, z0), (x1, z0), (x1, z1), (x0, z1)):
            ox, oz = to_world_dir((a * sc, b * sc), p["yaw"], p["mirror"])
            wx, wz = p["site"][0] + ox, p["site"][1] + oz
            pts.append(P((wx + 32000) / 640, (wz + 32000) / 640))
        d.polygon(pts, fill=col[kind[p["m"]]], outline=(0, 0, 0))
    d.rectangle([P(0, 0), P(100, 100)], outline=(255, 0, 0), width=2)
    can.save(path)


if __name__ == "__main__":
    seed = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 7
    placed = layout(seed)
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
        keep = "\n".join(['\tVector3(%.1f, %.1f, %.1f), # %s' % (*g2w(cx, cy), r * 640.0, n) for cx, cy, r, n in CIRCLES])
        s = re.sub(r"(const KEEP_CIRCLES := \[\n).*?(\n\])", lambda mo: mo.group(1) + keep + mo.group(2), s, flags=re.S)
        keep = "\n".join(['\tRect2(%.1f, %.1f, %.1f, %.1f), # %s' % (*g2w(x0, y0), (x1 - x0) * 640.0, (y1 - y0) * 640.0, n) for x0, y0, x1, y1, n in BOXES])
        s = re.sub(r"(const KEEP_BOXES := \[\n).*?(\n\])", lambda mo: mo.group(1) + keep + mo.group(2), s, flags=re.S)
        open(f, "w").write(s)
        print("written")
