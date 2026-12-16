#!/usr/bin/env python3
"""How far can the near mountain be simplified before its silhouette moves?

Rebuilds the 4 m grid (as prepare_swiss.py does), simplifies it to several
triangle budgets with the same quadric simplifier, and for each camera
compares the skyline (highest elevation angle per screen column, edges
sampled along their length) with the full 4 m grid's. Error in pixels of a
720 px high frame at the camera's vertical field of view.

Usage: lod_silhouette.py CACHE KEY "x,y,z,vfov" [...]
"""
import sys

import numpy as np
import pyfqmr

import prepare_swiss as ps

BUDGETS = [600_000, 300_000, 200_000, 150_000, 100_000, 80_000]
W, H = 1280, 720
NEAR_SKIP_M = 2500.0


def grid_mesh(key, cache):
    import json, os
    meta = json.load(open(os.path.join(ps.OUT, key + ".json")))
    se, sn = meta["summit_lv95"]
    half = ps.NEAR_M / 2
    h2, _, _ = ps.swiss_mosaic(se - half, sn - half, se + half, sn + half, cache)
    rel2 = (h2 - meta["base_m"]) * meta["exaggeration"]
    m = ps.NEAR_N
    rel4 = rel2[: 2 * m, : 2 * m].reshape(m, 2, m, 2).mean((1, 3))
    t = (np.arange(m) + 0.5) * ps.CELL - half
    gx, gz = np.meshgrid(t, t)
    v = np.stack([gx.ravel(), rel4.ravel(), gz.ravel()], 1)
    idx = np.arange(m * m).reshape(m, m)
    q00, q10, q01, q11 = idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, :-1].ravel(), idx[1:, 1:].ravel()
    f = np.concatenate([np.stack([q00, q01, q10], 1), np.stack([q10, q01, q11], 1)])
    return v, f


def skyline(points, eye, look_az, hfov):
    d = points - eye
    az = np.arctan2(d[:, 0], -d[:, 2]) - look_az
    az = (az + np.pi) % (2 * np.pi) - np.pi
    el = np.arctan2(d[:, 1], np.hypot(d[:, 0], d[:, 2]))
    # perspective screen column
    col = np.round((np.tan(az) / np.tan(hfov / 2) * 0.5 + 0.5) * (W - 1)).astype(np.int64)
    # the mountain's outline, not the ground at the camera's feet (where the
    # 4 m reference grid is too sparse per screen column to compare)
    ok = (np.abs(az) < hfov / 2) & (col >= 0) & (col < W) & (np.hypot(d[:, 0], d[:, 2]) > NEAR_SKIP_M)
    sky = np.full(W, -np.pi / 2)
    np.maximum.at(sky, col[ok], el[ok])
    return sky


def edge_points(v, f, k):
    e = np.unique(np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1), axis=0)
    ts = np.linspace(0, 1, k)
    return (v[e[:, 0]][:, None] * (1 - ts)[None, :, None] + v[e[:, 1]][:, None] * ts[None, :, None]).reshape(-1, 3)


def main():
    cache, key = sys.argv[1], sys.argv[2]
    cams = [tuple(float(x) for x in c.split(",")) for c in sys.argv[3:]]
    v, f = grid_mesh(key, cache)
    print("full 4 m grid: %d triangles" % len(f))
    refs = []
    for x, y, z, vfov in cams:
        eye = np.array([x, y, z])
        look = np.arctan2(-x, z)  # towards the summit (0, ?, 0)
        hfov = 2 * np.arctan(np.tan(np.radians(vfov) / 2) * W / H)
        refs.append((eye, look, hfov, np.radians(vfov), skyline(v, eye, look, hfov)))
    print("%9s  %s" % ("triangles", "  ".join("cam%d max / p95 px" % i for i in range(len(cams)))))
    for b in BUDGETS:
        s = pyfqmr.Simplify()
        s.setMesh(v, f)
        s.simplify_mesh(target_count=b, aggressiveness=7, preserve_border=True, verbose=False)
        vs, fs, _ = s.getMesh()
        pts = edge_points(vs.astype(np.float64), fs, 12)
        row = []
        for eye, look, hfov, vf, ref in refs:
            sk = skyline(pts, eye, look, hfov)
            valid = ref > -1.0
            px = np.abs(sk - ref)[valid] / (vf / H)
            row.append("%6.1f / %4.1f" % (px.max(), np.percentile(px, 95)))
        print("%9d  %s" % (len(fs), "      ".join(row)), flush=True)


if __name__ == "__main__":
    main()
