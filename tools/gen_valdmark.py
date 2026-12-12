#!/usr/bin/env python3
"""The Valdmark campaign map's heightmap, laid out by docs/campaign/MAP_SPEC.md.

Run by tools/bake_valdmark.gd (which saves the result as Godot resources);
by hand:  python3 tools/gen_valdmark.py <out_dir>

Grid: MAP_SPEC's 0..100 is the 64 x 64 km battle area (1 unit = 640 m),
x east, y south (world +z). The heightmap covers 80 x 80 km (8 km past
every edge) at HN texels, 31.25 m apart. Heights are metres, the water
plane is at WATER_Y.

Steps: the mountains alone (ridged noise, zone masks) -> shape() lays the
sea, coast, fjord, liman, river valley and gorge, the plains, flat sites,
the pass, the Stone Tooth and its gorges, Wolf Ravine -> droplet erosion
(tools/terrain_erode.c) -> shape() again, so everything the missions need
is exact while the mountains keep their eroded look.

Writes height.f32 (HN*HN float32) and feat.u8 (FN*FN RGBA):
  R  distance to the river's centre line / 10 m (255 = far)
  G  the river's half width / 4 m
  B  open water in the river (0 = frozen solid, 255 = open channel)
  A  sea fog (the north-west fog bank and the fjord)
"""
import os
import subprocess
import sys

import numpy as np

HN = 2560
TOTAL = 80000.0
CELL = TOTAL / HN
FN = 1280
WATER_Y = 60.0
G = 640.0  # metres per MAP_SPEC unit
SEED = 21


def grid_axes(n):
    """World x / z of texel centres and the same in MAP_SPEC units."""
    w = -TOTAL / 2 + (np.arange(n) + 0.5) * TOTAL / n
    return w, (w + 32000.0) / G


def wx(g):
    return -32000.0 + g * G


# ------------------------------------------------------------------ noise

class Perlin:
    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        p = rng.permutation(256)
        self.p = np.concatenate([p, p]).astype(np.int32)
        a = rng.random(256) * 2 * np.pi
        self.g = np.stack([np.cos(a), np.sin(a)], 1)

    def __call__(self, x, y):
        xi = np.floor(x).astype(np.int32)
        yi = np.floor(y).astype(np.int32)
        xf = x - xi
        yf = y - yi
        xi &= 255
        yi &= 255
        u = xf * xf * xf * (xf * (xf * 6 - 15) + 10)
        v = yf * yf * yf * (yf * (yf * 6 - 15) + 10)
        p, g = self.p, self.g

        def dot(ix, iy, dx, dy):
            h = p[p[ix] + iy] & 255
            return g[h, 0] * dx + g[h, 1] * dy

        n00 = dot(xi, yi, xf, yf)
        n10 = dot(xi + 1, yi, xf - 1, yf)
        n01 = dot(xi, yi + 1, xf, yf - 1)
        n11 = dot(xi + 1, yi + 1, xf - 1, yf - 1)
        a = n00 + u * (n10 - n00)
        b = n01 + u * (n11 - n01)
        return (a + v * (b - a)) * 1.41  # ~ -1..1


def fbm(noise, x, y, octaves, gain=0.5, lac=2.0):
    s = np.zeros_like(x)
    amp, f, norm = 1.0, 1.0, 0.0
    for i in range(octaves):
        s += amp * noise(x * f + i * 17.3, y * f - i * 9.1)
        norm += amp
        amp *= gain
        f *= lac
    return s / norm


def ridged(noise, x, y, octaves):
    """Ridged multifractal, 0..1: sharp crests, the finer octaves riding on
    the higher ground."""
    s = np.zeros_like(x)
    w = np.ones_like(x)
    amp, f, norm = 1.0, 1.0, 0.0
    for i in range(octaves):
        r = 1.0 - np.abs(noise(x * f + i * 31.7, y * f + i * 7.3))
        r = r * r
        s += r * amp * w
        w = np.clip(r * 1.6, 0, 1)
        norm += amp
        amp *= 0.5
        f *= 2.03
    return s / norm


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ paths

def catmull(pts, per=24):
    """A smooth curve through the points (MAP_SPEC units) -> world metres."""
    p = np.array([[wx(a), wx(b)] for a, b in pts], float)
    p = np.vstack([p[0] * 2 - p[1], p, p[-1] * 2 - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, per, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(p[-2])
    return np.array(out)


def path_dist(X, Z, path, extra=None, coarse=4):
    """path_dist_full on every `coarse`-th texel, bilinearly upsampled."""
    if coarse <= 1 or X.shape[0] % coarse:
        return path_dist_full(X, Z, path, extra)
    c = coarse
    xs, zs = X[0, c // 2::c], Z[c // 2::c, 0]
    r = path_dist_full(X[c // 2::c, c // 2::c], Z[c // 2::c, c // 2::c], path, extra)
    return tuple(None if a is None else upsample(a, xs, zs, X[0], Z[:, 0]) for a in r)


def upsample(a, xs, zs, xf, zf):
    fx = np.clip((xf - xs[0]) / (xs[1] - xs[0]), 0, len(xs) - 1.000001)
    fz = np.clip((zf - zs[0]) / (zs[1] - zs[0]), 0, len(zs) - 1.000001)
    ix, iz = fx.astype(int), fz.astype(int)
    tx, tz = (fx - ix)[None, :], (fz - iz)[:, None]
    a00 = a[np.ix_(iz, ix)]
    a10 = a[np.ix_(iz, ix + 1)]
    a01 = a[np.ix_(iz + 1, ix)]
    a11 = a[np.ix_(iz + 1, ix + 1)]
    return (a00 * (1 - tx) + a10 * tx) * (1 - tz) + (a01 * (1 - tx) + a11 * tx) * tz


def path_dist_full(X, Z, path, extra=None):
    """Distance from every point to a polyline, and the position along it
    (0..1) of the nearest point. `extra` (per vertex) is interpolated too."""
    d = np.full(X.shape, np.inf)
    s = np.zeros(X.shape)
    e = np.zeros(X.shape) if extra is not None else None
    seg = np.linalg.norm(np.diff(path, axis=0), axis=1)
    acc = np.concatenate([[0], np.cumsum(seg)])
    L = acc[-1]
    # only look near the path's bounding box (plus a margin) for speed
    for i in range(len(path) - 1):
        a, b = path[i], path[i + 1]
        ab = b - a
        t = np.clip(((X - a[0]) * ab[0] + (Z - a[1]) * ab[1]) / max(ab @ ab, 1e-9), 0, 1)
        dx = X - (a[0] + ab[0] * t)
        dz = Z - (a[1] + ab[1] * t)
        di = np.sqrt(dx * dx + dz * dz)
        m = di < d
        d[m] = di[m]
        s[m] = (acc[i] + seg[i] * t[m]) / L
        if extra is not None:
            e[m] = extra[i] + (extra[i + 1] - extra[i]) * t[m]
    return d, s, e


# MAP_SPEC 3: the river Siver from the east edge to its mouth, through the
# three bridges, the pontoon and both ice fields (MAP_SPEC 3, 5)
RIVER = [(113, 53.5), (106, 52.2), (100, 52.0), (96, 51.2), (92, 51.8), (88.5, 51.0),
         (85, 50.2), (82, 49.6), (80, 50.0), (77, 51.3), (74.5, 51.7), (72, 51.35),
         (68.5, 51.6), (65, 52.0), (61.5, 50.8), (58, 49.0), (54, 50.2), (50, 51.0),
         (46.5, 50.6), (43, 49.6), (39.5, 50.4), (35, 50.6), (31.5, 50.2), (28.5, 50.0)]
BRIDGES = [(50, 51), (65, 52), (80, 50)]
ICE_FIELDS = [(72, 51.5), (43, 49.5)]  # MAP_SPEC points 14, 15: wide flat ice
# the gorge through the eastern ridge (x 88..100): narrow and deep
GORGE_X = (86.5, 101.0)
# Cold Harbour's liman: the mouth widens south along the coast to the port
LIMAN = [(30.6, 50.3), (32.2, 51.6), (33.3, 53.8), (33.9, 56.0), (34.2, 57.9)]
HARBOUR = (34, 58)
# the spit between the liman and the sea, open at the river mouth
SPIT = [(29.8, 52.0), (30.0, 54.0), (30.4, 56.2), (31.2, 58.6), (31.0, 60.5)]
# the fjord from the sea to the Citadel's cliff, the fog runs up it
FJORD = [(21.5, 14.8), (24.5, 13.0), (27.0, 14.2), (29.5, 12.6), (31.6, 12.6), (33.6, 13.1), (35.6, 11.6), (38.2, 11.9)]
CITADEL = (40, 12)
# the pass (serpentine) through Korven's mountains
PASS = [(62.5, 25.5), (62, 22.5), (61.2, 19.5), (61.6, 16), (60.5, 11)]
PASS_PT = (62, 21)
STONE_TOOTH = (91, 29)
# (both winding; inside the trial area they follow its own valleys, see
# PATCH_MAIN and PATCH_BRANCHES, so the two reliefs agree)
TOOTH_GORGES = [
    [(88.6, 49.0), (89.7, 47.3), (88.9, 45.6), (89.8, 44.2), (89.4, 42.6), (90.1, 40.9), (90.9, 39.4), (90.2, 38.2),
     (89.3, 37.3), (89.8, 36.0), (91.2, 35.3), (91.9, 34.1), (91.2, 32.9), (90.3, 32.0), (90.8, 30.9)],
    [(94.0, 49.5), (93.0, 47.6), (94.0, 45.6), (92.9, 43.4), (93.9, 41.2), (93.1, 38.9), (91.9, 38.6), (90.9, 39.4)],
]
WOLF_RAVINE = [(80.4, 45.8), (81.6, 44.9), (82.2, 43.6), (83.6, 43.0), (84.2, 41.8), (85.6, 41.2), (86.4, 40.0), (87.8, 39.4)]
# flat ground for what stage 2 puts there: (centre, radius m, height or None)
# (sized to the object, irregular: see flat_k)
FLATS = [
    ((55, 66), 1400, None),    # the capital
    ((52, 36), 900, None),     # Krota airfield
    ((72, 36), 1050, None),    # Vels base
    ((62, 29), 700, None),     # the factory
    ((86, 76), 800, 330.0),    # the transport's airfield, east foothills
    ((84, 32), 550, None),     # the convoy road, north of the ravine
]


def flat_k(n, X, Z, c, r, a=0.85, b=1.35):
    """How flat a site keeps the ground (1 inside .. 0 outside): an
    irregular blob a little longer one way, its edge wandering (it follows no
    circle), r its rough radius."""
    ang = (c[0] * 12.9898 + c[1] * 78.233) % np.pi
    dx, dz = X - wx(c[0]), Z - wx(c[1])
    u = dx * np.cos(ang) + dz * np.sin(ang)
    v = -dx * np.sin(ang) + dz * np.cos(ang)
    d = np.hypot(u, v * 1.25) + r * 0.2 * fbm(n, X / (r * 1.1) + c[0], Z / (r * 1.1) - c[1], 2)
    return 1.0 - smooth(r * a, r * b, d)
# our airfield's valley: from the plain (y 72) south into the mountains
AIR_VALLEY = [(60.5, 68.5), (61.8, 73), (63.4, 77), (62.2, 81), (62, 84), (62.8, 87.5)]
AIRFIELD = (62, 84)


# the airfield's site (scripts/airfield.gd SITE: the artist's plan,
# docs/concepts/airfield/airfield_plan.png, at real scale): its centre on the
# grid; local x east, z south (m). The runway east-west, 1100 m, at z 67..151;
# the hangars, the HQ and the rest north of it, revetments south; a track
# round it all (x -620..620, z -262..262).
AIR_SITE = (62.2, 84.0)
AIR_HALF = (640.0, 280.0)


def airfield_clear(n, X, Z):
    """Our airfield's clearing, 1 inside (no firs): the site inside its
    track, with ragged edges; outside it the forest as the plan has it."""
    dx = X - wx(AIR_SITE[0])
    dz = Z - wx(AIR_SITE[1])
    wob = 40.0 * fbm(n, X / 260.0 + 13, Z / 260.0 - 4, 2) + 18.0 * fbm(n, X / 70.0, Z / 70.0 + 9, 2)

    def rect(cx, cz, hx, hz):
        return np.maximum(np.abs(dx - cx) - hx, np.abs(dz - cz) - hz)
    d = np.minimum.reduce([
        rect(0.0, 0.0, AIR_HALF[0] - 10.0, AIR_HALF[1] - 10.0),
        rect(-800.0, 109.0, 200.0, 70.0),  # the approaches past both runway ends
        rect(800.0, 109.0, 200.0, 70.0),
    ])
    return 1.0 - smooth(-10.0, 25.0, d + wob)


# fir clumps inside the airfield's track (the plan's: behind the buildings,
# by the far revetments), local (x, z, radius) from the site's centre
AIR_CLUMPS = [(-260.0, -245.0, 30.0), (40.0, -235.0, 30.0), (250.0, -240.0, 30.0),
              (-470.0, 225.0, 35.0), (0.0, 235.0, 30.0), (430.0, 230.0, 35.0)]


def airfield_woods(n, X, Z):
    """The plan's woods close round the airfield (1 forest): a belt from
    just outside the clearing out to ~380 m, broken by a few glades, and
    the clumps inside the track; 0 elsewhere."""
    dx = X - wx(AIR_SITE[0])
    dz = Z - wx(AIR_SITE[1])
    wob = 40.0 * fbm(n, X / 260.0 + 13, Z / 260.0 - 4, 2) + 18.0 * fbm(n, X / 70.0, Z / 70.0 + 9, 2)

    def rect(cx, cz, hx, hz):
        return np.maximum(np.abs(dx - cx) - hx, np.abs(dz - cz) - hz)
    d = np.minimum.reduce([
        rect(0.0, 0.0, AIR_HALF[0] - 10.0, AIR_HALF[1] - 10.0),
        rect(-800.0, 109.0, 200.0, 70.0),
        rect(800.0, 109.0, 200.0, 70.0),
    ]) + wob
    glade = smooth(-0.25, -0.1, fbm(n, X / 180.0 + 61, Z / 180.0 - 17, 2))
    belt = smooth(25.0, 45.0, d) * (1.0 - smooth(300.0, 420.0, d + 60.0 * fbm(n, X / 500.0, Z / 500.0 + 5, 2))) * glade
    cl = np.zeros_like(X)
    for (cx, cz, r) in AIR_CLUMPS:
        dd = np.hypot(dx - cx, dz - cz) + 10.0 * fbm(n, X / 30.0 + cx, Z / 30.0 + cz, 2)
        cl = np.maximum(cl, 1.0 - smooth(r - 8.0, r + 4.0, dd))
    return np.maximum(belt, cl)


def airfield_flat(n, X, Z):
    """How flat the airfield keeps the ground (1 on the site, 0 beyond its
    margin)."""
    dx = np.abs(X - wx(AIR_SITE[0]))
    dz = np.abs(Z - wx(AIR_SITE[1]))
    d = np.maximum(dx - AIR_HALF[0] - 60.0, dz - AIR_HALF[1] - 40.0)
    return 1.0 - smooth(0.0, 220.0, d + 30.0 * fbm(n, X / 400.0 - 3, Z / 400.0 + 1, 2))


# open sea points that must stay well offshore
SEA_POINTS = [(8, 28), (14, 60), (24, 53)]


def coast_gx(gy, n):
    """The coastline's x (MAP_SPEC units) at each row: wavy around 30, a
    bit further out in the north so the fjord and the fog bank fit."""
    z = np.zeros_like(gy)
    c = 30.0 + 6.0 * n(gy / 16.0, z + 3.3) + 2.6 * n(gy / 5.0, z + 8.1) + 0.9 * n(gy / 1.5, z + 1.7)
    # pinned by the river mouth (x 30, y 50) and the liman's shore west of
    # Cold Harbour, so the liman opens to the sea and the port is inland
    k = np.exp(-((gy - 54.0) / 7.0) ** 2)
    return c + (28.8 + 0.5 * n(gy / 1.5, z + 1.7) - c) * k


# ------------------------------------------------------------------ build

class Map:
    def __init__(self):
        self.x, self.gx = grid_axes(HN)
        self.X, self.Z = np.meshgrid(self.x, self.x)
        self.GX, self.GY = np.meshgrid(self.gx, self.gx)
        n = Perlin(SEED)
        self.n = n
        print("gen: paths")
        self.river = catmull(RIVER, 20)
        # natural meanders on top of the spline, pinned at the bridges, the
        # pontoon and the ice fields (MAP_SPEC places those exactly)
        tang = np.gradient(self.river, axis=0)
        nrm = np.stack([-tang[:, 1], tang[:, 0]], 1) / np.linalg.norm(tang, axis=1)[:, None]
        pins = BRIDGES + ICE_FIELDS + [(58, 49)]
        off = 260.0 * n(self.river[:, 0] / 1700.0, self.river[:, 1] / 1700.0 + 4.0) + 90.0 * n(self.river[:, 0] / 500.0, self.river[:, 1] / 500.0 - 2.0)
        for pp in pins:
            off *= smooth(300.0, 1800.0, np.hypot(self.river[:, 0] - wx(pp[0]), self.river[:, 1] - wx(pp[1])))
        off *= 1.0 - 0.8 * smooth(wx(GORGE_X[0] - 1.0), wx(GORGE_X[0] + 1.0), self.river[:, 0])  # the gorge holds it
        self.river = self.river + nrm * off[:, None]
        rw = []
        for p in self.river:
            g = ((p[0] + 32000) / G, (p[1] + 32000) / G)
            # (PROMPT_ART_DIRECTION 4.1: three times as wide as it was,
            # 900..1500 m across; these are half-widths)
            w = 560.0 + 130.0 * np.sin(p[0] / 2300.0) + 40.0 * np.sin(p[0] / 900.0 + 1.0)
            # the gorge through the eastern ridge stays narrow (MAP_SPEC),
            # the river closing into it over a kilometre or so
            gk = smooth(GORGE_X[0] - 1.8, GORGE_X[0] + 0.2, g[0]) * (1.0 - smooth(GORGE_X[1] - 0.2, GORGE_X[1] + 1.8, g[0]))
            w = w + (62.0 + 10 * np.sin(p[0] / 700.0) - w) * gk
            for ice in ICE_FIELDS:
                w = max(w, 800.0 * (1 - smooth(900, 2200, np.hypot(p[0] - wx(ice[0]), p[1] - wx(ice[1])))))
            w = max(w, 560 + 400 * (1 - smooth(0, 2500, p[0] - wx(29))))  # the mouth widens
            # narrows at the three bridges (about 500 m of water) and the
            # pontoon (about 600 m): necks in the wide river (after the
            # mouth's floor, which held every width at 560 m or more)
            for b, bw in [(BRIDGES[0], 270.0), (BRIDGES[1], 270.0), (BRIDGES[2], 270.0), ((58, 49), 325.0)]:
                w = w - max(w - bw, 0.0) * (1.0 - smooth(350, 1500, np.hypot(p[0] - wx(b[0]), p[1] - wx(b[1]))))
            rw.append(w)
        self.rw_v = np.array(rw)
        self.rd, self.rs, self.rw = path_dist(self.X, self.Z, self.river, self.rw_v)
        self.ld, self.ls, _ = path_dist(self.X, self.Z, catmull(LIMAN, 16))
        self.fd, self.fs, _ = path_dist(self.X, self.Z, catmull(FJORD, 16))
        self.sd, _, _ = path_dist(self.X, self.Z, catmull(SPIT, 16))
        self.pd, self.ps, _ = path_dist(self.X, self.Z, catmull(PASS, 16))
        self.av, self.avs, _ = path_dist(self.X, self.Z, catmull(AIR_VALLEY, 16))
        self.wd, self.ws, _ = path_dist(self.X, self.Z, catmull(WOLF_RAVINE, 16))
        self.gd = []
        for g in TOOTH_GORGES:
            self.gd.append(path_dist(self.X, self.Z, catmull(g, 16))[:2])
        self.cx = coast_gx(self.GY, n)
        self.coast_t = (self.GX - self.cx) * G / 900.0  # < 0 at sea
        self.lownoise = fbm(n, self.X / 6000.0 + 40, self.Z / 6000.0, 3)
        self.mass = 0.5 + 0.5 * fbm(n, self.X / 11000.0 - 20, self.Z / 11000.0 + 5, 2)

    def mountains(self):
        """Ridged mountains, scaled by the MAP_SPEC zones: Valdmark's south
        range, Korven's north range, the eastern ridge between them."""
        n = self.n
        print("gen: mountains")
        warp = 900.0
        qx = self.X + warp * fbm(n, self.X / 7000.0 + 3, self.Z / 7000.0, 2)
        qz = self.Z + warp * fbm(n, self.X / 7000.0 - 9, self.Z / 7000.0 + 4, 2)
        r = ridged(n, qx / 8200.0, qz / 8200.0, 7)
        m = self.mass
        # zone edges wander a lot (big bays of plain running into the
        # ranges, spurs of the ranges out into the plain), never ruler straight
        jy = 13.0 * fbm(n, self.X / 16000.0 + 70, self.Z / 16000.0, 3) + 3.5 * fbm(n, self.X / 4000.0, self.Z / 4000.0 + 33, 2)
        jx = 10.0 * fbm(n, self.X / 16000.0 - 70, self.Z / 16000.0, 3) + 3.0 * fbm(n, self.X / 4000.0 + 21, self.Z / 4000.0, 2)
        gx, gy = self.GX + jx, self.GY + jy
        south = smooth(65.0, 79.0, gy) * smooth(24, 34, gx)
        north = smooth(29.0, 15.0, gy)
        east = smooth(85.0, 93.0, gx)
        # the Stone Tooth's massif: the ridge stands highest round it, so its
        # gorges run deep between walls
        massif = 1.0 - smooth(4000.0, 9000.0, np.hypot(self.X - wx(STONE_TOOTH[0]), (self.Z - wx(STONE_TOOTH[1] + 7.0)) * 0.6))
        east = np.maximum(east, massif)
        amp = np.maximum.reduce([south * 3000.0, north * 3400.0, east * (2500.0 + 900.0 * massif)])
        # (the ridges right round the Stone Tooth lower: the peak stands
        # well above its neighbours)
        near = 1.0 - smooth(3500.0, 8000.0, np.hypot(self.X - wx(STONE_TOOTH[0]), self.Z - wx(STONE_TOOTH[1])))
        amp = amp * (1.0 - 0.45 * near)
        mm = np.maximum.reduce([south, north, east])
        self.mm = mm
        # foothills: rolling ridges that grow into the ranges
        foot = ridged(n, qx / 3800.0 + 5, qz / 3800.0, 4)
        roll = ridged(n, qx / 5200.0 - 13, qz / 5200.0 + 2, 3)
        hills = 70.0 * (0.5 + 0.5 * self.lownoise) + 120.0 * roll * roll + 420.0 * smooth(0.0, 0.6, mm) * foot
        # (step 3) the foothills reach far out towards the river in spurs,
        # the plains are never bare: hills, ridges, low rocky heights
        jy2 = 1.4 * jy
        spur = np.maximum(smooth(51.0, 66.0, self.GY + jy2), smooth(45.0, 30.0, self.GY + jy2)) * smooth(24.0, 34.0, gx)
        spur *= smooth(0.35, 0.6, 0.5 + 0.5 * fbm(n, self.X / 9000.0 + 17, self.Z / 9000.0 - 3, 2) + 0.25 * smooth(0.0, 0.5, mm))
        ridge = ridged(n, qx / 2600.0 + 44, qz / 2600.0 - 9, 4)
        rocky = smooth(0.62, 0.8, 0.5 + 0.5 * fbm(n, self.X / 5200.0 - 61, self.Z / 5200.0 + 13, 3)) * ridged(n, qx / 1100.0 + 2, qz / 1100.0 + 71, 3)
        plain = 1.0 - smooth(0.2, 0.7, mm)
        hills = hills + 520.0 * spur * np.power(foot, 1.3) + plain * (90.0 * ridge * ridge + 230.0 * rocky * rocky)
        # (step 3 fix) the ranges as high and rocky as round the Stone Tooth
        # all along: the mass noise only varies them a little
        h = 100.0 + hills + amp * (0.5 + 0.5 * m) * np.power(r, 1.35) * smooth(0.12, 0.85, mm) ** 1.5
        return h

    def shape(self, base):
        """Everything MAP_SPEC places, laid over the mountains."""
        X, Z, GX, GY = self.X, self.Z, self.GX, self.GY
        n = self.n
        h = base.copy()
        fine = fbm(n, X / 1500.0 + 11, Z / 1500.0, 2)

        # the plains (y 24..46 north, 54..72 south): low rolling snowfields
        h = np.maximum(h + 18.0 * fine * (1.0 - self.mm), 70.0)

        # flat sites (towns, airfields, the factory)
        for (c, r, fh) in FLATS:
            k = flat_k(n, X, Z, c, r, 0.85, 1.6)
            tgt = fh if fh is not None else float(np.median(h[k > 0.99]))
            h = h + (tgt + 4.0 * fine - h) * k

        # our airfield's valley: flat floor rising gently from the plain
        floor = 150.0 + 260.0 * smooth(0.0, 0.75, self.avs)
        vw = 520.0 + 220.0 * fbm(n, X / 3000.0 + 7, Z / 3000.0, 2)
        k = 1.0 - smooth(vw, vw + 1500.0, self.av)
        h = h + (floor + 6.0 * fine - h) * k

        # the pass: a saddle through Korven's range, ~950 m at the top
        prof = 260.0 + 700.0 * np.exp(-((self.ps - 0.38) / 0.22) ** 2) + 300.0 * smooth(0.6, 1.0, self.ps)
        k = 1.0 - smooth(1300.0, 3200.0, self.pd)
        h = np.minimum(h, h + (prof + 40.0 * fine - h) * k)

        # the Stone Tooth: a spike of a peak, ~3300 m
        d = np.hypot(X - wx(STONE_TOOTH[0]), Z - wx(STONE_TOOTH[1]))
        arms = ridged(n, X / 1400.0 + 3, Z / 1400.0 - 8, 3)
        tooth = 3350.0 * np.clip(1.0 - d / 3000.0, 0, 1) ** 1.8 * (0.62 + 0.38 * arms) + 120.0 * fine
        h = np.maximum(h, tooth)
        # its gorges from the south: narrow, floor far below the walls
        for gd, gs in self.gd:
            gfloor = 200.0 + 300.0 * gs
            k = 1.0 - smooth(130.0, 420.0, gd)
            h = np.minimum(h, h + (gfloor + 10.0 * fine - h) * k)

        # Wolf Ravine: a gully cut into the plain, a road along its floor
        k = 1.0 - smooth(70.0, 170.0, self.wd)
        cut = 75.0 * k * smooth(0.0, 0.08, self.ws) * smooth(1.0, 0.92, self.ws)
        h = np.where(cut > 0, np.maximum(h - cut, np.minimum(h, 90.0 + 4.0 * fine)), h)

        # the river: a flat floodplain, a gorge through the ridge, the bed
        gx_r = GX
        in_gorge = smooth(GORGE_X[0] - 1.5, GORGE_X[0] + 1.0, gx_r)
        fp = 72.0 + 4.0 * fine
        w_plain = 450.0 + 250.0 * self.lownoise
        k_plain = 1.0 - smooth(w_plain, w_plain + 1600.0, self.rd)
        # (step 3) stretches where the river runs between rocky banks: no
        # floodplain, the land stands in cliffs at the water's edge - not at
        # the bridges, the pontoon, the ice fields or the mouth
        rb = smooth(0.15, 0.35, fbm(n, self.rs * 22.0, self.rs * 0.0 + 5.0, 2) + 0.3 * self.lownoise)
        for pp in BRIDGES + ICE_FIELDS + [(58, 49), HARBOUR]:
            rb = rb * smooth(1500.0, 3200.0, np.hypot(X - wx(pp[0]), Z - wx(pp[1])))
        rb = rb * smooth(wx(36.0), wx(40.0), X)
        k_plain = k_plain * (1.0 - rb * smooth(self.rw + 30.0, self.rw + 120.0, self.rd))
        k_gorge = 1.0 - smooth(self.rw + 140.0, self.rw + 520.0, self.rd)
        kv = k_plain * (1.0 - in_gorge) + k_gorge * in_gorge
        h = h + (fp - h) * kv
        cliff = (50.0 + 70.0 * (0.5 + 0.5 * fine)) * smooth(self.rw - 10.0, self.rw + 50.0, self.rd) * (1.0 - smooth(self.rw + 700.0, self.rw + 1600.0, self.rd))
        h = np.maximum(h, h + (fp + cliff - h) * rb * (1.0 - in_gorge) * (1.0 - smooth(self.rw + 200.0, self.rw + 900.0, self.rd)))
        bed = WATER_Y - 14.0 * (1.0 - (self.rd / np.maximum(self.rw, 1.0)) ** 2)
        bank = 1.0 - smooth(self.rw * 0.85, self.rw * 1.15, self.rd)
        h = h + (np.minimum(h, bed) - h) * bank

        # the liman at the mouth: wide shallow water, deeper channel to the port
        # (its shore ragged: bays, points, shoals and a few rocks)
        lw = 1250.0 - 500.0 * self.ls
        ldn = self.ld + 0.8 * lw * fbm(n, X / 1900.0 + 31, Z / 1900.0 - 7, 3) + 160.0 * fbm(n, X / 520.0, Z / 520.0 + 2, 2)
        depth = 22.0 + 20.0 * (1.0 - smooth(0.0, 0.6, ldn / lw))
        shoal = smooth(0.25, 0.45, fbm(n, X / 700.0 - 13, Z / 700.0 + 41, 2)) * smooth(0.3, 0.7, ldn / lw)
        depth = depth * (1.0 - 0.9 * shoal)
        k = 1.0 - smooth(lw * 0.8, lw * 1.05, ldn)
        h = h + (np.minimum(h, WATER_Y - depth) - h) * k
        # the harbour shore: a low flat quay
        d = np.hypot(X - wx(HARBOUR[0] + 1.3), Z - wx(HARBOUR[1]))
        k = (1.0 - smooth(500.0, 1300.0, d)) * (h > WATER_Y - 2)
        h = h + (75.0 - h) * k

        # the spit (пересип) between the liman and the sea: low sand, open
        # only at the river mouth
        sw = 330.0 + 330.0 * fbm(n, X / 1500.0 - 3, Z / 1500.0 + 23, 2)
        spit = 1.0 - smooth(sw, sw + 200.0, self.sd + 90.0 * fine + 110.0 * fbm(n, X / 420.0 + 4, Z / 420.0, 2))
        # (low sand, here and there a rocky knoll)
        knob = 30.0 * smooth(0.3, 0.55, fbm(n, X / 600.0 + 77, Z / 600.0 - 5, 2))
        h = h + (np.maximum(h, 68.0 + 3.0 * fine + knob) - h) * spit
        self.coast_t = np.maximum(self.coast_t, spit * 1.2 - 0.2)
        # the sea west of the wavy coast: cliffs where the ranges meet it,
        # low shores along the plains, a shelf, a few islets offshore
        t = self.coast_t
        land = smooth(-0.15, 1.0, t)
        sea = WATER_Y - 40.0 - 440.0 * smooth(0.0, 6.0, -t)
        h = sea + (h - sea) * land
        isle = (fbm(n, X / 2200.0 + 5, Z / 2200.0 - 5, 3) - 0.5) * 2600.0 * smooth(-1.0, -2.5, t) * smooth(-11.0, -5.0, t)
        h = np.maximum(h, np.minimum(isle, 220.0 + 60.0 * fine))
        for p in SEA_POINTS:  # open water where the sea missions fly
            d = np.hypot(X - wx(p[0]), Z - wx(p[1]))
            # (offshore only: the spit and the shores stay)
            w = (1.0 - smooth(2500.0, 8000.0, d)) * smooth(-1.5, -3.0, t)
            h = h + (np.minimum(h, WATER_Y - 200.0) - h) * w * w * (3.0 - 2.0 * w)

        # the fjord: deep, steep-walled, from the sea to the Citadel's rock
        # (wide at the sea, narrowing to the Citadel, its shores ragged; not
        # cut into the sea floor past the coast: no trench out to sea)
        fw = 900.0 - 640.0 * smooth(0.0, 1.0, self.fs) + 110.0 * fbm(n, X / 1300.0 + 3, Z / 1300.0 - 8, 3)
        k = (1.0 - smooth(fw, fw + 260.0, self.fd)) * smooth(WATER_Y - 12.0, WATER_Y + 8.0, h)
        h = h + (np.minimum(h, WATER_Y - 120.0 + 50.0 * self.fs) - h) * k
        # the Citadel: a flat rock top at the fjord's end, cliffs to the water,
        # Korven's mountains behind it
        d = np.hypot(X - wx(CITADEL[0]), Z - wx(CITADEL[1]))
        k = 1.0 - smooth(650.0, 760.0, d)
        h = h + (420.0 + 3.0 * fine - h) * k
        # (the rock behind rises at least a little above the walls)
        k = (1.0 - smooth(760.0, 2600.0, d)) * smooth(650.0, 800.0, d) * smooth(wx(CITADEL[0]) - 300, wx(CITADEL[0]) + 400, X)
        h = np.maximum(h, h + (560.0 + 700.0 * smooth(760.0, 2600.0, d) - h) * k * smooth(0.0, 0.25, k))

        return h

    def features(self, h):
        """The shader's feature map (see the module doc)."""
        step = HN // FN
        sl = (slice(step // 2, None, step), slice(step // 2, None, step))
        X, Z = self.X[sl], self.Z[sl]
        rd = self.rd[sl]
        rw = self.rw[sl]
        n = self.n
        R = np.clip(rd / 10.0, 0, 255)
        Gc = np.clip(rw / 4.0, 0, 255)
        # open water: near the bridges, the gorge (fast water), the mouth;
        # solid ice on the two ice fields; elsewhere a channel here and there
        op = smooth(0.45, 0.7, 0.5 + 0.5 * fbm(n, X / 3000.0, Z / 3000.0 + 50, 2)) * 0.6
        for b in BRIDGES:
            op = np.maximum(op, 1.0 - smooth(500.0, 1400.0, np.hypot(X - wx(b[0]), Z - wx(b[1]))))
        op = np.maximum(op, smooth(GORGE_X[0], GORGE_X[0] + 3, self.GX[sl]) * 0.8)
        op = np.maximum(op, 1.0 - smooth(wx(30.5), wx(33.0), X))
        for p in ICE_FIELDS:
            op = op * smooth(1100.0, 2200.0, np.hypot(X - wx(p[0]), Z - wx(p[1])))
        B = op * 255
        # sea fog: the north-west bank (x 0..30, y 0..16) and up the fjord
        gx, gy = self.GX[sl], self.GY[sl]
        jag = 1.2 * fbm(n, X / 4000.0 + 9, Z / 4000.0, 2)
        # (its edges fading over ~5 km of open sea: a short fade drew a dark arc
        # across the water)
        fog = smooth(34.0, 25.5, gx + jag) * smooth(21.0, 12.5, gy + jag)
        fog = np.maximum(fog, (1.0 - smooth(500.0, 1500.0, self.fd[sl])) * smooth(1.0, 0.85, self.fs[sl]))
        A = fog * 255
        return np.stack([R, Gc, B, A], -1).round().astype(np.uint8)

    def trees(self, h):
        """Fir density 0..255 (FN x FN): woods on the lower slopes and the
        valley floors, thick along the river, single trees among the fields;
        none above the tree line, on cliffs, on water or on the flat sites."""
        step = HN // FN
        sl = (slice(step // 2, None, step), slice(step // 2, None, step))
        X, Z = self.X[sl], self.Z[sl]
        n = self.n
        gz, gx = np.gradient(h, CELL)
        ny = (1.0 / np.sqrt(1.0 + gx * gx + gz * gz))[sl]
        hh = h[sl]
        mass = 0.5 + 0.5 * fbm(n, X / 2600.0 + 31, Z / 2600.0 - 7, 3)
        clump = 0.5 + 0.5 * fbm(n, X / 700.0 - 3, Z / 700.0 + 19, 2)
        wood = smooth(0.40, 0.56, mass * 0.7 + clump * 0.3)
        # slopes hold more forest than the open floors (the floors are farmed)
        slope_k = smooth(0.5, 0.68, ny) * (0.7 + 0.3 * smooth(0.985, 0.94, ny))
        line = 1.0 - smooth(900.0, 1450.0, hh + 150.0 * fbm(n, X / 1800.0, Z / 1800.0 + 3, 2))
        d = wood * slope_k * line
        # along the river: a belt of firs behind the banks
        rd, rw = self.rd[sl], self.rw[sl]
        belt = smooth(rw + 60.0, rw + 220.0, rd) * (1.0 - smooth(900.0, 1700.0, rd))
        d = np.maximum(d, belt * smooth(0.35, 0.55, clump) * line * smooth(0.6, 0.75, ny))
        # single trees and copses among the fields
        d = np.maximum(d, 0.12 * smooth(0.55, 0.7, clump) * line * smooth(0.6, 0.75, ny))
        d *= smooth(rw + 30.0, rw + 80.0, rd)  # never on the river
        d *= hh > WATER_Y + 4.0
        for (c, r, fh) in FLATS:
            d *= 1.0 - flat_k(n, X, Z, c, r, 0.5, 0.75)
        # our airfield: a clearing for the runway and the buildings, the
        # woods close round it (zone_01)
        d *= 1.0 - airfield_clear(n, X, Z)
        d = np.maximum(d, 0.85 * airfield_woods(n, X, Z) * line)
        return np.clip(d * 255.0, 0, 255).round().astype(np.uint8)



# ------------------------------------------------------------------ detail patch
# The pixel-art style's trial area (PROMPT_MAP_STYLE): the eastern ridge round
# the Stone Tooth, 8 x 8 km at 7.8 m a texel. Its relief is made for the
# style: the gorge walls rise sheer from a flat floor to a rim, the slopes
# break into terraces (benches of snow between cliff bands), groves of firs
# stand on the benches. Fades into the coarse map over its last 600 m.
PATCH_C = (91.0, 34.0)
PATCH_SIZE = 8000.0
PATCH_N = 1024
PATCH_C_W = (-32000.0 + PATCH_C[0] * 640.0, -32000.0 + PATCH_C[1] * 640.0)


def patch_axes():
    w = (np.arange(PATCH_N) + 0.5) * PATCH_SIZE / PATCH_N - PATCH_SIZE / 2
    return wx(PATCH_C[0]) + w, wx(PATCH_C[1]) + w


def sample_bilinear(h, X, Z):
    """The coarse heights (HN grid over TOTAL) at world points."""
    u = (X + TOTAL / 2) / CELL - 0.5
    v = (Z + TOTAL / 2) / CELL - 0.5
    x0 = np.clip(np.floor(u).astype(int), 0, HN - 2)
    y0 = np.clip(np.floor(v).astype(int), 0, HN - 2)
    fx = np.clip(u - x0, 0, 1)
    fy = np.clip(v - y0, 0, 1)
    return (h[y0, x0] * (1 - fx) + h[y0, x0 + 1] * fx) * (1 - fy) + (h[y0 + 1, x0] * (1 - fx) + h[y0 + 1, x0 + 1] * fx) * fy


# The trial patch's own valley layout (PROMPT_MAP_STYLE, zone_06): one main
# winding gorge-valley from the south up to the foot of the Stone Tooth
# (mission 14's way in: wide enough to fly low), and short crooked side
# gorges branching off it (grid units; each branch starts on the main one).
PATCH_MAIN = [(90.1, 40.9), (90.9, 39.4), (90.2, 38.2), (89.3, 37.3), (89.8, 36.0), (91.2, 35.3),
              (91.9, 34.1), (91.2, 32.9), (90.3, 32.0), (90.8, 30.9)]
PATCH_BRANCHES = [
    [(89.3, 37.3), (88.4, 36.4), (87.5, 36.7), (86.6, 35.9)],
    [(91.9, 34.1), (92.9, 34.7), (93.4, 35.9), (94.5, 36.4)],
    [(90.9, 39.4), (91.9, 38.6), (93.1, 38.9)],
    [(90.3, 32.0), (89.3, 31.7), (88.9, 30.6)],
    [(91.2, 35.3), (90.4, 34.4), (89.2, 34.3)],
]


def block_trend(a, k):
    """A smooth trend of a field: means over k x k blocks, blurred, back up."""
    n = a.shape[0] // k
    b = a[:n * k, :n * k].reshape(n, k, n, k).mean(axis=(1, 3))
    for _ in range(2):
        b = (np.roll(b, 1, 0) + np.roll(b, -1, 0) + np.roll(b, 1, 1) + np.roll(b, -1, 1) + 4 * b) / 8.0
    u = (np.arange(a.shape[0]) + 0.5) / k - 0.5
    i0 = np.clip(np.floor(u).astype(int), 0, n - 2)
    f = np.clip(u - i0, 0, 1)
    rows = b[i0] * (1 - f)[:, None] + b[i0 + 1] * f[:, None]
    return rows[:, i0] * (1 - f)[None, :] + rows[:, i0 + 1] * f[None, :]


def wall_profile(dd, n, X, Z, scale=1.0):
    """Height above a gorge floor at distance dd outside it: a V - the
    lower slopes gentle enough for the forest, then broken cliffs (blocks
    and ledges come from broken_rock), then steep snowy slopes on up to
    the peaks."""
    h0 = (80.0 + 40.0 * fbm(n, X / 700.0 - 21, Z / 700.0, 2)) * scale
    s0 = 0.62 + 0.1 * fbm(n, X / 500.0 + 4, Z / 500.0, 2)
    h1 = (230.0 + 70.0 * fbm(n, X / 900.0 + 31, Z / 900.0, 2)) * scale
    s1 = 2.3 + 0.5 * fbm(n, X / 600.0, Z / 600.0 - 17, 2)
    d0 = h0 / s0
    d1 = d0 + h1 / s1
    up = 1.6 + 0.4 * fbm(n, X / 1300.0 + 2, Z / 1300.0 - 4, 2)
    return np.select([dd < d0, dd < d1], [dd * s0, h0 + (dd - d0) * s1], h0 + h1 + (dd - d1) * up)


def ihash(ix, iz, k):
    """A hash of integer cells, 0..1 (k picks an independent one)."""
    v = (ix.astype(np.int64) * 73856093) ^ (iz.astype(np.int64) * 19349663) ^ (k * 83492791 + 1234567)
    v = (v ^ (v >> 13)) * 1274126177
    v = v ^ (v >> 16)
    return (v & 0xFFFFFF).astype(np.float64) / float(0xFFFFFF)


def voronoi(X, Z, C, k):
    """Jittered-grid Voronoi of cell size C: per point the nearest cell's
    integer key, its feature point, and F1, F2 (distances to the nearest
    two feature points)."""
    cx = np.floor(X / C).astype(np.int64)
    cz = np.floor(Z / C).astype(np.int64)
    f1 = np.full(X.shape, 1e9)
    f2 = np.full(X.shape, 1e9)
    kx = np.zeros(X.shape, np.int64)
    kz = np.zeros(X.shape, np.int64)
    px = np.zeros(X.shape)
    pz = np.zeros(X.shape)
    for dz in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ix, iz = cx + dx, cz + dz
            fx = (ix + 0.1 + 0.8 * ihash(ix, iz, k)) * C
            fz = (iz + 0.1 + 0.8 * ihash(ix, iz, k + 1)) * C
            d = np.hypot(X - fx, Z - fz)
            near = d < f1
            f2 = np.where(near, f1, np.minimum(f2, d))
            f1 = np.where(near, d, f1)
            kx = np.where(near, ix, kx)
            kz = np.where(near, iz, kz)
            px = np.where(near, fx, px)
            pz = np.where(near, fz, pz)
    return kx, kz, px, pz, f1, f2


def broken_rock(out, n, X, Z, T, keep=None):
    """PROMPT_MOUNTAINS: the steep rock broken into angular blocks 15..60 m
    (warped Voronoi cells), each with its own terraces - its own step
    height, offset and a small tilt of its tops - so the steps of
    neighbouring blocks do not line up; dark cracks between the blocks.
    Only on steep ground; gentle ground and the gorge floors are kept."""
    gz, gx = np.gradient(out, T)
    sl = np.hypot(gx, gz)
    # (the slope over ~50 m, so the mask does not follow every bump)
    sls = sl.copy()
    for _ in range(3):
        sls = (np.roll(sls, 1, 0) + np.roll(sls, -1, 0) + np.roll(sls, 1, 1) + np.roll(sls, -1, 1) + 4 * sls) / 8.0
    # (the close rocks of the gorges; the high peaks above keep their
    # clean faces for the ribs and couloirs)
    w = smooth(0.75, 1.3, sls) * (1.0 - smooth(1650.0, 1950.0, out))
    if keep is not None:
        w = w * keep
    # warped cells, small blocks in some places, big in others
    qx = X + 22.0 * fbm(n, X / 140.0 + 70, Z / 140.0, 2)
    qz = Z + 22.0 * fbm(n, X / 140.0 - 70, Z / 140.0 + 5, 2)
    res = out.copy()
    big = smooth(-0.15, 0.15, fbm(n, X / 600.0 + 33, Z / 600.0 - 8, 2))
    acc = np.zeros(out.shape)
    for C, k, wt in ((40.0, 11, 1.0 - big), (80.0, 23, big)):
        kx, kz, px, pz, f1, f2 = voronoi(qx, qz, C, k)
        S = 30.0 + 45.0 * ihash(kx, kz, k + 2)      # the block's step, 30..75 m
        off = S * ihash(kx, kz, k + 3)
        ta = ihash(kx, kz, k + 4) * 2 * np.pi
        tm = 0.25 * ihash(kx, kz, k + 5)          # its tops' tilt
        hh = out + (np.cos(ta) * (X - px) + np.sin(ta) * (Z - pz)) * tm + off
        g = hh / S
        fi = g - np.floor(g)
        # a flat top over most of the step, then the sheer drop
        prof = 0.15 * fi + 0.85 * smooth(0.55, 0.9, fi)
        blk = (np.floor(g) + prof) * S - off - (np.cos(ta) * (X - px) + np.sin(ta) * (Z - pz)) * tm
        # cracks between the blocks: a texel-wide cut
        crack = (1.0 - smooth(0.25 * T, 0.8 * T, f2 - f1)) * (6.0 + 8.0 * ihash(kx, kz, k + 6))
        acc += (blk - crack) * wt
    return res + (acc - res) * w, w


def make_patch(h):
    """The trial area's own relief (approved in trial 8): the winding gorge
    of mission 14 with its branches, the Stone Tooth. Returns it and its
    blend weight."""
    n = Perlin(SEED + 5)
    xs, zs = patch_axes()
    X, Z = np.meshgrid(xs, zs)
    hc = sample_bilinear(h, X, Z)
    T = PATCH_SIZE / PATCH_N
    # the coarse map's trend only (its old straight gorges smoothed away)
    trend = block_trend(hc, 128)
    # mountains to their tops (zone_06): ridged noise, crests to points;
    # jagged rock on the high ones; the Stone Tooth a jagged peak above all
    qx = X + 420.0 * fbm(n, X / 2600.0 + 7, Z / 2600.0, 2)
    qz = Z + 420.0 * fbm(n, X / 2600.0 - 4, Z / 2600.0 + 9, 2)
    r1 = ridged(n, qx / 2300.0 + 13, qz / 2300.0, 6)
    r2 = ridged(n, qx / 600.0 - 6, qz / 600.0 + 3, 3)
    hb = 0.55 * trend + 380.0 + np.power(r1, 1.5) * 1500.0
    hb = hb + (r2 - 0.45) * 170.0 * smooth(1300.0, 2100.0, hb)
    tx, tz = wx(STONE_TOOTH[0]), wx(STONE_TOOTH[1])
    dt = np.hypot(X - tx, (Z - tz) * 0.8)
    hb = hb + 1100.0 * np.exp(-(dt / 1700.0) ** 2) * (0.55 + 0.45 * r1)
    # its spike: a jagged cone to ~2950 m (MAP_SPEC: the highest point)
    hb = np.maximum(hb, 2950.0 - 1.45 * dt + 90.0 * fbm(n, X / 300.0 + 21, Z / 300.0, 2) + 140.0 * (r2 - 0.45))
    # the gorges: the main one, then the branches (shallower towards their
    # heads, crooked, narrow)
    path = catmull(PATCH_MAIN, 24)
    fl_main = np.linspace(620.0, 1080.0, len(path))
    gd, gs, gfl = path_dist_full(X, Z, path, fl_main)
    jag = 70.0 * fbm(n, X / 800.0 + 3, Z / 800.0, 2) + 22.0 * fbm(n, X / 260.0, Z / 260.0 - 8, 2)
    # the floor changes width along the valley: ~60 .. 250 m across
    hw = 70.0 + 55.0 * fbm(n, X / 1800.0, Z / 1800.0 + 7, 2)
    # (the walls carry the mountains' own rock detail, so their upper
    # slopes are not smooth cones)
    rough = (r2 - 0.45) * 120.0 + 60.0 * fbm(n, X / 350.0 + 1, Z / 350.0 - 3, 2)
    out = np.minimum(hb, gfl + wall_profile(np.maximum(gd + jag - hw, 0.0), n, X, Z) + np.maximum(rough, -40.0) * smooth(80.0, 300.0, gd))
    out = np.where(gd + jag < hw, gfl, out)
    for b in PATCH_BRANCHES:
        bp = catmull(b, 24)
        j = np.argmin(np.hypot(path[:, 0] - bp[0, 0], path[:, 1] - bp[0, 1]))
        f0 = fl_main[j]
        bd, bs, _ = path_dist_full(X, Z, bp)
        bfl = f0 + 40.0 + 320.0 * bs ** 1.3
        # the head of the branch closes up (the floor climbs into the slope)
        bhw = (55.0 + 30.0 * fbm(n, X / 900.0 - 3, Z / 900.0, 2)) * (1.0 - 0.7 * bs)
        bdd = np.maximum(bd + 0.7 * jag - bhw, 0.0)
        bw = bfl + wall_profile(bdd, n, X, Z, 0.8) + np.maximum(rough, -40.0) * smooth(60.0, 250.0, bd)
        out = np.minimum(out, np.where(bd + 0.7 * jag < bhw, bfl, bw))
    # (the blocks, the groves and the fade come in make_detail, over the
    # whole map; here the trial's own relief and its weight: 1 inside, 0
    # at its edge, over 800 m)
    e = np.minimum.reduce([X - xs[0], xs[-1] - X, Z - zs[0], zs[-1] - Z])
    return out.astype(np.float32), smooth(0.0, 800.0, e).astype(np.float32)


# ------------------------------------------------------------------ the detail map
# Step 3: the approved style's relief over the whole 64 x 64 km battle area
# at 7.8 m a texel: the coarse map (bilinear) plus jagged rock on the high
# ground and the broken rock (blocks with ledges, cracks) on all the steep
# ground; the trial area keeps its own relief (the winding gorge, the
# Tooth). Worked out in 8 km chunks on all cores. Then the coarse map takes
# the detail's 4 x 4 means over the battle area, and what the coarse map
# (as stored: half floats, bilinear) misses is kept as the residual, one
# byte a texel (1 m steps, +-127 m): the GPU and the CPU both add it back.

DN = 8192
DSIZE = 64000.0
DT = DSIZE / DN
DCH = 1024
DPAD = 48
_G = {}


def _detail_axes(i0, n):
    return -DSIZE / 2 + (np.arange(i0, i0 + n) + 0.5) * DT


def _sample_grid(a, x0, cell, X, Z):
    """Bilinear sample of a grid `a` whose texel 0 centre is at x0 + cell/2."""
    u = (X - x0) / cell - 0.5
    v = (Z - x0) / cell - 0.5
    N = a.shape[0]
    xi = np.clip(np.floor(u).astype(int), 0, N - 2)
    yi = np.clip(np.floor(v).astype(int), 0, N - 2)
    fx = np.clip(u - xi, 0, 1)
    fy = np.clip(v - yi, 0, 1)
    return (a[yi, xi] * (1 - fx) + a[yi, xi + 1] * fx) * (1 - fy) + (a[yi + 1, xi] * (1 - fx) + a[yi + 1, xi + 1] * fx) * fy


def _detail_job(cij):
    ci, cj = cij
    n = Perlin(SEED + 5)
    N = DCH + 2 * DPAD
    xs = _detail_axes(cj * DCH - DPAD, N)
    zs = _detail_axes(ci * DCH - DPAD, N)
    X, Z = np.meshgrid(xs, zs)
    h = _G["h"]
    hc = sample_bilinear(h, X, Z)
    gz, gx = np.gradient(hc, DT)
    slc = np.hypot(gx, gz)
    # jagged rock on the high ground and on the steep (zone_06): fine
    # ridged noise the coarse map cannot hold
    qx = X + 420.0 * fbm(n, X / 2600.0 + 7, Z / 2600.0, 2)
    qz = Z + 420.0 * fbm(n, X / 2600.0 - 4, Z / 2600.0 + 9, 2)
    r2 = ridged(n, qx / 600.0 - 6, qz / 600.0 + 3, 3)
    rough = (r2 - 0.45) * 90.0 + 40.0 * fbm(n, X / 350.0 + 1, Z / 350.0 - 3, 2)
    macro = hc + (r2 - 0.45) * 170.0 * smooth(1100.0, 1900.0, hc) + rough * smooth(0.45, 1.0, slc) * smooth(WATER_Y + 60.0, WATER_Y + 250.0, hc)
    # (step 3) the low ground is never a bare plain: hill ridges ~1.5 km
    # apart, balkas cut between them, low rocky knolls here and there;
    # not on the river's floodplain, the pass road or the flat sites
    rd = _sample_grid(_G["rd"], -TOTAL / 2, CELL, X, Z)
    rw = _sample_grid(_G["rw"], -TOTAL / 2, CELL, X, Z)
    pdd = _sample_grid(_G["pd"], -TOTAL / 2, CELL, X, Z)
    rr = ridged(n, qx / 1500.0 + 31, qz / 1500.0 - 17, 3)
    hl = 120.0 * rr * rr + 35.0 * fbm(n, X / 650.0 - 8, Z / 650.0 + 5, 2)
    balka = smooth(0.84, 0.97, ridged(n, qx / 2100.0 - 50, qz / 2100.0 + 8, 2))
    knoll = smooth(0.6, 0.8, 0.5 + 0.5 * fbm(n, X / 3000.0 + 5, Z / 3000.0 - 2, 2)) * ridged(n, qx / 700.0 + 12, qz / 700.0 - 40, 3) ** 2
    lowk = smooth(rw + 150.0, rw + 700.0, rd) * (1.0 - smooth(700.0, 1100.0, hc)) * smooth(WATER_Y + 15.0, WATER_Y + 70.0, hc)
    lowk = lowk * smooth(900.0, 1800.0, pdd) * smooth(800.0, 1500.0, np.hypot((X - wx(AIRFIELD[0])) * 0.8, Z - wx(AIRFIELD[1])))
    for p in (CITADEL, HARBOUR):
        lowk = lowk * smooth(900.0, 1600.0, np.hypot(X - wx(p[0]), Z - wx(p[1])))
    add = lowk * (hl + 150.0 * knoll - 50.0 * balka)
    macro = macro + add
    # the painted mountains' trial round the airfield
    keep = None
    if "sty_s" in _G:
        sw = style_w(X, Z, n)
        if sw.max() > 0.0:
            hs = stp_sample(_G["stp"], X, Z)
            macro = macro + (hs - macro) * sw
            # (no broken-rock blocks on the stamps' mountains: their facets
            # were a triangle scale on the steep faces)
            keep = 1.0 - sw
    # the trial area's own relief, blended in over its last 800 m
    pm, pw = _G["patch"], _G["patch_w"]
    px0 = PATCH_C_W[0] - PATCH_SIZE / 2
    pz0 = PATCH_C_W[1] - PATCH_SIZE / 2
    # (not under the stamps' mountains: the Stone Tooth is mtn_06 now, its
    # gorges the coarse map's, cut into it)
    if "sty_s" not in _G and xs[-1] > px0 and xs[0] < px0 + PATCH_SIZE and zs[-1] > pz0 and zs[0] < pz0 + PATCH_SIZE:
        u = (X - px0) / PATCH_SIZE * PATCH_N - 0.5
        v = (Z - pz0) / PATCH_SIZE * PATCH_N - 0.5
        inside = (u > 0) & (v > 0) & (u < PATCH_N - 1) & (v < PATCH_N - 1)
        xi = np.clip(np.floor(u).astype(int), 0, PATCH_N - 2)
        yi = np.clip(np.floor(v).astype(int), 0, PATCH_N - 2)
        fx = np.clip(u - xi, 0, 1)
        fy = np.clip(v - yi, 0, 1)
        def bl(a):
            return (a[yi, xi] * (1 - fx) + a[yi, xi + 1] * fx) * (1 - fy) + (a[yi + 1, xi] * (1 - fx) + a[yi + 1, xi + 1] * fx) * fy
        # (over a wide, wandering band: no seam along the square's edge)
        e = np.minimum.reduce([X - px0, px0 + PATCH_SIZE - X, Z - pz0, pz0 + PATCH_SIZE - Z])
        w = np.where(inside, smooth(250.0, 2300.0, e + 650.0 * fbm(n, X / 1900.0 + 8, Z / 1900.0 - 6, 2)), 0.0)
        macro = macro + (bl(pm) - macro) * w
    out, rockw = broken_rock(macro, n, X, Z, DT, keep)
    # the detail fades out at the battle area's edge (outside: coarse only)
    e = np.minimum.reduce([X + DSIZE / 2, DSIZE / 2 - X, Z + DSIZE / 2, DSIZE / 2 - Z])
    out = hc + (out - hc) * smooth(200.0, 1200.0, e)
    # the flat sites and the water stay as the coarse map has them
    out = np.where(hc < WATER_Y + 3.0, np.minimum(out, hc), out)
    for (c, r, fh) in FLATS:
        out = out + (hc - out) * flat_k(n, X, Z, c, r)
    # our airfield: its site level (the valley floor at its centre)
    af = airfield_flat(n, X, Z)
    if af.max() > 0.0:
        out = out + (_G["air_y"] - out) * af
    tr = detail_groves(out, rockw, X, Z, n)
    s = slice(DPAD, DPAD + DCH)
    return ci, cj, out[s, s].astype(np.float32), tr[s, s]


def detail_groves(out, rockw, X, Z, n):
    """Fir groves (0..1) at 7.8 m: patches with crisp edges on the valley
    floors and the gentler slopes below the tree line, a belt along the
    river, firs on the ledges of the broken rock; none on the water, the
    flat sites or our airfield's clearing."""
    gz, gx = np.gradient(out, DT)
    nyl = 1.0 / np.sqrt(1.0 + gx * gx + gz * gz)
    ny = 0.25 * (nyl + np.roll(nyl, 1, 0) + np.roll(nyl, 1, 1) + np.roll(nyl, (1, 1), (0, 1)))
    # (the edges warped: glades and woods of a natural, ragged shape, not
    # round patches)
    wx_ = X + 260.0 * fbm(n, X / 900.0 + 3, Z / 900.0 - 12, 2)
    wz_ = Z + 260.0 * fbm(n, X / 900.0 - 21, Z / 900.0 + 6, 2)
    gr = fbm(n, wx_ / 520.0 + 40, wz_ / 520.0, 3) + 0.25 * fbm(n, wx_ / 140.0, wz_ / 140.0 + 2, 2)
    line = 1.0 - smooth(1500.0, 1750.0, out + 120 * fbm(n, X / 900.0, Z / 900.0, 2))
    # woods by districts (wooded valleys and slopes, open snowfields
    # between them), groves inside a district
    zone = fbm(n, X / 2600.0 - 70, Z / 2600.0 + 15, 2)
    gr = gr + 0.35 * zone
    # (PROMPT_ART_DIRECTION 4.2: about 38% fewer groves than step 3, as
    # dense inside; the open snow is for the buildings later)
    tr = smooth(0.125, 0.265, gr) * smooth(0.6, 0.7, ny) * line
    clump = smooth(0.25, 0.4, fbm(n, X / 60.0 + 90, Z / 60.0 - 31, 2))
    tr = np.maximum(tr, smooth(0.5, 0.9, rockw) * smooth(0.86, 0.93, nyl) * clump * (1.0 - smooth(1450.0, 1650.0, out)))
    # (the style trial, zone_01: the mountains' lower slopes under solid
    # forest, the forest running up the valleys in tongues; a few clearings)
    if "sty_s" in _G:
        sw = style_w(X, Z, n)
        if sw.max() > 0.0:
            vl = stp_sample_c(_G["stp_v"], X, Z) - out
            lim = 1000.0 + 1.0 * np.clip(vl, -150.0, 420.0) + 110.0 * fbm(n, X / 700.0 + 3, Z / 700.0 - 8, 2)
            wood = (1.0 - smooth(lim - 40.0, lim + 40.0, out)) * smooth(0.6, 0.68, ny)
            # (zone_01: open snowy glades between the woods on the floor)
            wood = wood * smooth(-0.3, -0.15, fbm(n, wx_ / 320.0 - 9, wz_ / 320.0 + 4, 3))
            tr = tr * (1.0 - sw) + np.maximum(tr, wood) * sw
    rd = _sample_grid(_G["rd"], -TOTAL / 2, CELL, X, Z)
    rw = _sample_grid(_G["rw"], -TOTAL / 2, CELL, X, Z)
    belt = smooth(rw + 50.0, rw + 160.0, rd) * (1.0 - smooth(600.0, 1100.0, rd)) * smooth(-0.15, 0.0, gr)
    tr = np.maximum(tr, belt * smooth(0.6, 0.7, ny) * line)
    tr = tr * smooth(rw + 30.0, rw + 70.0, rd) * (out > WATER_Y + 4.0)
    for (c, r, fh) in FLATS:
        tr = tr * (1.0 - flat_k(n, X, Z, c, r, 0.5, 0.75))
    tr = tr * (1.0 - airfield_clear(n, X, Z))
    # (the plan: the forest right up to the airfield's track)
    tr = np.maximum(tr, airfield_woods(n, X, Z) * line * smooth(0.6, 0.7, ny))
    for p in (HARBOUR, CITADEL):
        tr = tr * smooth(900.0, 1300.0, np.hypot(X - wx(p[0]), Z - wx(p[1])))
    return (tr >= 0.5).astype(np.uint8) * 255


# PROMPT_MOUNTAIN_STAMPS: the mountains built from the artist's stamps
# (tools/stamps/mtn_01..06.png: 16-bit heightmaps, 1024 x 1024, white the
# summit, black 0 at the edges), over all of Valdmark's mountain zones (the
# south range, the eastern ridge, Korven's north range). Each stamp is laid
# turned, scaled (5..8 km across), mirrored and raised to its own height, the
# stamps joined by their maximum into whole ridges and massifs; only a light
# smoothing and a very weak noise on top, no erosion, no tiers. Kept as the
# coarse map has them: our airfield's valley, the Stone Tooth's gorges
# (mission 14), the pass, Wolf Ravine, the river's gorge through the ridge,
# the fjord and
# the Citadel's rock, the flat sites (stamps' walls may stand right over
# them, their floors stay).
# the stamps' grid: the detail's own (64 x 64 km at 7.8 m)
STAMP_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "stamps")
STP_N = 8192
STP_SIZE = 64000.0
STP_X0 = -STP_SIZE / 2
STP_Z0 = -STP_SIZE / 2
STP_W = 8  # the mountain weight and the valleys at 1/8 of it (62.5 m)
# the stamps that stand in one place each (grid x, y; across km; peak m;
# turn deg; mirrored), then fillers over the mountain zones:
#   mtn_06 - the Stone Tooth, its gorges cut into it;
#   mtn_04 - right behind the Citadel's rock, its wall west to the fjord
#     (its rim ~1.4 km east of the Citadel, the rock's top kept flat);
#   1, 2, 3, 5 where they were tried (the southern mountains, x 82 y 86)
STAMP_SHOW = [
    # Korven: a high spine sweeping north-east, then a lower spur
    # across the saddle. Leave the southern apron to the fir groves.
    (3, 54, 11, 8.5, 2100, 15, False),
    (2, 60, 9, 9.5, 2350, -25, False),
    (1, 66, 8, 9, 2950, 12, True),
    (2, 72, 7, 9, 2240, 35, True),
    (3, 81, 10, 8, 2400, -18, True),
    (1, 86, 7, 7, 2650, 42, False),
    (5, 68, 15, 8, 1550, 20, True),
    (5, 78, 16, 7, 1380, -35, False),
    # Valdmark: two arms framing the approach to the airfield.
    (5, 46, 80, 7, 1450, 12, False),
    (3, 42, 85, 8, 2040, 30, True),
    (1, 47, 89, 9, 2780, -10, False),
    (2, 53, 92, 9, 2280, 24, True),
    (3, 59, 94, 8, 1870, 55, False),
    (2, 70, 91, 9, 2170, -12, False),
    (1, 73, 87, 7, 2380, 45, True),
    (3, 83, 88, 8, 1950, -20, False),
    (6, 91.27, 29.63, 6.5, 3100.0, 0.0, False),  # its summit on the Tooth (91, 29)
    (4, 44.8, 12.0, 7.0, 1900.0, 90.0, False),  # its cliff to the west
    (1, 77.5, 82.5, 7.5, 2600.0, 20.0, False),
    (3, 86.5, 81.5, 7.0, 2450.0, -30.0, False),
    (2, 78.0, 91.0, 8.0, 2500.0, 10.0, True),
    (5, 75.5, 77.0, 7.5, 1900.0, 0.0, False),
]
# the mountain zones: by the coarse map's broad height (m), none .. whole
MTN_H = (450.0, 800.0)


def blur(a, passes):
    for _ in range(passes):
        a = (np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1) + 4 * a) / 8.0
    return a


def _filt1(a, r, axis, fn):
    o = a.copy()
    for k in range(1, r + 1):
        o = fn(o, np.roll(a, k, axis))
        o = fn(o, np.roll(a, -k, axis))
    return o


def load_stamps():
    """The six stamps as 0..1 floats (16-bit kept: never through 8 bits)."""
    from PIL import Image
    st = {}
    for i in range(1, 7):
        a = np.asarray(Image.open(os.path.join(STAMP_DIR, "mtn_%02d.png" % i))).astype(np.float64) / 65535.0
        if i == 6:
            # the two winding "snakes" are not to be used: found as the
            # deep notches a closing (dilate, then erode) would fill, and
            # filled smoothly from their banks (harmonic fill)
            c = a[::2, ::2]
            k = _filt1(_filt1(c, 22, 0, np.maximum), 22, 1, np.maximum)
            k = _filt1(_filt1(k, 22, 0, np.minimum), 22, 1, np.minimum)
            hole = _filt1(_filt1((k - c > 0.1).astype(float), 5, 0, np.maximum), 5, 1, np.maximum) > 0
            f = c.copy()
            for _ in range(600):
                f = np.where(hole, blur(f, 1), c)
            f = blur(f, 2)
            hole2 = np.kron(hole.astype(float), np.ones((2, 2)))
            hole2 = blur(hole2, 4)
            a = a + (np.kron(f, np.ones((2, 2))) - a) * hole2
        if i == 2:
            # its peaks a little soft: the crests sharpened
            a = np.clip(a + 0.7 * (a - blur(a, 8)), 0.0, None)
        # (the flanks a little fuller and steeper, as the _look pictures
        # draw them - sheer rock - while the crests and peaks stay sharp;
        # mtn_05's top kept at its 64%)
        top = a.max()
        st[i] = blur(top * np.power(a / top, 0.8), 1)
    return st


def _stamp_add(S, a, cx, cz, size, peak, turn, mirror, n, warp):
    """Lay stamp `a` (centre cx, cz world m; `size` m across) into S by max."""
    N = a.shape[0]
    half = size * 0.5
    r = half * 1.42
    i0 = max(int((cx - r - STP_X0) / DT), 0)
    i1 = min(int((cx + r - STP_X0) / DT) + 1, STP_N)
    j0 = max(int((cz - r - STP_Z0) / DT), 0)
    j1 = min(int((cz + r - STP_Z0) / DT) + 1, STP_N)
    if i0 >= i1 or j0 >= j1:
        return
    xs = STP_X0 + (np.arange(i0, i1) + 0.5) * DT
    zs = STP_Z0 + (np.arange(j0, j1) + 0.5) * DT
    X, Z = np.meshgrid(xs, zs)
    c, s_ = np.cos(np.radians(turn)), np.sin(np.radians(turn))
    dx, dz = X - cx, Z - cz
    u = (c * dx - s_ * dz) / size
    v = (s_ * dx + c * dz) / size
    if mirror:
        u = -u
    # a light warp: no ruler-straight "saw" along a crest (mtn_04's rim)
    u = u + warp * fbm(n, X / 1300.0 + cx * 1e-3, Z / 1300.0, 2)
    v = v + warp * fbm(n, X / 1300.0 - 7, Z / 1300.0 + cz * 1e-3, 2)
    pu = (u + 0.5) * N - 0.5
    pv = (v + 0.5) * N - 0.5
    ok = (pu >= 0) & (pv >= 0) & (pu < N - 1) & (pv < N - 1)
    xi = np.clip(np.floor(pu).astype(int), 0, N - 2)
    yi = np.clip(np.floor(pv).astype(int), 0, N - 2)
    fx = np.clip(pu - xi, 0, 1)
    fy = np.clip(pv - yi, 0, 1)
    val = (a[yi, xi] * (1 - fx) + a[yi, xi + 1] * fx) * (1 - fy) + (a[yi + 1, xi] * (1 - fx) + a[yi + 1, xi + 1] * fx) * fy
    S[j0:j1, i0:i1] = np.maximum(S[j0:j1, i0:i1], np.where(ok, val * peak, 0.0))


def softplus(x, k):
    """max(x, 0) with its kink rounded over ~k."""
    return k * np.logaddexp(0.0, x / k)


def smin(a, b, k):
    """min(a, b) with the crease rounded over ~k (no straight snow line
    where a cut meets a stamp's face)."""
    hh = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * hh - k * hh * (1.0 - hh)


def make_stamps(h, m, pre=None):
    """The stamps' relief over the detail's grid (float32), with the kept
    places cut back to the coarse map (before its erosion, `pre`, if given:
    no erosion's fringe along the gorges' walls); the mountain weight and the valleys'
    level at 1/STP_W of it."""
    print("gen: stamps")
    n = Perlin(SEED + 11)
    st = load_stamps()
    hvg = blur(h[::4, ::4], 20)

    def hv_at(X, Z):
        return _sample_grid(hvg, -TOTAL / 2 - 1.5 * CELL, 4 * CELL, X, Z)

    S = np.zeros((STP_N, STP_N), np.float32)
    uniq = [p for p in STAMP_SHOW if p[0] in (4, 6)]
    for (i, gx_, gy_, km, pk, turn, mir) in STAMP_SHOW:
        _stamp_add(S, st[i], wx(gx_), wx(gy_), km * 1000.0, pk, turn, mir, n, 0.012 if i != 4 else 0.02)
    # fillers: a jittered lattice ~3.4 km apart, so the stamps overlap into
    # ranges; the big stamps deep in the mountains, the foothills (mtn_05)
    # where they thin out towards the plain; lower than the shown ones
    rng = np.random.default_rng(SEED + 3)
    step = 3400.0
    k = 0
    for gz in np.arange(STP_Z0 + 600.0, STP_Z0 + STP_SIZE, step):
        for gx in np.arange(STP_X0 + 600.0, STP_X0 + STP_SIZE, step):
            cx = gx + rng.uniform(-0.4, 0.4) * step
            cz = gz + rng.uniform(-0.4, 0.4) * step
            kind = int(rng.choice([1, 2, 3]))
            k5 = int(rng.choice([5, 5, 3]))
            km = rng.uniform(5.5, 8.0)
            u = rng.uniform(1.05, 1.35)
            turn = rng.uniform(0, 360)
            mir = bool(rng.random() < 0.5)
            t = float(hv_at(np.array([cx]), np.array([cz]))[0])
            av = float(_sample_grid(m.av, -TOTAL / 2, CELL, np.array([cx]), np.array([cz]))[0])
            if t < 650.0 or av < 1500.0:
                continue
            if any(np.hypot(cx - wx(p[1]), cz - wx(p[2])) < (3600.0 if p in uniq else 2300.0) for p in STAMP_SHOW):
                continue
            if t <= 1250.0:
                kind = k5
            pk = np.clip(t * u, 1100.0, 2350.0)
            if kind == 5:
                pk = pk * 1.4  # its own top is 64% of the others'
            _stamp_add(S, st[kind], cx, cz, km * 1000.0, pk, turn, mir, n, 0.015)
            k += 1
    print("gen: stamps, %d fillers" % k)
    out = np.zeros((STP_N, STP_N), np.float32)
    mw = np.zeros((STP_N // STP_W, STP_N // STP_W), np.float32)
    R = 512
    for r0 in range(0, STP_N, R):
        xs = STP_X0 + (np.arange(STP_N) + 0.5) * DT
        X, Z = np.meshgrid(xs, STP_Z0 + (np.arange(r0, r0 + R) + 0.5) * DT)
        hc = sample_bilinear(h, X, Z)
        hk = sample_bilinear(pre, X, Z) if pre is not None else hc
        hv = hv_at(X, Z)
        # the floor the stamps stand on: the coarse valleys' level, low
        floor = np.clip(150.0 + 0.3 * hv, 150.0, 600.0)
        o = floor + S[r0:r0 + R].astype(np.float64)
        # a very weak noise for the finest detail
        o = o + 6.0 * fbm(n, X / 120.0, Z / 120.0, 2) * smooth(400.0, 900.0, o)

        def g(a):
            return _sample_grid(a, -TOTAL / 2, CELL, X, Z)
        # the kept places: (inner) the coarse map's own floor, (ramp) the
        # stamps' walls let up beside it, steep but not sheer (~50..60
        # degrees: a sheer wall would stretch the rock texture into streaks)
        inner = np.zeros_like(X)
        allow = np.full_like(X, 1e5)
        # (the walls' foot wandering, their slope varying: no ruled planes)
        jit = 160.0 * fbm(n, X / 900.0 + 5, Z / 900.0 - 3, 3)
        sk = 1.0 + 0.35 * fbm(n, X / 1400.0 - 9, Z / 1400.0 + 2, 2)
        for gd_, gs_ in m.gd:  # the Stone Tooth's gorges (mission 14)
            # (cut into the stamps from their own floor, as the coarse map
            # lays it: ~440 m of flat floor, walls at ~58 degrees)
            gd = g(gd_)
            gfl = 200.0 + 300.0 * g(gs_) + 10.0
            # (sheer past ~900 m: the Tooth's summit beyond the gorges' end
            # not cut down)
            # (here the noise only raises the walls: the floor and its
            # walls' height kept)
            # (soft |x|: a plain abs creased the walls along the noise's zero
            # lines - straight light "paths" on the gorges' slopes)
            gj = gd + (np.sqrt(jit * jit + 60.0 ** 2) - 60.0) * smooth(240.0, 500.0, gd)
            o = smin(o, gfl + 1.6 * (0.94 + np.sqrt((sk - 1.0) ** 2 + 0.06 ** 2)) * softplus(gj - 220.0, 40.0) + 6.0 * softplus(gd - 900.0, 160.0), 90.0)
        pd = g(m.pd)  # the pass
        inner = np.maximum(inner, 1.0 - smooth(900.0, 2000.0, pd))
        allow = np.minimum(allow, 0.8 * sk * softplus(pd + jit - 1200.0, 60.0))
        rd, rw = g(m.rd), g(m.rw)  # the river (and its gorge through the ridge)
        inner = np.maximum(inner, 1.0 - smooth(rw + 150.0, rw + 500.0, rd))
        allow = np.minimum(allow, 1.2 * sk * softplus(rd + jit - rw - 250.0, 60.0))
        fd = g(m.fd)  # the fjord
        fw = 900.0 - 640.0 * smooth(0.0, 1.0, g(m.fs))
        inner = np.maximum(inner, 1.0 - smooth(fw, fw + 300.0, fd))
        allow = np.minimum(allow, 1.2 * sk * softplus(fd + jit - fw - 150.0, 60.0))
        wd = g(m.wd)  # Wolf Ravine (a gully in the foothills, its banks too)
        inner = np.maximum(inner, 1.0 - smooth(350.0, 600.0, wd))
        allow = np.minimum(allow, 1.0 * softplus(wd - 400.0, 60.0))
        dc = np.hypot(X - wx(CITADEL[0]), Z - wx(CITADEL[1]))  # the Citadel's rock
        inner = np.maximum(inner, 1.0 - smooth(700.0, 1000.0, dc))
        allow = np.minimum(allow, 1.5 * sk * softplus(dc + 0.5 * jit - 800.0, 60.0))
        o = smin(o, hk + allow, 90.0)
        o = o + (hk - o) * inner
        # our airfield's valley stays as the coarse map has it
        av = g(m.av)
        vw = 520.0 + 220.0 * fbm(m.n, X / 3000.0 + 7, Z / 3000.0, 2)
        vk = smooth(vw, vw + 1500.0, av)
        vfl = 150.0 + 260.0 * smooth(0.0, 0.75, g(m.avs))
        vfl = np.minimum(hc, vfl + 6.0)
        o = vfl + (o - vfl) * vk
        out[r0:r0 + R] = o
        w = smooth(MTN_H[0], MTN_H[1], hv)
        mw[r0 // STP_W:(r0 + R) // STP_W] = w[STP_W // 2::STP_W, STP_W // 2::STP_W]
    del S
    # (its valleys, for the forest's tongues)
    v = blur(out[STP_W // 2::STP_W, STP_W // 2::STP_W].astype(np.float64), 60).astype(np.float32)
    return out, v, mw


def stp_sample(a, X, Z):
    return _sample_grid(a, 0.0, DT, X - STP_X0, Z - STP_Z0)


def stp_sample_c(a, X, Z):
    """A 1/STP_W grid of the stamps' (texel 0 centre at STP_X0 + its half)."""
    return _sample_grid(a, 0.0, DT * STP_W, X - STP_X0, Z - STP_Z0)


def style_w(X, Z, n):
    """The stamps' mountains' weight (1 in the mountain zones, 0 out)."""
    return stp_sample_c(_G["stp_w"], X, Z)


def north_landmarks(height, detail, groves):
    """Replace only the fjord head and the pass. Local x east, z south.
    Rebuild the 31 m surface and 7.8 m residual together, including a
    feathered border. Elsewhere the original stamp heights are untouched.
    """
    # The western inlet opens to the sea. Extend its existing water
    # surface past the headland without changing the open-water floor.
    for site, half in ((CITADEL, 576), (PASS_PT, 416)):
        ix, iz = (round(wx(c) / CELL) * 4 + DN // 2 for c in site)
        rows, cols = slice(iz-half, iz+half), slice(ix-half, ix+half)
        X, Z = np.meshgrid(_detail_axes(cols.start, half*2), _detail_axes(rows.start, half*2))
        x, z = X - wx(site[0]), Z - wx(site[1])
        edge = np.maximum(abs(x), abs(z))
        weight = 1 - smooth(half * DT * .68, half * DT - 110, edge)
        old = sample_bilinear(height, X, Z) + detail[rows, cols] - 128
        # A drawn asymmetric rock profile, used only along exposed cuts.
        u = z + 18*np.sin(z/79) + 8*np.sin(x/90)
        ribs = np.interp(u % 217, [0, 17, 26, 34, 63, 76, 91, 106, 113, 141, 156, 169, 196, 217],
                         [0, 6, -12, 4, 8, -8, 2, 4, -10, 7, 5, -12, 3, 0])
        if site == CITADEL:
            # West sea cliff, quay, runway bench, upper keep and headland.
            coast = x + 478 - .16*z + 42*np.sin(z/194) + 18*np.sin(z/57) + ribs
            terrain = 28 + 172*smooth(0, 62, coast) + 220*smooth(101, 172, coast)
            upper = -z - 318 + .15*x + 21*np.sin(x/76)
            terrain += 168*smooth(0, 64, upper + 8*np.sin(x/7))*smooth(130, 212, coast)
            east = x - 254 + 38*np.sin(z/110) + ribs
            terrain += 205*smooth(0, 77, east) + 176*smooth(195, 278, east)
            terrain += 105*smooth(340, 800, east) + 115*smooth(340, 890, upper)*smooth(40, 260, coast)
            # The far side of the fjord recedes in successive headlands.
            weight *= 1-smooth(810, 1520, x)
            weight *= 1-smooth(1050, 1720, abs(z)) * smooth(-960, -290, x)
            # Round off the southern point and keep the runway clear.
            terrain -= 213*smooth(460, 555, z)*smooth(175, 270, coast)*(1-smooth(145, 300, x))
            terrain = np.where(coast < 0, np.minimum(28, old), terrain)
            terrain += smooth(460, 690, terrain) * (15*np.sin(x/52) + 9*np.sin(z/45))
            trees = ((east > 180) | ((z > 514) & (x > -170))) & (z > -280) & (coast > 180)
        else:
            # The viaduct follows the same centreline as road() in north_landmarks.gd.
            road = 295*np.sin(z/244) + 80*np.sin(z/490)
            deck = 872 - .102*z
            axis = 113*np.sin(z/510) - 48*np.sin(z/188) + 32*np.sin(z/104)
            d = abs(x - axis) + 22*np.sin(z/84) + ribs
            bench = d + 45*np.sin(x/150 + z/170) + 56*np.sin(z/314)
            terrain = deck - 242 + 28*np.sin(x/172 + z/245)
            terrain += 157*smooth(125, 210, d) + 70*smooth(224, 283, d)
            # Ledges at the outer bends support the carriageway.
            terrain = np.minimum(terrain, deck - 8)
            # Seat both ends of the road in the pass.
            terrain += (deck-1-terrain)*smooth(1560,1910,abs(z))* (1-smooth(42,160,abs(x-road)))
            terrain += 162*smooth(430, 495, bench) + 139*smooth(732, 812, d)
            terrain += 148*smooth(1080, 1230, bench) + 150*np.sin(z/370+x/511)*smooth(800, 1400, d)
            terrain += (18*np.sin(z/56)+16*np.cos(x/53))*smooth(448, 600, d)
            terrain += (41*np.sin(z/191+x/350)+32*np.sin(z/92))*smooth(475, 685, d)
            terrain += 310*smooth(1370, 2200, -z)*smooth(340, 1240, d)
            # Keep even the outer edge clear of the abutments.
            terrain = np.minimum(terrain, deck - 1 + np.maximum(abs(x-road)-47, 0)*2.5)
            trees = (abs(x-road) > 68) & (d < 1460) & ((d > 205) | (d < 105))
            weight *= 1 - smooth(1530, 2160, abs(x))
        h = old + (terrain-old)*weight
        off = (HN - DN//4)//2
        a, b = off + rows.start//4, off + cols.start//4
        m = half//2
        coarse = height[a:a+m, b:b+m]
        active = weight.reshape(m,4,m,4).max(axis=(1,3)) > 0
        coarse[active] = h.reshape(m,4,m,4).mean(axis=(1,3))[active]
        residual = h - sample_bilinear(height, X, Z)
        detail[rows, cols] = np.where(weight > 0, np.clip(np.rint(residual)+128, 1, 255), detail[rows, cols])
        dz, dx = np.gradient(h, DT)
        forest = trees & (np.hypot(dx,dz) < .67) & (np.sin(x/84)+np.sin(z/63)+np.cos((z+x)/37) > -.9)
        patch = groves[rows.start//2:rows.stop//2, cols.start//2:cols.stop//2]
        patch[:] = np.where(weight[::2,::2] > .55, forest[::2,::2]*255, patch)


def make_detail(h, m, out_dir, pre=None):
    """The detail map; returns the coarse map with the battle area replaced
    by the detail's means, writes detail.u8 (residual) and groves.u8."""
    import multiprocessing as mp
    print("gen: detail (patch)")
    pm, pw = make_patch(h)
    _G.update(h=h, patch=pm, patch_w=pw, rd=m.rd, rw=m.rw, pd=m.pd)
    # the style trial's relief: the artist's stamps (PROMPT_MOUNTAIN_STAMPS)
    stp, stp_v, stp_w = make_stamps(h, m, pre)
    _G["air_y"] = float(sample_bilinear(h, np.array([wx(AIR_SITE[0])]), np.array([wx(AIR_SITE[1])]))[0])
    _G.update(sty_s=True, stp=stp, stp_v=stp_v, stp_w=stp_w)
    nc = DN // DCH
    det = np.zeros((DN, DN), np.float32)
    gro = np.zeros((DN, DN), np.uint8)
    jobs = [(i, j) for i in range(nc) for j in range(nc)]
    print("gen: detail, %d chunks" % len(jobs))
    with mp.get_context("fork").Pool(4) as pool:
        for k, (ci, cj, o, t) in enumerate(pool.imap_unordered(_detail_job, jobs)):
            det[ci * DCH:(ci + 1) * DCH, cj * DCH:(cj + 1) * DCH] = o
            gro[ci * DCH:(ci + 1) * DCH, cj * DCH:(cj + 1) * DCH] = t
            if k % 8 == 7:
                print("gen: detail %d/%d" % (k + 1, len(jobs)))
    # the coarse map over the battle area: the detail's 4 x 4 means
    i0 = int(round((TOTAL / 2 - DSIZE / 2) / CELL))
    hn = DN // 4
    h2 = h.copy()
    h2[i0:i0 + hn, i0:i0 + hn] = det.reshape(hn, 4, hn, 4).mean(axis=(1, 3))
    hq = h2.astype(np.float16).astype(np.float64)
    # the residual against the coarse map as stored (half floats, bilinear)
    res = np.zeros((DN, DN), np.uint8)
    clipped = 0
    for r0 in range(0, DN, 512):
        zs = _detail_axes(r0, 512)
        X, Z = np.meshgrid(_detail_axes(0, DN), zs)
        d = det[r0:r0 + 512].astype(np.float64) - sample_bilinear(hq, X, Z)
        clipped += int(np.sum(np.abs(d) > 127.0))
        res[r0:r0 + 512] = np.clip(np.round(d), -127, 127).astype(np.int16) + 128
    print("gen: residual clipped on %.3f%% of texels" % (100.0 * clipped / DN / DN))
    # groves at half the resolution (15.6 m): a cell holds firs if any of
    # its four does
    g2 = gro.reshape(DN // 2, 2, DN // 2, 2).max(axis=(1, 3))
    north_landmarks(h2, res, g2)
    res.tofile(os.path.join(out_dir, "detail.u8"))
    g2.tofile(os.path.join(out_dir, "groves.u8"))
    return h2.astype(np.float32)


def erode(h, out_dir):
    exe = os.path.join(out_dir, "terrain_erode")
    src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "terrain_erode.c")
    subprocess.run(["gcc", "-O2", "-o", exe, src, "-lm"], check=True)
    fin, fout = os.path.join(out_dir, "in.f32"), os.path.join(out_dir, "out.f32")
    h.astype(np.float32).tofile(fin)
    drops = int(HN * HN * 0.6)
    subprocess.run([exe, fin, fout, str(HN), str(CELL), str(drops), str(SEED)], check=True)
    return np.fromfile(fout, np.float32).reshape(HN, HN).astype(np.float64)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    m = Map()
    if "--detail-only" in sys.argv:
        # the detail again, from the coarse map of the last full run
        fin = np.fromfile(os.path.join(out, "height_pre.f32"), np.float32).reshape(HN, HN).astype(np.float64)
    else:
        base = m.mountains()
        print("gen: shape")
        pre = m.shape(base)
        if os.environ.get("NO_ERODE"):
            fin = pre
        else:
            print("gen: erode")
            fin = m.shape(erode(pre, out))
        fin.astype(np.float32).tofile(os.path.join(out, "height_pre.f32"))
        pre.astype(np.float32).tofile(os.path.join(out, "height_noerode.f32"))
    pre_p = os.path.join(out, "height_noerode.f32")
    pre = np.fromfile(pre_p, np.float32).reshape(HN, HN).astype(np.float64) if os.path.exists(pre_p) else None
    h2 = make_detail(fin, m, out, pre).astype(np.float64)
    h2.astype(np.float32).tofile(os.path.join(out, "height.f32"))
    m.features(h2).tofile(os.path.join(out, "feat.u8"))
    m.trees(h2).tofile(os.path.join(out, "trees.u8"))
    print("gen: done, %.0f..%.0f m" % (h2.min(), h2.max()))


if __name__ == "__main__":
    main()
