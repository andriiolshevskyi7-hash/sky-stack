#!/usr/bin/env python3
"""Mountain casting: cut real Copernicus GLO-30 heights around a peak, offline.

Run once; the scene only reads the files this writes (nothing is generated at
start-up).

For each peak:
  * downloads the 1x1 degree GLO-30 tiles that cover the area (cached),
  * finds the highest sample within SEARCH_M of the given approximate point
    and puts it in the centre,
  * resamples a SIZE_M x SIZE_M square onto a regular grid in metres (the
    source grid is in degrees: one degree of longitude is cos(lat) shorter
    than one degree of latitude, so without this the mountain is squashed),
  * subtracts the lowest point, multiplies by EXAGGERATION and stores 16-bit
    heights: <name>.r16 (raw little-endian uint16, for Godot), <name>.png
    (16-bit greyscale, for looking at) and <name>.json (scale).

Usage: python3 tools/mountain_test/prepare_dem.py [cache_dir]
Needs: numpy, scipy, rasterio, pillow.
"""
import json
import math
import os
import sys
import urllib.request

import numpy as np
import rasterio
from rasterio.merge import merge
from PIL import Image
from scipy.ndimage import map_coordinates

PEAKS = [
    ("monviso", "Monte Viso", 44.667, 7.090),
    ("robson", "Mount Robson", 53.110, -119.156),
    ("weisshorn", "Weisshorn", 46.101, 7.716),
]
SIZE_M = 20000.0       # side of the square
GRID = 1024            # samples per side (~19.5 m step; source is ~30 m)
SEARCH_M = 3000.0      # look for the summit this far from the given point
EXAGGERATION = 1.3
BUCKET = "https://copernicus-dem-30m.s3.amazonaws.com"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "mountain_test")
M_PER_DEG_LAT = 111132.0


def m_per_deg_lon(lat):
    return 111320.0 * math.cos(math.radians(lat))


def tile_name(lat_i, lon_i):
    ns = "N" if lat_i >= 0 else "S"
    ew = "E" if lon_i >= 0 else "W"
    return "Copernicus_DSM_COG_10_%s%02d_00_%s%03d_00_DEM" % (ns, abs(lat_i), ew, abs(lon_i))


def fetch(name, cache):
    path = os.path.join(cache, name + ".tif")
    if not os.path.exists(path):
        url = "%s/%s/%s.tif" % (BUCKET, name, name)
        print("  download", name)
        urllib.request.urlretrieve(url, path + ".part")
        os.replace(path + ".part", path)
    return path


def mosaic(lat, lon, half_m, cache):
    dlat = half_m / M_PER_DEG_LAT
    dlon = half_m / m_per_deg_lon(lat)
    paths = []
    for la in range(math.floor(lat - dlat), math.floor(lat + dlat) + 1):
        for lo in range(math.floor(lon - dlon), math.floor(lon + dlon) + 1):
            paths.append(fetch(tile_name(la, lo), cache))
    srcs = [rasterio.open(p) for p in paths]
    # GLO-30 is finer in longitude near the equator than at 53 N; merge at the
    # finest resolution so nothing is lost, bounds trimmed to what we need.
    bounds = (lon - dlon, lat - dlat, lon + dlon, lat + dlat)
    res = (min(s.res[0] for s in srcs), min(s.res[1] for s in srcs))
    arr, tr = merge(srcs, bounds=bounds, res=res, resampling=rasterio.enums.Resampling.bilinear)
    for s in srcs:
        s.close()
    return arr[0].astype(np.float64), tr


def sample(arr, tr, lats, lons):
    inv = ~tr
    cols, rows = inv * (lons, lats)
    # pixel-is-area: centre of pixel (0,0) is at index 0.5 in transform space
    return map_coordinates(arr, [rows - 0.5, cols - 0.5], order=3, mode="nearest")


def process(key, title, lat0, lon0, cache):
    print(title)
    half = SIZE_M / 2 + SEARCH_M + 2000
    arr, tr = mosaic(lat0, lon0, half, cache)
    # 1. summit: highest sample within SEARCH_M of the given point
    rows, cols = np.indices(arr.shape)
    lons, lats = tr * (cols + 0.5, rows + 0.5)
    dx = (lons - lon0) * m_per_deg_lon(lat0)
    dy = (lats - lat0) * M_PER_DEG_LAT
    mask = dx * dx + dy * dy <= SEARCH_M * SEARCH_M
    i = np.argmax(np.where(mask, arr, -1e9))
    plat, plon, ph = float(lats.flat[i]), float(lons.flat[i]), float(arr.flat[i])
    print("  summit %.5f, %.5f  %.0f m  (%.0f m from the given point)"
          % (plat, plon, ph, math.hypot(dx.flat[i], dy.flat[i])))
    # 2. regular metric grid centred on the summit; row 0 = north
    step = SIZE_M / (GRID - 1)
    t = (np.arange(GRID) - (GRID - 1) / 2) * step
    gx, gy = np.meshgrid(t, -t)  # x east, y north
    glon = plon + gx / m_per_deg_lon(plat)
    glat = plat + gy / M_PER_DEG_LAT
    h = sample(arr, tr, glat, glon)
    hmin = float(h.min())
    rel = (h - hmin) * EXAGGERATION
    top = float(rel.max())
    q = np.clip(np.round(rel / top * 65535.0), 0, 65535).astype("<u2")
    os.makedirs(OUT, exist_ok=True)
    q.tofile(os.path.join(OUT, key + ".r16"))
    Image.fromarray(q.astype(np.uint16)).save(os.path.join(OUT, key + ".png"))
    meta = {
        "title": title, "source": "Copernicus GLO-30 DEM (c) ESA / DLR / Airbus",
        "summit_lat": round(plat, 6), "summit_lon": round(plon, 6),
        "summit_m": round(ph, 1), "min_m": round(hmin, 1),
        "size_m": SIZE_M, "grid": GRID, "step_m": step,
        "exaggeration": EXAGGERATION, "height_m": top,
        "format": "r16: raw uint16 LE, row 0 = north, col 0 = west; height = v/65535*height_m",
    }
    with open(os.path.join(OUT, key + ".json"), "w") as f:
        json.dump(meta, f, indent=1)
    print("  relief %.0f m -> %.0f m after x%.1f" % (ph - hmin, top, EXAGGERATION))


def main():
    cache = sys.argv[1] if len(sys.argv) > 1 else os.path.join(OUT, ".cache")
    os.makedirs(cache, exist_ok=True)
    for p in PEAKS:
        process(*p, cache)


if __name__ == "__main__":
    main()
