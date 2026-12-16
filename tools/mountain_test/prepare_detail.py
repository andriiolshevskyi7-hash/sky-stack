#!/usr/bin/env python3
"""Stage 2A, offline: sharpen and erode Mount Robson, bake normals and AO.

Run once after prepare_dem.py; the scene only reads what this writes.

  1. Near the mountain (NEAR_M square around the summit) the real GLO-30
     heights are resampled to ~5 m (bicubic: still smooth, "melted").
  2. Water is routed down the real slopes (flow accumulation,
     tools/mountain_test/flow_accum.c) and gullies are cut along the drainage
     lines, deeper where more water gathers; then an unsharp mask (60 m and
     15 m) sharpens the ridges and the rock ribs left between the gullies. The change is clamped and
     fades to zero at the edge of the near square, so the silhouette and the
     join with the far terrain stay as they were.
  3. The far grid (20 km, 1024, ~19.5 m, the one the mesh is displaced by)
     takes the eroded heights where they overlap.
  4. Bakes, for both the near (2560, 5 m) and far (1024) grids, RGBA PNGs:
     R, G = normal x, z (y rebuilt in the shader), B = ambient occlusion
     (horizon based, near: up to 400 m on the 5 m grid times the far AO up to
     3 km), A = concavity (gullies > 0.5, ridges < 0.5) for snow in gullies.

Usage: python3 tools/mountain_test/prepare_detail.py DEM_CACHE FLOW_EXE
Needs: numpy, scipy, rasterio, pillow; FLOW_EXE = cc -O3 tools/mountain_test/flow_accum.c -lm
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, grey_dilation, map_coordinates, zoom

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prepare_dem as pd  # noqa: E402

KEY_IN = "robson"
KEY_OUT = "robson_d"
NEAR_M = 12800.0
NEAR_N = 2560            # 5 m
SEED = 7
CARVE = 0.3             # gully depth = CARVE * (upslope area m^2)^0.38
MAX_CUT = 45.0           # m, deepest gully cut
MAX_FILL = 12.0          # m, highest deposit
FADE_M = 900.0           # detail fades out over the last FADE_M of the near square
OUT = pd.OUT


def fbm(n, cells, octaves, rng):
    """Value-noise fBm on an n x n grid, first octave `cells` across."""
    out = np.zeros((n, n))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = int(cells * 2 ** o)
        g = rng.standard_normal((c + 3, c + 3))
        z = zoom(g, (n + 2 * n / c) / (c + 3), order=3)[: n, : n]
        out += amp * z[: n, : n]
        tot += amp
        amp *= 0.5
    return out / tot


def flow(h, cell, exe):
    n = h.shape[0]
    with tempfile.TemporaryDirectory() as tmp:
        fi, fo = os.path.join(tmp, "in.f32"), os.path.join(tmp, "out.f32")
        h.astype("<f4").tofile(fi)
        subprocess.run([exe, fi, fo, str(n), str(cell)], check=True)
        return np.fromfile(fo, "<f4").reshape(n, n).astype(np.float64)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def normals(h, cell):
    gy, gx = np.gradient(h, cell)  # rows = south (+z), cols = east (+x)
    n = np.stack([-gx, np.ones_like(h), -gy], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def horizon_ao(h, cell, max_m, dirs=16, steps=14):
    """Mean over directions of 1 - sin(horizon elevation)."""
    n0, n1 = h.shape
    dists = np.geomspace(cell * 1.5, max_m, steps)
    ao = np.zeros_like(h)
    rows, cols = np.indices(h.shape).astype(np.float32)
    for k in range(dirs):
        a = 2 * np.pi * k / dirs
        dx, dy = np.cos(a), np.sin(a)
        best = np.zeros_like(h)
        for d in dists:
            s = d / cell
            hh = map_coordinates(h, [np.clip(rows + dy * s, 0, n0 - 1), np.clip(cols + dx * s, 0, n1 - 1)],
                                 order=1, mode="nearest")
            best = np.maximum(best, (hh - h) / d)
        ao += 1.0 - np.sin(np.arctan(best))
    return ao / dirs


def concavity(h, cell, sigma_m):
    c = gaussian_filter(h, sigma_m / cell) - h  # > 0 in gullies, < 0 on ridges
    return c


def pack(n, ao, conc, conc_scale):
    rgba = np.stack([
        n[..., 0] * 0.5 + 0.5,
        n[..., 2] * 0.5 + 0.5,
        np.clip(ao, 0, 1),
        np.clip(0.5 + conc / conc_scale, 0, 1),
    ], -1)
    return Image.fromarray(np.round(rgba * 255).astype(np.uint8), "RGBA")


def main(cache, flow_exe):
    meta = json.load(open(os.path.join(OUT, KEY_IN + ".json")))
    size, grid = meta["size_m"], meta["grid"]
    hmin, ex = meta["min_m"], meta["exaggeration"]
    lat0, lon0 = meta["summit_lat"], meta["summit_lon"]
    far_raw = np.fromfile(os.path.join(OUT, KEY_IN + ".r16"), "<u2").reshape(grid, grid)
    far = far_raw / 65535.0 * meta["height_m"]

    # 1. near grid, 5 m, straight from the source tiles (bicubic)
    print("near grid")
    arr, tr = pd.mosaic(lat0, lon0, NEAR_M / 2 + 2000, cache)
    cell = NEAR_M / NEAR_N
    t = (np.arange(NEAR_N) - (NEAR_N - 1) / 2) * cell
    gx, gy = np.meshgrid(t, -t)
    h0 = (pd.sample(arr, tr, lat0 + gy / pd.M_PER_DEG_LAT, lon0 + gx / pd.m_per_deg_lon(lat0)) - hmin) * ex

    # 2a. drainage: a little long-wave, slope-scaled roughness lets the water
    # meander instead of running down the bicubic grid, then every cell's
    # upslope area (multiple flow directions, tools/mountain_test/flow_accum.c)
    rng = np.random.default_rng(SEED)
    slope = np.linalg.norm(np.stack(np.gradient(h0, cell)), axis=0)
    hs = h0 + 6.0 * np.clip(slope, 0, 1.5) * fbm(NEAR_N, 40, 3, rng)
    print("flow")
    area = flow(hs, cell, flow_exe) * cell * cell  # m^2
    # 2b. gullies cut along the drainage lines: deeper with more water above,
    # only on slopes (valley floors fill up), V-shaped (narrow + wide blur)
    d = CARVE * area ** 0.38 * smooth(800.0, 8000.0, area) * smooth(0.25, 0.7, slope)
    d = np.minimum(d, MAX_CUT)
    carve = 0.7 * gaussian_filter(grey_dilation(d, size=3), 1.0) + 0.5 * gaussian_filter(grey_dilation(d, size=9), 3.5)
    h = hs - np.minimum(carve, MAX_CUT)
    # 2c. sharpen: ridges and ribs between the gullies (60 m and 15 m)
    h = h + 0.6 * (h - gaussian_filter(h, 60.0 / cell))
    he = h + 0.35 * (h - gaussian_filter(h, 15.0 / cell))
    # 2d. keep the silhouette: clamp the change, fade it out at the border
    delta = np.clip(he - h0, -MAX_CUT, MAX_FILL)
    edge = np.minimum(np.minimum(gx + NEAR_M / 2, NEAR_M / 2 - gx), np.minimum(gy + NEAR_M / 2, NEAR_M / 2 - gy))
    w = np.clip(edge / FADE_M, 0, 1)
    w = w * w * (3 - 2 * w)
    near = h0 + delta * w
    print("  change: cut %.0f m, fill %.0f m, mean |d| %.1f m" % (-delta.min(), delta.max(), np.abs(delta).mean()))

    # 3. far grid takes the eroded heights where they overlap
    fstep = size / (grid - 1)
    ft = (np.arange(grid) - (grid - 1) / 2) * fstep
    fxx, fyy = np.meshgrid(ft, -ft)
    inside = (np.abs(fxx) < NEAR_M / 2 - cell) & (np.abs(fyy) < NEAR_M / 2 - cell)
    near_lp = gaussian_filter(near, 0.5 * fstep / cell)
    ci = (fxx + NEAR_M / 2) / cell - 0.5
    ri = (NEAR_M / 2 - fyy) / cell - 0.5
    samp = map_coordinates(near_lp, [ri, ci], order=1, mode="nearest")
    # near was built from the raw tiles at 5 m, far from the same at 19.5 m:
    # blend in by the same fade so the two agree at the border
    wf = map_coordinates(w, [ri, ci], order=1, mode="nearest")
    far2 = np.where(inside, far + (samp - far) * wf, far)
    far2 = np.maximum(far2, 0)
    top = float(far2.max())

    # 4. bakes
    print("bake far")
    nf = normals(far2, fstep)
    ao_far = horizon_ao(far2, fstep, 3000.0)
    cf = concavity(far2, fstep, 60.0)
    print("bake near")
    nn = normals(near, cell)
    ao_big = map_coordinates(ao_far, [(size / 2 - gy) / fstep, (gx + size / 2) / fstep], order=1, mode="nearest")
    ao_near = horizon_ao(near, cell, 400.0) * ao_big
    cn = concavity(near, cell, 25.0)

    os.makedirs(OUT, exist_ok=True)
    q = np.clip(np.round(far2 / top * 65535.0), 0, 65535).astype("<u2")
    q.tofile(os.path.join(OUT, KEY_OUT + ".r16"))
    pack(nf, ao_far, cf, 40.0).save(os.path.join(OUT, KEY_OUT + "_far.png"))
    pack(nn, ao_near, cn, 16.0).save(os.path.join(OUT, KEY_OUT + "_near.png"))
    m2 = dict(meta)
    m2.update({
        "title": meta["title"] + " (eroded)", "height_m": top, "near_size_m": NEAR_M, "near_grid": NEAR_N,
        "near_step_m": cell, "erosion": {"gully": "%.2f * area^0.38" % CARVE, "max_cut_m": MAX_CUT, "max_fill_m": MAX_FILL,
                                          "sharpen": "0.6 x unsharp 60 m, 0.35 x 15 m", "seed": SEED},
        "bakes": "*_far.png / *_near.png RGBA: normal x, normal z, AO, concavity",
    })
    json.dump(m2, open(os.path.join(OUT, KEY_OUT + ".json"), "w"), indent=1)
    # hillshade previews for checking the shape offline
    for nm, nrm, ao in (("near", nn, ao_near), ("far", nf, ao_far)):
        L = np.array([-0.6, 0.45, -0.66]); L /= np.linalg.norm(L)
        hs = np.clip((nrm @ L) * 0.8 + 0.2, 0, 1) * (0.4 + 0.6 * ao)
        Image.fromarray((hs * 255).astype(np.uint8)).save(os.path.join(tempfile.gettempdir(), "hs_%s.png" % nm))
    print("done, height %.0f m" % top)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
