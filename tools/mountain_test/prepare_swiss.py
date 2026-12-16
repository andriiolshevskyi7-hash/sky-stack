#!/usr/bin/env python3
"""Mountain casting on exact data: swissALTI3D (2 m, (c) swisstopo) for the
mountain, Copernicus GLO-30 for the far mountains around it. Offline, once.

Only the real shape: no smoothing, no erosion, no noise, no carved gullies.

For each peak:
  * finds the highest swissALTI3D sample near the given point (summit at the
    centre of everything),
  * near: a NEAR_M square of 2 m data (LV95, metres), heights x EXAGGERATION;
      - normals are taken on the full 2 m grid and averaged into a 4 m map,
      - AO (horizon based) on the 4 m grid up to 600 m, times the far AO,
      - mesh: the 4 m grid (12.5 M triangles) reduced by quadric error
        simplification (pyfqmr) to at most MAX_TRIS: many triangles stay on
        ridges and rock, few on smooth meadows; per-corner normals keep every
        edge sharper than CREASE_DEG hard; a skirt hangs from the border,
  * zones for colouring: <key>_near_zone.png (8 m, RGB: normal x, z averaged
    over ~120 m, concavity), the near normal map from heights with the
    finest ripple (< NORMAL_SIGMA_M) taken out; the mesh keeps every edge,
  * far: FAR_M square of GLO-30 reprojected to the same LV95 grid (25 m) for
    the mountains around, with the near data averaged in where they overlap.

Outputs in assets/mountain_test/: <key>_near.mesh (raw: float32 positions,
float32 normals, uint32 indices; counts in the json), <key>_near_nao.png
(RGB: normal x, normal z, AO), <key>_far.r16 + <key>_far_nao.png, <key>.json.
Axes: x = east, y = up, z = south, metres, summit at x = z = 0.

Usage: python3 tools/mountain_test/prepare_swiss.py CACHE_DIR [key ...]
Needs: numpy, scipy, rasterio, pyproj, pyfqmr, pillow; data.geo.admin.ch and
copernicus-dem-30m.s3.amazonaws.com reachable.
"""
import json
import os
import sys
import time
import urllib.request

import numpy as np
import pyfqmr
import rasterio
from PIL import Image
from pyproj import Transformer
from rasterio.merge import merge
from rasterio.transform import from_origin
from rasterio.warp import Resampling, reproject
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prepare_dem as pd  # noqa: E402

PEAKS = [
    ("bietschhorn", "Bietschhorn", 46.392, 7.851),
    ("wetterhorn", "Wetterhorn", 46.639, 8.115),
    ("eiger", "Eiger", 46.578, 8.005),
]
NEAR_M = 10000.0
CELL = 4.0
NEAR_N = int(NEAR_M / CELL)      # 2500
FAR_M = 40000.0
FAR_CELL = 25.0
FAR_N = int(FAR_M / FAR_CELL)    # 1600
EXAGGERATION = 1.2
SEARCH_M = 1500.0
MAX_TRIS = 600_000
CREASE_DEG = 30.0
SKIRT_M = 150.0
NORMAL_SIGMA_M = 3.0     # stage 2B: the finest ripple out of the normal map (mesh untouched)
ZONE_CELL = 8.0          # zone map: slope averaged over ~120 m, concavity at ~50 m
ZONE_SLOPE_SIGMA_M = 60.0
STAC = "https://data.geo.admin.ch/api/stac/v0.9/collections/ch.swisstopo.swissalti3d/items"
OUT = pd.OUT
TO_WGS = Transformer.from_crs(2056, 4326, always_xy=True)
TO_LV95 = Transformer.from_crs(4326, 2056, always_xy=True)


def get(url, path=None):
    for i in range(4):
        try:
            if path:
                urllib.request.urlretrieve(url, path + ".part")
                os.replace(path + ".part", path)
                return path
            with urllib.request.urlopen(url, timeout=60) as r:
                return json.load(r)
        except Exception as e:  # network hiccup: retry with backoff
            if i == 3:
                raise
            print("  retry", url, e)
            time.sleep(2 ** i)


def stac_tiles(e0, n0, e1, n1):
    """Newest 2 m GeoTIFF for every 1 km tile touching the LV95 box."""
    lo = TO_WGS.transform(e0, n0)
    hi = TO_WGS.transform(e1, n1)
    url = "%s?bbox=%.6f,%.6f,%.6f,%.6f&limit=100" % (STAC, lo[0], lo[1], hi[0], hi[1])
    best = {}
    while url:
        d = get(url)
        for f in d["features"]:
            _, year, tile = f["id"].split("_")
            for a in f["assets"].values():
                if a.get("eo:gsd") == 2.0 and a["href"].endswith(".tif"):
                    if tile not in best or int(year) > best[tile][0]:
                        best[tile] = (int(year), a["href"])
        url = next((l["href"] for l in d.get("links", []) if l["rel"] == "next"), None)
    # keep only tiles that really overlap the box (the WGS box is a little wider)
    out = []
    for tile, (year, href) in best.items():
        te, tn = (int(v) * 1000 for v in tile.split("-"))
        if te < e1 and te + 1000 > e0 and tn < n1 and tn + 1000 > n0:
            out.append(href)
    return out


def swiss_mosaic(e0, n0, e1, n1, cache):
    paths = []
    for href in stac_tiles(e0, n0, e1, n1):
        p = os.path.join(cache, os.path.basename(href))
        if not os.path.exists(p):
            get(href, p)
        paths.append(p)
    srcs = [rasterio.open(p) for p in paths]
    arr, tr = merge(srcs, bounds=(e0, n0, e1, n1), res=(2.0, 2.0), nodata=-9999.0)
    for s in srcs:
        s.close()
    a = arr[0].astype(np.float64)
    bad = a <= -9000
    if bad.any():
        # holes (none expected inside Switzerland): nearest valid sample
        from scipy.ndimage import distance_transform_edt
        print("  warning: %d samples without data, filled from the nearest" % int(bad.sum()))
        i = distance_transform_edt(bad, return_distances=False, return_indices=True)
        a = a[tuple(i)]
    return a, tr, len(paths)


def unpack_rgb(n, ao):
    rgb = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5, np.clip(ao, 0, 1)], -1)
    return Image.fromarray(np.round(rgb * 255).astype(np.uint8), "RGB")


def normals(h, cell):
    gy, gx = np.gradient(h, cell)  # rows go south (+z), cols east (+x)
    n = np.stack([-gx, np.ones_like(h), -gy], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def horizon_ao(h, cell, max_m, dirs=12, steps=12):
    n0, n1 = h.shape
    dists = np.geomspace(cell * 1.5, max_m, steps)
    rows, cols = np.indices(h.shape).astype(np.float32)
    ao = np.zeros(h.shape, np.float32)
    h32 = h.astype(np.float32)
    for k in range(dirs):
        a = 2 * np.pi * k / dirs
        best = np.zeros(h.shape, np.float32)
        for d in dists:
            s = d / cell
            hh = map_coordinates(h32, [np.clip(rows + np.sin(a) * s, 0, n0 - 1),
                                       np.clip(cols + np.cos(a) * s, 0, n1 - 1)], order=1, mode="nearest")
            np.maximum(best, (hh - h32) / d, out=best)
        ao += 1.0 - np.sin(np.arctan(best))
    return ao / dirs


def crease_normals(v, f, crease_deg):
    """Per-corner normals: a corner averages only the faces around its vertex
    within crease_deg of its own face, so sharper edges stay hard. Returns new
    vertices, normals, faces (vertices split where the normals differ)."""
    e1 = v[f[:, 1]] - v[f[:, 0]]
    e2 = v[f[:, 2]] - v[f[:, 0]]
    fn = np.cross(e2, e1)  # y up for counter-clockwise seen from above
    if fn[:, 1].mean() < 0:
        fn = -fn
    area = np.linalg.norm(fn, axis=1)
    fu = fn / np.maximum(area, 1e-12)[:, None]
    nf = len(f)
    corner_v = f.reshape(-1)
    corner_f = np.repeat(np.arange(nf), 3)
    # faces of each vertex (CSR)
    order = np.argsort(corner_v, kind="stable")
    sv, sf = corner_v[order], corner_f[order]
    start = np.searchsorted(sv, np.arange(len(v) + 1))
    cnt = np.diff(start)
    # pairs (corner, face around the same vertex)
    reps = cnt[corner_v]
    pc = np.repeat(np.arange(3 * nf), reps)
    offs = np.arange(len(pc)) - np.repeat(np.cumsum(reps) - reps, reps)
    pg = sf[np.repeat(start[corner_v], reps) + offs]
    ok = np.einsum("ij,ij->i", fu[corner_f[pc]], fu[pg]) >= np.cos(np.radians(crease_deg))
    acc = np.zeros((3 * nf, 3))
    np.add.at(acc, pc[ok], fn[pg[ok]])
    cn = acc / np.linalg.norm(acc, axis=1, keepdims=True)
    # weld corners of one vertex whose normals agree
    q = np.round(cn * 512).astype(np.int32)
    key = np.concatenate([corner_v[:, None], q], 1)
    uk, inv = np.unique(key, axis=0, return_inverse=True)
    nv = v[uk[:, 0]]
    nn = np.zeros((len(uk), 3))
    np.add.at(nn, inv.reshape(-1), cn)
    nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    return nv, nn, inv.reshape(-1, 3)


def add_skirt(v, n, f, half):
    """Hang a SKIRT_M wall from the border edges (hides gaps to the far terrain)."""
    a = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), axis=1)
    u, c = np.unique(a, axis=0, return_counts=True)
    b = u[c == 1]
    on = lambda p: (np.abs(np.abs(p[:, 0]) - half) < 0.5) | (np.abs(np.abs(p[:, 2]) - half) < 0.5)
    b = b[on(v[b[:, 0]]) & on(v[b[:, 1]])]
    i0 = len(v)
    pa, pb = v[b[:, 0]], v[b[:, 1]]
    out = np.zeros_like(pa)
    mid = (pa + pb) / 2
    sx = np.abs(np.abs(mid[:, 0]) - half) < 0.5
    out[sx, 0] = np.sign(mid[sx, 0])
    out[~sx, 2] = np.sign(mid[~sx, 2])
    nv = np.concatenate([pa, pb, pa - [0, SKIRT_M, 0], pb - [0, SKIRT_M, 0]])
    nn = np.concatenate([out] * 4)
    k = len(b)
    ia, ib, ja, jb = i0 + np.arange(k), i0 + k + np.arange(k), i0 + 2 * k + np.arange(k), i0 + 3 * k + np.arange(k)
    nf = np.concatenate([np.stack([ia, ja, ib], 1), np.stack([ib, ja, jb], 1),
                         np.stack([ia, ib, ja], 1), np.stack([ib, jb, ja], 1)])  # both sides
    return np.concatenate([v, nv]), np.concatenate([n, nn]), np.concatenate([f, nf])


def process(key, title, lat, lon, cache):
    print(title)
    e, n = TO_LV95.transform(lon, lat)
    # summit: highest 2 m sample within SEARCH_M
    a, tr, _ = swiss_mosaic(e - SEARCH_M, n - SEARCH_M, e + SEARCH_M, n + SEARCH_M, cache)
    r, c = np.unravel_index(np.argmax(a), a.shape)
    se, sn = tr * (c + 0.5, r + 0.5)
    ph = float(a[r, c])
    # centre on the 2 m grid lines (tiles start at whole km), so every
    # sample of the square is a real one, not resampled
    se, sn = round(se / 2.0) * 2.0, round(sn / 2.0) * 2.0
    slon, slat = TO_WGS.transform(se, sn)
    print("  summit %.5f, %.5f  %.1f m  (%.0f m from the given point)" % (slat, slon, ph, np.hypot(se - e, sn - n)))
    # near: 2 m, NEAR_M square centred on the summit
    half = NEAR_M / 2
    h2, tr2, nt = swiss_mosaic(se - half, sn - half, se + half, sn + half, cache)
    print("  near: %d tiles, %s samples" % (nt, h2.shape))
    # far: GLO-30 reprojected to LV95 around it
    arr, trg = pd.mosaic(slat, slon, FAR_M / 2 * 1.5, cache)
    far = np.zeros((FAR_N, FAR_N))
    ftr = from_origin(se - FAR_M / 2, sn + FAR_M / 2, FAR_CELL, FAR_CELL)
    reproject(arr.astype(np.float32), far, src_transform=trg, src_crs="EPSG:4326", dst_transform=ftr,
              dst_crs="EPSG:2056", resampling=Resampling.bilinear)
    base = float(min(far.min(), h2.min()))
    # heights relative to the lowest point, exaggerated
    rel2 = (h2 - base) * EXAGGERATION
    # 4 m working grid: 2 x 2 means; normals from the full 2 m grid
    m = NEAR_N
    rel4 = rel2[: 2 * m, : 2 * m].reshape(m, 2, m, 2).mean((1, 3))
    n2 = normals(gaussian_filter(rel2, NORMAL_SIGMA_M / 2.0), 2.0)
    n4 = n2[: 2 * m, : 2 * m].reshape(m, 2, m, 2, 3).mean((1, 3))
    n4 /= np.linalg.norm(n4, axis=-1, keepdims=True)
    # far grid takes the near heights where they overlap (for AO, camera)
    relf = (far - base) * EXAGGERATION
    i0 = int(round((FAR_M - NEAR_M) / 2 / FAR_CELL))
    nb = int(NEAR_M / FAR_CELL)
    relf[i0: i0 + nb, i0: i0 + nb] = zoom(rel4, nb / m, order=1)
    relf = np.maximum(relf, 0)
    top = float(max(relf.max(), rel4.max()))
    print("  bake AO")
    ao_far = horizon_ao(relf, FAR_CELL, 4000.0)
    t = (np.arange(m) + 0.5) * CELL - half
    gx, gz = np.meshgrid(t, t)  # gz: south
    ao_big = map_coordinates(ao_far, [(gz + FAR_M / 2) / FAR_CELL - 0.5, (gx + FAR_M / 2) / FAR_CELL - 0.5],
                             order=1, mode="nearest")
    ao_near = horizon_ao(rel4, CELL, 600.0) * ao_big
    nf = normals(relf, FAR_CELL)
    # mesh from the 4 m grid, reduced where the surface is simple
    print("  mesh: %d triangles before" % (2 * (m - 1) ** 2))
    v = np.stack([gx.ravel(), rel4.ravel(), gz.ravel()], 1)
    idx = np.arange(m * m).reshape(m, m)
    q00, q10, q01, q11 = idx[:-1, :-1].ravel(), idx[:-1, 1:].ravel(), idx[1:, :-1].ravel(), idx[1:, 1:].ravel()
    f = np.concatenate([np.stack([q00, q01, q10], 1), np.stack([q10, q01, q11], 1)])
    simp = pyfqmr.Simplify()
    simp.setMesh(v, f)
    simp.simplify_mesh(target_count=MAX_TRIS - 16 * m, aggressiveness=7, preserve_border=True, verbose=False)
    v, f, _ = simp.getMesh()
    v, f = v.astype(np.float64), f.astype(np.int64)
    # (the skirt adds 4 triangles per border edge: 4 sides x ~m edges)
    print("  mesh: %d triangles after" % len(f))
    v, nrm, f = crease_normals(v, f, CREASE_DEG)
    # skirt at the (preserved) border; vertices sit at cell centres
    v, nrm, f = add_skirt(v, nrm, f, half - CELL / 2)
    print("  mesh: %d vertices, %d triangles with the skirt" % (len(v), len(f)))
    # winding: Godot front faces are clockwise seen from the front (above)
    e1 = v[f[:, 1]] - v[f[:, 0]]
    e2 = v[f[:, 2]] - v[f[:, 0]]
    up = np.cross(e1, e2)[:, 1]
    top_faces = np.abs(up) > 1e-9
    flip = top_faces & (up > 0)
    f[flip] = f[flip][:, [0, 2, 1]]

    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, key + "_near.mesh"), "wb") as fh:
        fh.write(v.astype("<f4").tobytes())
        fh.write(nrm.astype("<f4").tobytes())
        fh.write(f.astype("<u4").tobytes())
    unpack_rgb(n4, ao_near).save(os.path.join(OUT, key + "_near_nao.png"))
    # zones (for colours): slope averaged over ~120 m, concavity (gullies > 0.5)
    zm = int(NEAR_M / ZONE_CELL)
    rel8 = rel4[: zm * 2, : zm * 2].reshape(zm, 2, zm, 2).mean((1, 3))
    nz_ = normals(gaussian_filter(rel8, ZONE_SLOPE_SIGMA_M / ZONE_CELL), ZONE_CELL)
    conc = gaussian_filter(rel8, 50.0 / ZONE_CELL) - gaussian_filter(rel8, 10.0 / ZONE_CELL)
    zrgb = np.stack([nz_[..., 0] * 0.5 + 0.5, nz_[..., 2] * 0.5 + 0.5, np.clip(0.5 + conc / 40.0, 0, 1)], -1)
    Image.fromarray(np.round(zrgb * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, key + "_near_zone.png"))
    unpack_rgb(nf, ao_far).save(os.path.join(OUT, key + "_far_nao.png"))
    qf = np.clip(np.round(relf / top * 65535.0), 0, 65535).astype("<u2")
    qf.tofile(os.path.join(OUT, key + "_far.r16"))
    meta = {
        "title": title,
        "source": "near: swissALTI3D 2 m (c) swisstopo; far: Copernicus GLO-30 (c) ESA / DLR / Airbus",
        "summit_lat": round(slat, 6), "summit_lon": round(slon, 6),
        "summit_lv95": [round(se, 1), round(sn, 1)], "summit_m": round(ph, 1), "base_m": round(base, 1),
        "exaggeration": EXAGGERATION, "height_m": top,
        "near_size_m": NEAR_M, "near_cell_m": CELL, "near_grid": m,
        "near_vertices": len(v), "near_triangles": len(f), "crease_deg": CREASE_DEG, "normal_sigma_m": NORMAL_SIGMA_M, "zone_cell_m": ZONE_CELL, "skirt_m": SKIRT_M,
        "size_m": FAR_M, "grid": FAR_N, "far_cell_m": FAR_CELL,
        "format": "near.mesh: float32 xyz * V, float32 normal * V, uint32 index * 3T; x east, y up, z south; "
                  "far.r16: uint16 LE, row 0 = north, height = v/65535*height_m; *_nao.png: RGB normal x, z, AO",
    }
    json.dump(meta, open(os.path.join(OUT, key + ".json"), "w"), indent=1)
    print("  relief %.0f m after x%.1f" % (top, EXAGGERATION))


def main():
    cache = sys.argv[1]
    keys = sys.argv[2:]
    os.makedirs(cache, exist_ok=True)
    for p in PEAKS:
        if not keys or p[0] in keys:
            process(*p, cache)


if __name__ == "__main__":
    main()
