#!/usr/bin/env python3
"""Offline bake of the Winter Front terrain (run once, results are committed).

The phone never generates this map: everything expensive happens here, on a
desktop, and the game only loads the pictures.

  1. heightmap: ridged noise only seeds the drainage and the uplift; a
     landscape evolution model (uplift against river incision, erosion.py)
     carves dendritic ridges and valleys draining into the main river, then
     1.5 million rain droplets cut the gullies and lay the scree and fans,
     and the steepest slopes collapse;
  2. lighting: soft sun shadows marched across the heightmap for the map's
     fixed sun, and ambient occlusion from the horizon in 16 directions;
  3. albedo (4096^2): snow on the gentle slopes and in the couloirs, dark
     rock on cliffs and wind-scoured ridges with strata, conifer forests in
     the valleys thinning up to the treeline, snowed-over fields, river
     banks.

Outputs (tools/bake/bake_winter.sh packs height.f32 into height.res):
  build/bake/winter/height.f32           float32 N*N, metres, row = world z
  assets/maps/winter/albedo.webp         4096^2 RGB
  assets/maps/winter/light.webp          2048^2 RGB (sun shadow, AO, snow)

Needs numpy, numba and Pillow (pip install numpy numba pillow).
Deterministic for a given seed. --albedo-only reuses the cached height and
lighting (build/bake/winter/stage.npz) to iterate on the colours.
"""
import os
import sys
import time

import numpy as np
from PIL import Image

import erosion as E

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "maps", "winter")
RAW = os.path.join(ROOT, "build", "bake", "winter")

N = 2048                 # heightmap / lighting resolution
NA = 4096                # albedo resolution
SIZE = 36000.0           # metres (MountainWorld.SIZE)
CELL = SIZE / N
SEED = 3
AX = np.array([-0.5667, -0.8239])        # valley axis (MountainWorld.AX)
WATER_Y = 60.0
TIME = 0.37                              # Maps "winter" time of day
_s = np.array([-0.55, np.sin((TIME - 0.25) * 2 * np.pi) * 0.95 + 0.01, -0.8])  # DayNight.sun_dir()
SUN = _s / np.linalg.norm(_s)

T0 = time.time()


def log(msg):
    print("[%6.1fs] %s" % (time.time() - T0, msg), flush=True)


# ------------------------------------------------------------------ noise

class Perlin:
    def __init__(self, seed):
        r = np.random.default_rng(seed)
        self.p = np.tile(r.permutation(256), 2)
        a = r.random(256) * 2.0 * np.pi
        self.gx = np.cos(a)
        self.gy = np.sin(a)

    def __call__(self, x, y):
        xi = np.floor(x)
        yi = np.floor(y)
        xf = x - xi
        yf = y - yi
        xi = xi.astype(np.int64) & 255
        yi = yi.astype(np.int64) & 255
        x1 = (xi + 1) & 255
        y1 = (yi + 1) & 255
        p = self.p

        def d(ix, iy, dx, dy):
            h = p[p[ix] + iy]
            return self.gx[h] * dx + self.gy[h] * dy

        n00 = d(xi, yi, xf, yf)
        n10 = d(x1, yi, xf - 1.0, yf)
        n01 = d(xi, y1, xf, yf - 1.0)
        n11 = d(x1, y1, xf - 1.0, yf - 1.0)
        u = xf * xf * xf * (xf * (xf * 6.0 - 15.0) + 10.0)
        v = yf * yf * yf * (yf * (yf * 6.0 - 15.0) + 10.0)
        a = n00 + u * (n10 - n00)
        b = n01 + u * (n11 - n01)
        return (a + v * (b - a)) * 1.4


def fbm(noise, x, y, octaves, gain=0.5):
    s = 0.0
    amp = 1.0
    norm = 0.0
    f = 1.0
    for i in range(octaves):
        s = s + noise(x * f + 17.3 * i, y * f - 9.1 * i) * amp
        norm += amp
        amp *= gain
        f *= 2.0
    return s / norm


def ridged(noise, x, y, octaves):
    """Ridged multifractal: sharp crests, detail that follows the big ridges."""
    s = 0.0
    w = 1.0
    amp = 1.0
    f = 1.0
    norm = 0.0
    for i in range(octaves):
        n = 1.0 - np.abs(noise(x * f + 31.7 * i, y * f + 5.3 * i))
        n = n * n * w
        w = np.clip(n * 2.0, 0.0, 1.0)
        s = s + n * amp
        norm += amp
        amp *= 0.52
        f *= 2.0
    return s / norm


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def hash2(ix, iy, seed=0):
    """Per-texel random in [0, 1) from integer coordinates."""
    h = (ix.astype(np.uint32) * np.uint32(374761393) + iy.astype(np.uint32) * np.uint32(668265263)
         + np.uint32(seed * 982451653 & 0xFFFFFFFF))
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = h ^ (h >> np.uint32(16))
    return (h & np.uint32(0xFFFFFF)).astype(np.float32) / float(0x1000000)


# ------------------------------------------------------------------ sampling

def bilinear(a, x, y):
    """Sample a 2D array at fractional (x = column, y = row), clamped."""
    n0, n1 = a.shape
    x = np.clip(x, 0.0, n1 - 1.001)
    y = np.clip(y, 0.0, n0 - 1.001)
    ix = x.astype(np.int64)
    iy = y.astype(np.int64)
    fx = x - ix
    fy = y - iy
    a00 = a[iy, ix]
    a10 = a[iy, ix + 1]
    a01 = a[iy + 1, ix]
    a11 = a[iy + 1, ix + 1]
    return (a00 * (1 - fx) + a10 * fx) * (1 - fy) + (a01 * (1 - fx) + a11 * fx) * fy


def resize(a, n):
    """Bilinear resize of a square array (texel centres aligned)."""
    m = a.shape[0]
    c = (np.arange(n) + 0.5) * m / n - 0.5
    x, y = np.meshgrid(c, c)
    return bilinear(a, x, y)


def blur(a, passes=1):
    for _ in range(passes):
        a = (a * 4 + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 8.0
    return a


# ------------------------------------------------------------------ height

def river_c(a):
    return 1500.0 * np.sin(a / 3400.0) + 600.0 * np.sin(a / 1150.0 + 1.0)


def world_grid(n):
    c = (np.arange(n) + 0.5) / n * SIZE - SIZE * 0.5
    return np.meshgrid(c, c)   # wx (columns), wz (rows)


def valley_coords(wx, wz):
    a = wx * AX[0] + wz * AX[1]
    c = -wx * AX[1] + wz * AX[0]
    return a, c, np.abs(c - river_c(a))


def base_height(n):
    wx, wz = world_grid(n)
    pn = Perlin(SEED)
    pw = Perlin(SEED + 11)
    pm = Perlin(SEED + 5)
    # domain warp: no straight noise ridges
    qx = wx + 2200.0 * fbm(pw, wx / 9000.0, wz / 9000.0, 3)
    qz = wz + 2200.0 * fbm(pw, wx / 9000.0 + 40.0, wz / 9000.0 - 13.0, 3)
    m = np.clip(fbm(pm, qx / 14000.0, qz / 14000.0, 3) * 0.75 + 0.5, 0.0, 1.0)
    r = ridged(pn, qx / 6200.0, qz / 6200.0, 9)
    r = r / np.percentile(r, 99.7)
    h = 4300.0 * (0.16 + 0.84 * m ** 1.6) * np.clip(r, 0.0, 1.15) ** 1.35
    # the river valley: broad and flat-floored, the slopes rising steeply
    a, c, d = valley_coords(wx, wz)
    floor = 170.0 + 110.0 * (fbm(pm, wx / 2600.0, wz / 2600.0, 3) * 0.5 + 0.5)
    valley = smoothstep(450.0, 5200.0, d + 900.0 * fbm(pw, wx / 5000.0, wz / 5000.0, 2))
    h = floor + (h - floor * 0.3) * valley ** 1.6
    return np.maximum(h, floor * 0.9)


def outlets(n):
    """Fixed cells the rivers drain into: the map edge and the main river."""
    wx, wz = world_grid(n)
    a, c, d = valley_coords(wx, wz)
    o = d < 220.0
    o[0, :] = o[-1, :] = o[:, 0] = o[:, -1] = True
    return o


def uplift(hb):
    """Where the land rises: the base noise's massifs, a little everywhere
    (no dead flat basins)."""
    n = hb.shape[0]
    wx, wz = world_grid(n)
    a, c, d = valley_coords(wx, wz)
    up = 0.12 + 0.88 * np.clip((hb - 200.0) / 4000.0, 0.0, 1.0) ** 0.8
    return up * smoothstep(600.0, 3200.0, d)   # the valley floor stays down


def talus(n):
    """Steepest stable slope (rise / run): 30..55 degrees, varying by rock."""
    wx, wz = world_grid(n)
    v = fbm(Perlin(SEED + 31), wx / 2500.0, wz / 2500.0, 3) * 0.5 + 0.5
    return np.tan(np.radians(30.0 + 25.0 * np.clip(v * 1.3 - 0.15, 0.0, 1.0)))


def make_height():
    # 1. landscape evolution at 512 (70 m cells): the base noise only seeds
    # the drainage and says where the land rises (uplift); rivers carve it
    n = 512
    cell = SIZE / n
    hb = base_height(n)
    h, area = E.stream_power(hb / cell, uplift(hb) * 0.25, outlets(n), 260, k_er=0.05, log=log)
    h *= cell
    floor = 200.0
    h = floor + np.maximum(h - floor, 0.0) * 1.35   # the big peaks of the reference
    log("stream power 512: %.0f..%.0f m" % (h.min(), h.max()))
    # 2. up to 2048 with the base noise's finer octaves, then rain: millions
    # of droplets cut the gullies and lay scree and fans below them
    hb = base_height(N)
    h = resize(h, N) + 0.25 * (hb - resize(resize(hb, 512), N))
    k = 0.03 / CELL     # droplet units: gentle slopes per cell
    hs = h * k
    drip = np.zeros_like(hs)
    E.droplets(hs, drip, 1_500_000, SEED, radius=3.0, life=40)
    log("droplets")
    # 3. slopes beyond ~48 degrees collapse into scree
    g = hs / k / CELL
    E.thermal(g, 1.1, 20)
    h = g * CELL
    flow = 0.6 * np.log1p(resize(area, N)) / np.log1p(area.max()) + 0.6 * np.log1p(drip) / np.log1p(np.percentile(drip, 99.8))
    flow = np.clip(flow, 0.0, 1.0)
    # the river channel, recut
    wx, wz = world_grid(2048)
    a, c, d = valley_coords(wx, wz)
    rw = 150.0 + 80.0 * np.sin(a / 1700.0)
    bed = 20.0
    h = np.where(d < rw, bed + (h - bed) * smoothstep(rw * 0.6, rw, d), h)
    # nothing else below the water: no stray lakes on the valley floor
    h = np.where(d < rw * 1.05, h, np.maximum(h, WATER_Y + 18.0))
    return h, flow


# ------------------------------------------------------------------ lighting

def normals(h, cell):
    hl = np.roll(h, 1, 1)
    hr = np.roll(h, -1, 1)
    hd = np.roll(h, 1, 0)
    hu = np.roll(h, -1, 0)
    hl[:, 0] = h[:, 0]
    hr[:, -1] = h[:, -1]
    hd[0, :] = h[0, :]
    hu[-1, :] = h[-1, :]
    nx = hl - hr
    ny = np.full_like(h, 2.0 * cell)
    nz = hd - hu
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return nx / ln, ny / ln, nz / ln


def sun_shadow(h):
    n = h.shape[0]
    hz = np.hypot(SUN[0], SUN[2])
    sx, sz = SUN[0] / hz, SUN[2] / hz
    tan_e = SUN[1] / hz
    iy, ix = np.mgrid[0:n, 0:n].astype(np.float64)
    sh = np.ones_like(h)
    t = 0.7
    base = h + 3.0
    while t < 1100:
        hq = bilinear(h, ix + sx * t, iy + sz * t)
        diff = base + t * CELL * tan_e - hq
        # penumbra widening with distance (the sun is not a point)
        sh = np.minimum(sh, np.clip(diff / (t * CELL * 0.045) + 0.35, 0.0, 1.0))
        t *= 1.08
        t += 0.3
    return sh


def ambient_occlusion(h):
    n = h.shape[0]
    iy, ix = np.mgrid[0:n, 0:n].astype(np.float64)
    acc = np.zeros_like(h)
    dirs = 16
    for k in range(dirs):
        a = (k + 0.5) / dirs * 2 * np.pi
        ddx, ddy = np.cos(a), np.sin(a)
        best = np.zeros_like(h)
        for r in (1.0, 2.0, 3.5, 6.0, 10.0, 17.0, 30.0, 55.0, 100.0):
            hq = bilinear(h, ix + ddx * r, iy + ddy * r)
            best = np.maximum(best, (hq - h) / (r * CELL))
        acc += 1.0 - best / np.sqrt(1.0 + best * best)   # 1 - sin(horizon angle)
    return acc / dirs


# ------------------------------------------------------------------ albedo

def make_albedo(h, flow):
    log("albedo: upsampling")
    n = NA
    H = resize(h, n).astype(np.float32)
    F = resize(flow, n).astype(np.float32)
    cell = SIZE / n
    nx, ny, nz = normals(H, cell)
    # curvature at two scales: + in gullies and hollows, - on crests
    def lap(a, c):
        return (np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1) - 4 * a) / c
    curv = lap(blur(H, 2), cell)
    hb2 = blur(resize(h, 1024), 3)
    curv2 = resize(lap(hb2, SIZE / 1024), n)
    wx, wz = world_grid(n)
    a, c, d = valley_coords(wx, wz)
    pn = Perlin(SEED + 21)
    v1 = fbm(pn, wx / 3100.0, wz / 3100.0, 4) * 0.5 + 0.5
    v2 = fbm(pn, wx / 520.0 + 9.0, wz / 520.0, 3) * 0.5 + 0.5
    v3 = fbm(pn, wx / 70.0 - 4.0, wz / 70.0 + 2.0, 3) * 0.5 + 0.5
    iy, ix = np.mgrid[0:n, 0:n]
    rnd = hash2(ix, iy, 1)
    rnd2 = hash2(ix, iy, 2)
    del ix, iy
    log("albedo: classify")

    # --- snow: holds on slopes up to ~45-55 degrees, packs into the gullies
    # and couloirs, is blown off the sharp crests and falls off the cliffs
    hold = smoothstep(0.52, 0.68, ny + 0.09 * (v2 - 0.5) + 0.12 * (v3 - 0.5))
    gully = smoothstep(0.004, 0.03, curv2 + 0.004 * F) * smoothstep(0.3, 0.42, ny)
    hold = np.maximum(hold, gully)
    crest = smoothstep(0.01, 0.06, -curv - curv2 * 0.5) * smoothstep(900.0, 2000.0, H)
    hold *= 1.0 - crest * 0.6
    snow = np.clip(hold, 0.0, 1.0)

    # --- forest: thick on the valley sides, thinning up to the treeline
    treeline = 1450.0 + 450.0 * (v1 - 0.5)
    dens = smoothstep(0.3, 0.6, v1 * 0.5 + v2 * 0.65) * (1.0 - smoothstep(treeline - 350.0, treeline + 100.0, H))
    dens = np.maximum(dens, 0.75 * (1.0 - smoothstep(500.0, 1100.0, H)) * smoothstep(0.5, 0.68, v2 + v1 * 0.25))
    dens *= smoothstep(0.6, 0.76, ny)          # no trees on cliffs
    # nor in the avalanche chutes / stream beds (up on the slopes)
    dens *= 1.0 - smoothstep(0.45, 0.8, F) * smoothstep(500.0, 900.0, H)
    rw = 150.0 + 80.0 * np.sin(a / 1700.0)
    dens *= smoothstep(rw * 1.3, rw * 2.5, d)  # open river banks
    # clearings: open snow meadows on the valley floor
    dens *= 1.0 - (1.0 - smoothstep(300.0, 450.0, H)) * smoothstep(0.52, 0.62, v2)
    # individual trees: clumps of 1-3 texels
    tree = rnd < dens * 0.9
    tree |= np.roll(tree, 1, 1) & (rnd2 < 0.5)
    tree |= np.roll(tree, 1, 0) & (rnd2 > 0.65)

    snow_col = np.stack([0.86 + 0.06 * v3, 0.89 + 0.05 * v3, 0.95 + 0.03 * v3], -1).astype(np.float32)
    # wind ripples / sastrugi: faint
    snow_col *= (0.96 + 0.04 * v2)[..., None]

    # rock: dark slate, warmer iron-stained streaks, strata bands
    strata = np.mod(H / 30.0 + 3.0 * v2 + 0.8 * v3, 1.0)
    band = smoothstep(0.25, 0.55, strata) * 0.28 + 0.8
    rock_a = np.array([0.19, 0.195, 0.215], np.float32)
    rock_b = np.array([0.34, 0.30, 0.27], np.float32)
    rock = rock_a + (rock_b - rock_a) * np.clip(v2 * 0.8 + 0.5 * (v3 - 0.5), 0, 1)[..., None]
    rock *= (band * (0.9 + 0.2 * v3))[..., None]
    rock *= (1.0 - 0.3 * smoothstep(0.25, 0.7, F))[..., None]   # wet streaks

    conifer = np.array([0.045, 0.065, 0.085], np.float32) + np.array([0.03, 0.04, 0.045], np.float32) * rnd2[..., None]

    # ground: snow, a little darker under the canopy
    col = snow_col * (1.0 - smoothstep(0.1, 0.7, dens) * 0.3)[..., None]
    # rock where the snow does not hold, dusted on the ledges
    ledge = smoothstep(0.0, 0.1, strata) * (1.0 - smoothstep(0.1, 0.2, strata)) * smoothstep(0.22, 0.4, ny)
    ra = ((1.0 - snow) * (1.0 - ledge * 0.7))[..., None]
    col = col * (1.0 - ra) + rock * ra
    # trees on top (some crowns carry snow)
    crown = conifer * np.where(rnd2 > 0.85, 3.2, 1.0)[..., None]
    col = np.where((tree & (snow > 0.15))[..., None], crown, col)
    # river banks: gravel and shore ice
    bank = (smoothstep(rw * 1.7, rw * 1.05, d) * (1.0 - smoothstep(rw * 0.7, rw * 0.95, d)))[..., None]
    col = col * (1 - bank) + np.array([0.55, 0.59, 0.66], np.float32) * (0.85 + 0.25 * v3)[..., None] * bank
    return np.clip(col, 0.0, 1.0)


# ------------------------------------------------------------------ main

def save_img(path, arr, **kw):
    img = Image.fromarray(np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB")
    img.save(path, **kw)
    log("wrote %s (%d KB)" % (os.path.relpath(path, ROOT), os.path.getsize(path) // 1024))


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(RAW, exist_ok=True)
    cache = os.path.join(RAW, "stage.npz")
    if "--albedo-only" in sys.argv and os.path.exists(cache):
        z = np.load(cache)
        h, flow, sh, ao = z["h"], z["flow"], z["sh"], z["ao"]
    else:
        h, flow = make_height()
        log("height %.0f..%.0f m" % (h.min(), h.max()))
        h.astype("<f4").tofile(os.path.join(RAW, "height.f32"))
        sh = sun_shadow(h)
        log("sun shadows")
        ao = ambient_occlusion(h)
        log("ambient occlusion")
        np.savez(cache, h=h, flow=flow, sh=sh, ao=ao)
    alb = make_albedo(h, flow)
    save_img(os.path.join(OUT, "albedo.webp"), alb, quality=92, method=4)
    # light map: R sun shadow, G ambient occlusion, B snow (sparkle)
    lum = resize(alb.mean(-1), N)
    save_img(os.path.join(OUT, "light.webp"), np.stack([sh, ao, smoothstep(0.55, 0.8, lum)], -1), lossless=True)
    log("done")


if __name__ == "__main__":
    main()
