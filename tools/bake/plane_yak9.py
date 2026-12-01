#!/usr/bin/env python3
"""Offline bake of the Yakovlev Yak-9D (smooth model + texture), the VVS
opponent of the Winter Front. Reuses the Bf 109 bake's machinery
(plane_bf109.py: lofting, parts, atlas layout) with the Yak's own shape and
paint:

Shape: length 8.55 m, span 9.74 m, the long M-105 nose with a pointed
spinner, the belly radiator scoop behind the wing, raised framed canopy and
razorback, tapered wings with rounded tips, rounded tail.
Paint: AMT-4 green / AMT-6 black upper camouflage, AMT-7 light blue
undersides, red stars with white outlines (fuselage, fin, wing undersides),
red spinner, panel lines, exhaust soot, worn wing roots.

Writes assets/planes/yak9/ (same parts as the Bf 109).
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import plane_bf109 as K  # noqa: E402
from planekit import interp, smoothstep  # noqa: E402

K.OUT = os.path.join(K.ROOT, "assets", "planes", "yak9")
K.L = 8.55
K.S_SP = 0.6
K.ZOFF = 3.2
K.FUS = {
    "s": [0.6, 1.2, 2.0, 2.6, 3.3, 4.0, 4.8, 5.8, 6.8, 7.7, 8.3, 8.55],
    "hw": [0.36, 0.42, 0.44, 0.45, 0.44, 0.40, 0.34, 0.26, 0.19, 0.12, 0.06, 0.004],
    "ht": [0.36, 0.42, 0.46, 0.50, 0.52, 0.50, 0.46, 0.40, 0.34, 0.28, 0.2, 0.02],
    "hb": [0.38, 0.48, 0.50, 0.54, 0.58, 0.58, 0.48, 0.36, 0.25, 0.16, 0.08, 0.02],
    "yc": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.05, 0.1, 0.16, 0.22, 0.26, 0.28],
    "p": [2.1, 2.2, 2.3, 2.4, 2.6, 2.6, 2.5, 2.4, 2.3, 2.2, 2.2, 2.2],
}
K.SEMI = 4.87


def fuselage_point(s, th):
    hw = K.fus_prof("hw", s)
    ht = K.fus_prof("ht", s)
    hb = K.fus_prof("hb", s)
    yc = K.fus_prof("yc", s)
    p = K.fus_prof("p", s)
    sn = np.sin(th)
    cs = np.cos(th)
    # the belly radiator scoop behind the wing
    sc = smoothstep(3.55, 3.85, s) * (1.0 - smoothstep(4.9, 5.25, s))
    scoop = 0.17 * sc * np.exp(-((th - np.pi) / 0.5) ** 2)
    x = hw * K.spe(sn, p)
    y = yc + np.where(cs > 0, ht, hb + scoop) * K.spe(cs, p)
    return np.stack([x, y, s - K.ZOFF], -1)


def spinner_fn(u, v):
    s = u * K.S_SP
    r = 0.36 * np.clip(1.0 - (1.0 - s / K.S_SP) ** 2, 0.0, 1.0) ** 0.75
    th = v * 2 * np.pi
    return np.stack([r * np.sin(th), r * np.cos(th), s - K.ZOFF], -1)


def canopy_fn(u, v):
    s = 2.75 + u * 1.4
    hc = interp([(2.75, 0.0), (2.9, 0.2), (3.1, 0.36), (3.7, 0.38), (4.0, 0.3), (4.15, 0.0)], s)
    hw = interp([(2.75, 0.42), (3.1, 0.37), (3.7, 0.36), (4.15, 0.32)], s)
    base = K.fus_prof("yc", s) + K.fus_prof("ht", s) - 0.04
    th = (v - 0.5) * np.pi
    x = hw * K.spe(np.sin(th), 2.6)
    y = base + hc * K.spe(np.cos(th), 2.6)
    return np.stack([x, y, s - K.ZOFF], -1)


def wing(side):
    return K.Lifting(K.SEMI, 2.3, 2.78, 2.3, 0.95, 0.14, 0.1, 0.02, 0.84, (0, -0.4, 0), np.radians(6.0), "x", side)


def radiator_fn(side):
    # no underwing radiators on the Yak: the oil cooler intakes in the wing
    # roots, small
    def fn(u, v):
        s = 2.6 + u * 0.5
        th = v * 2 * np.pi
        x = side * 0.62 + 0.12 * K.spe(np.sin(th), 4.0)
        y = -0.42 - 0.05 + 0.05 * K.spe(np.cos(th), 4.0)
        return np.stack([x, y, s - K.ZOFF], -1)
    return fn


K.fuselage_point = fuselage_point
K.spinner_fn = spinner_fn
K.canopy_fn = canopy_fn
K.wing = wing
K.radiator_fn = radiator_fn
K.STAB = dict(semi=1.6, le0=7.25, le1=7.48, c0=1.0, c1=0.6, t0=0.1, t1=0.08, camber=0.0, round_from=0.6, pos=(0, 0.3, 0))
K.FIN = dict(semi=1.15, le0=7.15, le1=7.75, c0=1.32, c1=0.55, t0=0.09, t1=0.08, camber=0.0, round_from=0.5, pos=(0, 0.3, 0))
K.AIL = (0.5, 0.84, 0.74)
K.ELEV = (0.06, 0.94, 0.6)
K.RUD = (0.0, 0.94, 0.55)

AMT4 = np.array([0.25, 0.31, 0.18])
AMT6 = np.array([0.1, 0.11, 0.09])
AMT7 = np.array([0.5, 0.6, 0.7])
RED = np.array([0.7, 0.1, 0.08])
WHITE = K.WHITE
BLACK = K.BLACK


def star(a, b, R):
    """5-point star mask (point up = +b) of outer radius R at (a, b)."""
    ang = np.arctan2(a, b)
    r = np.hypot(a, b)
    k = np.mod(ang + np.pi / 5, 2 * np.pi / 5) - np.pi / 5   # angle from the nearest point
    ri = R * 0.382
    # star edge: line between the point (R, 0) and the notch (ri, pi/5)
    p1 = np.array([R, 0.0])
    p2 = np.array([ri * np.cos(np.pi / 5), ri * np.sin(np.pi / 5)])
    x = r * np.cos(np.abs(k))
    y = r * np.sin(np.abs(k))
    cross = (p2[0] - p1[0]) * (y - p1[1]) - (p2[1] - p1[1]) * (x - p1[0])
    return (cross >= 0) & (r < R)


def star_marking(a, b, R):
    """Red star, white then thin red outline: returns colour + mask."""
    outer = star(a, b, R * 1.18)
    white = star(a, b, R * 1.1)
    red = star(a, b, R)
    col = np.where(red[..., None], RED, np.where(white[..., None], WHITE, RED))
    return col, outer


def paint(part, name, P, N, u, v):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    s = z + K.ZOFF
    if name in ("dark", "exhaust", "pilot", "canopy", "mast"):
        return K._paint_bf(part, name, P, N, u, v)
    col = np.zeros(P.shape[:-1] + (3,))
    alpha = np.ones(P.shape[:-1])
    big = K.fbm3(P, 0.9, 3)
    fine = K.fbm3(P, 0.12, 5, 2)
    if name == "spinner":
        col[:] = RED * (0.85 + 0.2 * fine[..., None])
        return np.concatenate([col, alpha[..., None]], -1)
    if name == "radiator":
        col[:] = AMT7 * 0.8
        return np.concatenate([col, alpha[..., None]], -1)
    up = N[..., 1]
    # green / black wavy camouflage on top and sides, blue below
    w = K.fbm3(P * np.array([1.0, 1.0, 0.7]), 0.7, 41)
    camo = np.where((w > 0.52)[..., None], AMT6, AMT4)
    is_wing = name.startswith(("wing", "stab", "ail", "elev"))
    if is_wing:
        topm = smoothstep(-0.15, 0.15, up)
    else:
        topm = smoothstep(-0.55, -0.25, up)
    col = camo * topm[..., None] + AMT7 * (1 - topm)[..., None]
    # cockpit interior under the glass
    if name == "fuselage":
        pit = (s > 2.85) & (s < 4.05) & (up > 0.85) & (y > 0.42)
        col = np.where(pit[..., None], K.RLM66, col)
    # stars
    if name == "fuselage":
        c, m = star_marking(s - 5.7, y - 0.07, 0.36)
        m &= np.abs(N[..., 0]) > 0.35
        col = np.where(m[..., None], c, col)
    if name.startswith(("fin", "rud")):
        c, m = star_marking(s - 7.85, y - 0.95, 0.32)
        col = np.where(m[..., None], c, col)
    if name.startswith(("wing", "ail")):
        cs = np.abs(x) - 0.66 * K.SEMI
        c_, le_ = wing(1).chord_le(np.full_like(x, 0.66))
        c2, m = star_marking(cs, -(s - (le_ + c_ * 0.42)), 0.42)
        m &= up < 0
        col = np.where(m[..., None], c2, col)
    # panel lines, rivets, soot, wear
    pl = np.zeros_like(s)
    if name == "fuselage":
        for st in (0.62, 1.5, 2.3, 2.76, 4.1, 4.9, 5.9, 6.9, 7.7):
            pl = np.maximum(pl, K.line(s - st, 0.006))
        pl = np.maximum(pl, K.line(y - 0.12, 0.006) * (s < 2.3) * (np.abs(N[..., 0]) > 0.4))
        soot = smoothstep(0.95, 1.3, s) * np.exp(-((y - 0.1 - (s - 1.9) * 0.03) / (0.08 + (s - 1.0) * 0.06)) ** 2)
        soot *= (1 - smoothstep(2.0, 4.6, s)) * (np.abs(N[..., 0]) > 0.2) * (0.6 + 0.6 * fine)
        col = col * (1 - np.clip(soot, 0, 0.85)[..., None]) + np.array([0.06, 0.06, 0.06]) * np.clip(soot, 0, 0.85)[..., None]
    elif name.startswith(("wing", "ail")):
        eta = np.abs(x) / K.SEMI
        c_, le_ = wing(1).chord_le(eta)
        f = (s - le_) / c_
        for e in np.arange(0.1, 1.0, 0.08):
            pl = np.maximum(pl, 0.45 * K.line(eta - e, 0.0012) * (f > 0.05) * (f < 0.72))
        pl = np.maximum(pl, K.line((f - 0.74) * c_, 0.006) * (eta > 0.08) * (eta < 0.84))
        pl = np.maximum(pl, K.line((f - 0.3) * c_, 0.005) * 0.6)
        wear = (eta < 0.18) & (f < 0.5) & (up > 0) & (K.fbm3(P, 0.05, 31, 2) > 0.62 - 0.12 * (0.18 - eta) / 0.18)
        col = np.where(wear[..., None], K.ALU, col)
        col *= (0.75 + 0.25 * smoothstep(0.42, 0.9, np.abs(x)))[..., None]
    col = col * (1 - 0.5 * pl[..., None])
    col = col * (0.92 + 0.14 * big[..., None]) * (0.96 + 0.06 * fine[..., None])
    return np.concatenate([np.clip(col, 0, 1), alpha[..., None]], -1)


K._paint_bf = K.paint
K.paint = paint

if __name__ == "__main__":
    K.main()
    mp = os.path.join(K.OUT, "meta.json")
    with open(mp) as f:
        meta = json.load(f)
    meta["name"] = "Yak-9D"
    with open(mp, "w") as f:
        json.dump(meta, f, indent=1)
