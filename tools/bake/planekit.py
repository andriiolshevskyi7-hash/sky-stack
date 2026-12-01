"""Toolkit for the offline plane bakes: smooth parametric surfaces (lofted
fuselages, airfoil wings and tails), meshing into OBJ parts, and painting the
texture atlas texel by texel from the same surface functions (so camouflage,
panel lines and markings sit exactly on the 3D shape).

A surface is fn(u, v) -> (N, 3) points for arrays u, v in [0, 1]. A Patch
maps it to a rectangle of the texture atlas. Parts are lists of patches.
Model space: metres, +Y up, nose towards -Z, right wing +X.
"""
import json
import os

import numpy as np
from PIL import Image


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def interp(table, x):
    """Piecewise-smooth profile: table = [(x, value), ...]."""
    xs = np.array([t[0] for t in table])
    ys = np.array([t[1] for t in table])
    # monotone cubic (PCHIP-like) for smooth, overshoot-free profiles
    x = np.clip(x, xs[0], xs[-1])
    h = np.diff(xs)
    d = np.diff(ys) / h
    m = np.zeros_like(ys)
    for k in range(1, len(xs) - 1):
        if d[k - 1] * d[k] > 0:
            w1 = 2 * h[k] + h[k - 1]
            w2 = h[k] + 2 * h[k - 1]
            m[k] = (w1 + w2) / (w1 / d[k - 1] + w2 / d[k])
    m[0] = d[0]
    m[-1] = d[-1]
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(xs) - 2)
    t = (x - xs[i]) / h[i]
    t2 = t * t
    t3 = t2 * t
    return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
            + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1])


def naca(f, thick, camber=0.02, top=True):
    """NACA 4-digit style section at chord fraction f: y / chord."""
    yt = 5 * thick * (0.2969 * np.sqrt(np.maximum(f, 0)) - 0.126 * f - 0.3516 * f ** 2 + 0.2843 * f ** 3 - 0.1036 * f ** 4)
    p = 0.4
    yc = np.where(f < p, camber / p ** 2 * (2 * p * f - f ** 2), camber / (1 - p) ** 2 * ((1 - 2 * p) + 2 * p * f - f ** 2))
    return yc + (yt if top else -yt)


class Patch:
    def __init__(self, fn, rect, nu, nv, outward=None, u_range=(0.0, 1.0), v_range=(0.0, 1.0), uv_rect=None, name=""):
        """fn(u, v) -> points; rect = atlas (x0, y0, w, h) in 0..1 for the
        whole (u, v) unit square (u -> x, v -> y); the patch spans u_range x
        v_range of it. outward(p) -> rough outward direction to orient the
        normals (default: away from the patch's centroid)."""
        self.fn = fn
        self.rect = rect
        self.nu = nu
        self.nv = nv
        self.outward = outward
        self.u_range = u_range
        self.v_range = v_range
        self.name = name


def _normals(fn, u, v, eps=1e-4):
    pu = (fn(np.minimum(u + eps, 1.0), v) - fn(np.maximum(u - eps, 0.0), v))
    pv = (fn(u, np.minimum(v + eps, 1.0)) - fn(u, np.maximum(v - eps, 0.0)))
    n = np.cross(pu, pv)
    ln = np.linalg.norm(n, axis=-1, keepdims=True)
    bad = ln[..., 0] < 1e-12
    if bad.any():
        # degenerate (a pole): step a little into the patch
        u2 = np.where(u < 0.5, u + 0.02, u - 0.02)
        v2 = np.where(v < 0.5, v + 0.02, v - 0.02)
        pu2 = (fn(np.minimum(u2 + eps, 1.0), v) - fn(np.maximum(u2 - eps, 0.0), v))
        pv2 = (fn(u, np.minimum(v2 + eps, 1.0)) - fn(u, np.maximum(v2 - eps, 0.0)))
        n2 = np.cross(pu2, pv2)
        n = np.where(bad[..., None], n2, n)
        ln = np.linalg.norm(n, axis=-1, keepdims=True)
    return n / np.maximum(ln, 1e-12)


def mesh_patch(p):
    us = np.linspace(p.u_range[0], p.u_range[1], p.nu + 1)
    vs = np.linspace(p.v_range[0], p.v_range[1], p.nv + 1)
    U, V = np.meshgrid(us, vs, indexing="ij")
    u = U.ravel()
    v = V.ravel()
    pts = p.fn(u, v)
    nrm = _normals(p.fn, u, v)
    out = p.outward(pts) if p.outward else pts - pts.mean(0)
    flip = np.sum(np.sum(nrm * out, -1)) < 0
    if flip:
        nrm = -nrm
    x0, y0, w, h = p.rect
    uv = np.stack([x0 + u * w, y0 + v * h], -1)
    tris = []
    W = p.nv + 1
    for i in range(p.nu):
        for j in range(p.nv):
            a = i * W + j
            b = a + W
            c = b + 1
            d = a + 1
            tris.append((a, b, c))
            tris.append((a, c, d))
    tris = np.array(tris, dtype=np.int64)
    # wind so the geometric normal agrees with the (outward) normals
    e1 = pts[tris[:, 1]] - pts[tris[:, 0]]
    e2 = pts[tris[:, 2]] - pts[tris[:, 0]]
    gn = np.cross(e1, e2)
    nn = nrm[tris[:, 0]] + nrm[tris[:, 1]] + nrm[tris[:, 2]]
    wrong = np.sum(gn * nn, -1) < 0
    tris[wrong] = tris[wrong][:, [0, 2, 1]]
    return pts, nrm, uv, tris


def write_obj(path, patches, ao_fn=None, flip_winding=False):
    """One OBJ per part (all patches merged). Godot reads front faces
    clockwise: flip_winding reverses the CCW-outward triangles."""
    vs, ns, ts, fs = [], [], [], []
    base = 0
    for p in patches:
        pts, nrm, uv, tris = mesh_patch(p)
        if flip_winding:
            tris = tris[:, [0, 2, 1]]
        vs.append(pts)
        ns.append(nrm)
        ts.append(uv)
        fs.append(tris + base)
        base += len(pts)
    V = np.concatenate(vs)
    N = np.concatenate(ns)
    T = np.concatenate(ts)
    F = np.concatenate(fs)
    with open(path, "w") as f:
        f.write("# baked by tools/bake (planekit)\n")
        f.write("".join("v %.5f %.5f %.5f\n" % tuple(x) for x in V))
        f.write("".join("vt %.6f %.6f\n" % (t[0], 1.0 - t[1]) for t in T))
        f.write("".join("vn %.4f %.4f %.4f\n" % tuple(x) for x in N))
        f.write("".join("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a + 1, a + 1, a + 1, b + 1, b + 1, b + 1, c + 1, c + 1, c + 1) for a, b, c in F))
    return len(V), len(F)


def paint_patches(atlas, patches, paint, part):
    """Fill each patch's atlas rect: paint(part, patch_name, pos, nrm, u, v)
    -> (H, W, 4) RGBA for the texels' surface points."""
    S = atlas.shape[0]
    for p in patches:
        x0, y0, w, h = p.rect
        px0 = int(round((x0 + p.u_range[0] * w) * S))
        px1 = int(round((x0 + p.u_range[1] * w) * S))
        py0 = int(round((y0 + p.v_range[0] * h) * S))
        py1 = int(round((y0 + p.v_range[1] * h) * S))
        if px1 <= px0 or py1 <= py0:
            continue
        # texel centres -> patch parameters (plus a 2-texel bleed margin)
        m = 2
        xs = np.arange(max(px0 - m, 0), min(px1 + m, S))
        ys = np.arange(max(py0 - m, 0), min(py1 + m, S))
        X, Y = np.meshgrid(xs, ys)
        u = np.clip(((X + 0.5) / S - x0) / w, p.u_range[0], p.u_range[1])
        v = np.clip(((Y + 0.5) / S - y0) / h, p.v_range[0], p.v_range[1])
        sh = u.shape
        pts = p.fn(u.ravel(), v.ravel())
        nrm = _normals(p.fn, u.ravel(), v.ravel())
        out = p.outward(pts) if p.outward else pts - pts.mean(0)
        if np.sum(np.sum(nrm * out, -1)) < 0:
            nrm = -nrm
        col = paint(part, p.name, pts.reshape(sh + (3,)), nrm.reshape(sh + (3,)), u, v)
        inner = (X >= px0) & (X < px1) & (Y >= py0) & (Y < py1)
        # bleed margin only where the atlas is still empty
        empty = atlas[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1, 3] == 0
        put = inner | empty
        region = atlas[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
        region[put] = col[put]


def save_atlas(path, atlas):
    Image.fromarray(np.clip(atlas * 255 + 0.5, 0, 255).astype(np.uint8), "RGBA").save(path)


def write_meta(path, meta):
    with open(path, "w") as f:
        json.dump(meta, f, indent=1)
