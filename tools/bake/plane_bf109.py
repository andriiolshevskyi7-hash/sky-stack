#!/usr/bin/env python3
"""Offline bake of the Messerschmitt Bf 109 G-6 (smooth model + texture).

Shape from the published three-view dimensions: length 8.95 m, span
9.92 m, the cowling with the G-6 gun bulges, the framed canopy, rounded
F/G wing tips, ailerons, elevators and rudder as separate moving parts,
underwing radiators, exhaust stacks, the spinner.
Paint: an Eastern Front G-6 in RLM 74/75 over 76 with fuselage mottling,
yellow lower cowling, fuselage band and wingtip undersides, black-green
spinner with the white spiral, Balkenkreuze (no swastika), panel lines,
rivets, worn paint at the wing roots, exhaust soot.

Writes assets/planes/bf109/: body.obj, ail_l.obj, ail_r.obj, elev.obj,
rudder.obj, spinner.obj, canopy.obj, paint.png (RGBA atlas), meta.json.
Run: python3 tools/bake/plane_bf109.py  (then godot --headless --import)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from planekit import Patch, interp, naca, paint_patches, save_atlas, smoothstep, write_meta, write_obj  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "planes", "bf109")
TEX = 2048
ZOFF = 3.3            # model z = s - ZOFF (s: metres from the spinner tip)
L = 8.95

# ------------------------------------------------------------ fuselage

S_SP = 0.62           # spinner base / cowling front
FUS = {   # s: half width, top (above centre), bottom (below centre), centre y, squareness
    "s": [0.62, 1.0, 1.6, 2.4, 2.65, 3.2, 3.9, 4.6, 5.5, 6.5, 7.5, 8.3, 8.8, 8.95],
    "hw": [0.40, 0.46, 0.47, 0.47, 0.46, 0.44, 0.42, 0.37, 0.31, 0.24, 0.17, 0.11, 0.05, 0.004],
    "ht": [0.40, 0.46, 0.52, 0.58, 0.60, 0.56, 0.55, 0.50, 0.44, 0.38, 0.34, 0.30, 0.20, 0.02],
    "hb": [0.42, 0.52, 0.55, 0.58, 0.60, 0.62, 0.62, 0.55, 0.46, 0.36, 0.26, 0.18, 0.08, 0.02],
    "yc": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.03, 0.08, 0.14, 0.2, 0.27, 0.3, 0.32],
    "p": [2.2, 2.3, 2.4, 2.4, 2.5, 2.6, 2.6, 2.5, 2.4, 2.3, 2.25, 2.2, 2.2, 2.2],
}


def fus_prof(key, s):
    return interp(list(zip(FUS["s"], FUS[key])), s)


def spe(c, p):
    return np.sign(c) * np.abs(c) ** (2.0 / p)


def fuselage_point(s, th):
    hw = fus_prof("hw", s)
    ht = fus_prof("ht", s)
    hb = fus_prof("hb", s)
    yc = fus_prof("yc", s)
    p = fus_prof("p", s)
    sn = np.sin(th)
    cs = np.cos(th)
    # G-6 "Beulen": gun bulges on the cowling shoulders
    bump = smoothstep(1.45, 1.75, s) * (1.0 - smoothstep(2.15, 2.45, s))
    bulge = 0.085 * bump * (np.exp(-((th - 0.62) / 0.24) ** 2) + np.exp(-((th - (2 * np.pi - 0.62)) / 0.24) ** 2))
    # oil cooler under the nose
    oc = smoothstep(0.95, 1.15, s) * (1.0 - smoothstep(1.75, 1.95, s))
    oil = 0.12 * oc * np.exp(-((th - np.pi) / 0.45) ** 2)
    # supercharger intake, left side
    sc = smoothstep(1.7, 1.8, s) * (1.0 - smoothstep(2.05, 2.15, s))
    intake = 0.1 * sc * np.exp(-((th - 1.5 * np.pi) / 0.2) ** 2)
    x = (hw + bulge * 0.6 + intake) * spe(sn, p)
    y = yc + np.where(cs > 0, ht + bulge, hb + oil) * spe(cs, p)
    return np.stack([x, y, s - ZOFF], -1)


def fus_fn(u, v):
    s = S_SP + u * (L - S_SP)
    return fuselage_point(s, v * 2 * np.pi)


def fus_out(p):
    c = np.stack([np.zeros(len(p)), np.full(len(p), 0.1), p[:, 2]], -1)
    return p - c


def spinner_fn(u, v):
    s = u * S_SP
    r = 0.385 * np.clip(1.0 - (1.0 - s / S_SP) ** 2, 0.0, 1.0) ** 0.55
    th = v * 2 * np.pi
    return np.stack([r * np.sin(th), r * np.cos(th), s - ZOFF], -1)


# ------------------------------------------------------------ canopy

def canopy_fn(u, v):
    s = 2.6 + u * 1.4
    hc = interp([(2.6, 0.0), (2.75, 0.2), (2.97, 0.37), (3.5, 0.4), (3.8, 0.36), (3.95, 0.12), (4.0, 0.0)], s)
    hw = interp([(2.6, 0.43), (3.0, 0.38), (3.6, 0.37), (4.0, 0.33)], s)
    base = fus_prof("yc", s) + fus_prof("ht", s) - 0.04
    th = (v - 0.5) * np.pi     # -pi/2 left sill .. 0 top .. pi/2 right sill
    x = hw * spe(np.sin(th), 3.2)
    y = base + hc * spe(np.cos(th), 3.2)
    return np.stack([x, y, s - ZOFF], -1)


def pilot_fn(u, v):
    th = u * np.pi
    ph = v * 2 * np.pi
    r = 0.135
    return np.stack([r * np.sin(th) * np.cos(ph), 0.72 + r * np.cos(th) * 1.1, 3.45 - ZOFF + r * np.sin(th) * np.sin(ph)], -1)


# ------------------------------------------------------------ wings

SEMI = 4.96


class Lifting:
    """A tapered surface with a rounded tip: span along `axis` ('x' wing /
    stab, 'y' fin). le(eta) / chord(eta) in s; thickness; root offset."""

    def __init__(self, semi, le0, le1, c0, c1, t0, t1, camber, round_from, pos, dihedral=0.0, axis="x", side=1):
        self.__dict__.update(locals())

    def chord_le(self, eta):
        c = self.c0 + (self.c1 - self.c0) * eta
        le = self.le0 + (self.le1 - self.le0) * eta
        g = np.clip((eta - self.round_from) / (1.0 - self.round_from), 0.0, 1.0)
        cr = c * np.sqrt(np.clip(1.0 - g * g, 0.0, 1.0))
        le = le + (c - cr) * 0.45          # round both edges about ~45% chord
        return np.maximum(cr, 1e-4), le

    def point(self, eta, f, top):
        c, le = self.chord_le(eta)
        th = self.t0 + (self.t1 - self.t0) * eta
        yy = naca(f, th, self.camber, top) * c
        s = le + f * c
        span = eta * self.semi
        if self.axis == "x":
            x = self.side * span
            y = self.pos[1] + span * np.tan(self.dihedral) + yy
            return np.stack([x, y, s - ZOFF], -1)
        x = yy * (1 if top else 1)        # fin: 'top' = right side
        y = self.pos[1] + span
        return np.stack([x, y, s - ZOFF], -1)

    def fn(self, top, f0=0.0, f1=1.0):
        return lambda u, v: self.point(u, f0 + v * (f1 - f0), top)

    def strip(self, f):
        """Closing face at chord fraction f (between top and bottom)."""
        def g(u, v):
            a = self.point(u, np.full_like(u, f), True)
            b = self.point(u, np.full_like(u, f), False)
            return a + (b - a) * v[:, None]
        return g


def wing(side):
    return Lifting(SEMI, 2.45, 2.62, 1.97, 0.98, 0.142, 0.114, 0.02, 0.86, (0, -0.42, 0), np.radians(6.5), "x", side)


STAB = dict(semi=1.52, le0=7.6, le1=7.86, c0=0.98, c1=0.58, t0=0.1, t1=0.08, camber=0.0, round_from=0.72, pos=(0, 0.6, 0))
FIN = dict(semi=1.0, le0=7.52, le1=7.95, c0=1.2, c1=0.62, t0=0.09, t1=0.08, camber=0.0, round_from=0.62, pos=(0, 0.45, 0))
AIL = (0.56, 0.86, 0.72)     # eta from, eta to, chord fraction of the hinge
ELEV = (0.06, 0.94, 0.6)
RUD = (0.0, 0.95, 0.56)


def wing_patches(w, rect, name):
    """Wing in three spanwise pieces, the aileron bay closed by a strip."""
    x0, y0, ww, hh = rect
    top = (x0, y0, ww, hh * 0.5)
    bot = (x0, y0 + hh * 0.5, ww, hh * 0.5)
    a0, a1, fh = AIL
    out = lambda p: np.stack([np.zeros(len(p)), np.sign(p[:, 1] - (-0.42 + np.abs(p[:, 0]) * 0.114)), np.zeros(len(p))], -1)
    ps = []
    for tp, r in ((True, top), (False, bot)):
        f = w.fn(tp)
        ps.append(Patch(f, r, 20, 28, out, (0.0, a0), (0, 1), name=name + ("_top" if tp else "_bot")))
        ps.append(Patch(f, r, 18, 22, out, (a0, a1), (0, fh), name=name + ("_top" if tp else "_bot")))
        ps.append(Patch(f, r, 10, 28, out, (a1, 1.0), (0, 1), name=name + ("_top" if tp else "_bot")))
    strip_rect = (0.45, 0.82, 0.05, 0.05)
    ps.append(Patch(lambda u, v, g=w.strip(fh): g(a0 + u * (a1 - a0), v), strip_rect, 8, 2,
                    lambda p: np.tile([0, 0, 1.0], (len(p), 1)), name="dark"))
    return ps


def surface_patches(w, rect, name, span, fh, outward, hinge_part=False, nu=20, nv=24):
    """Fixed part (hinge_part=False) or the moving surface behind the hinge."""
    x0, y0, ww, hh = rect
    top = (x0, y0, ww, hh * 0.5)
    bot = (x0, y0 + hh * 0.5, ww, hh * 0.5)
    e0, e1 = span
    ps = []
    for tp, r in ((True, top), (False, bot)):
        f = w.fn(tp)
        if hinge_part:
            ps.append(Patch(f, r, nu, nv // 2, outward, (e0, e1), (fh, 1.0), name=name + ("_top" if tp else "_bot")))
        else:
            ps.append(Patch(f, r, nu, nv, outward, (0.0, e0), (0, 1), name=name + ("_top" if tp else "_bot")))
            ps.append(Patch(f, r, nu, nv, outward, (e0, e1), (0, fh), name=name + ("_top" if tp else "_bot")))
            ps.append(Patch(f, r, max(4, nu // 3), nv, outward, (e1, 1.0), (0, 1), name=name + ("_top" if tp else "_bot")))
    strip = w.strip(fh)
    nm = (lambda p: np.tile([0, 0, -1.0], (len(p), 1))) if hinge_part else (lambda p: np.tile([0, 0, 1.0], (len(p), 1)))
    ps.append(Patch(lambda u, v: strip(e0 + u * (e1 - e0), v), (0.45, 0.87, 0.05, 0.05), 8, 2, nm, name="dark"))
    return ps


# ------------------------------------------------------------ small parts

def box_rail(s0, s1, y0, x_side, w, h, n_stacks=0):
    """A rounded rectangular tube along s on the fuselage side (exhausts,
    radiators). n_stacks > 0 pinches it into separate stubs."""
    def fn(u, v):
        s = s0 + u * (s1 - s0)
        th = v * 2 * np.pi
        k = 1.0
        if n_stacks:
            k = 0.35 + 0.65 * np.abs(np.sin(u * n_stacks * np.pi)) ** 0.5
        x = x_side + w * k * spe(np.sin(th), 3.0)
        y = y0 + h * k * spe(np.cos(th), 3.0)
        return np.stack([x, y, s - ZOFF], -1)
    return fn


def radiator_fn(side):
    def fn(u, v):
        s = 2.95 + u * 1.25
        th = v * 2 * np.pi
        x0 = side * 1.05
        y_w = -0.42 + 1.05 * 0.114 - 0.07
        depth = 0.2 * smoothstep(0.0, 0.25, u) * (1.0 - 0.3 * smoothstep(0.7, 1.0, u)) + 0.01
        x = x0 + 0.33 * spe(np.sin(th), 4.0)
        y = y_w - depth * 0.5 + depth * 0.5 * spe(np.cos(th), 4.0)
        return np.stack([x, y, s - ZOFF], -1)
    return fn


def mast_fn(u, v):
    s = 4.15 + v * 0.3 - u * 0.12
    y = 0.53 + u * 0.32
    th = v * 2 * np.pi
    return np.stack([0.012 * np.sin(th) * (1 - u * 0.6), y, s - ZOFF + 0.0 * th], -1)


# ------------------------------------------------------------ paint

RLM74 = np.array([0.19, 0.22, 0.22])
RLM75 = np.array([0.29, 0.29, 0.33])
RLM76 = np.array([0.5, 0.56, 0.61])
RLM02 = np.array([0.36, 0.36, 0.31])
RLM70 = np.array([0.12, 0.15, 0.11])
RLM04 = np.array([0.8, 0.6, 0.1])
RLM66 = np.array([0.16, 0.16, 0.17])
WHITE = np.array([0.9, 0.9, 0.88])
BLACK = np.array([0.06, 0.06, 0.07])
ALU = np.array([0.64, 0.65, 0.66])


def vnoise(p, scale, seed=0):
    """Smooth 3D value noise (numpy) at points p (..., 3)."""
    q = p / scale + seed * 17.13
    i = np.floor(q)
    f = q - i
    f = f * f * (3 - 2 * f)

    def h(a):
        a = a.astype(np.int64)
        n = a[..., 0] * 73856093 ^ a[..., 1] * 19349663 ^ a[..., 2] * 83492791
        n = (n ^ (n >> 13)) * 1274126177
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0

    r = 0.0
    out = np.zeros(p.shape[:-1])
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * h(i + np.array([dx, dy, dz]))
    return out + r


def fbm3(p, scale, seed=0, oct=3):
    s = 0
    a = 1
    n = 0
    for k in range(oct):
        s = s + vnoise(p, scale / 2 ** k, seed + k) * a
        n += a
        a *= 0.5
    return s / n


def line(d, w):
    """1 on a line at distance d (metres), w = half width."""
    return 1.0 - smoothstep(w * 0.5, w, np.abs(d))


def cross(a, b, size, outline_only=False):
    """Balkenkreuz in a local 2D frame (a, b metres from its centre).
    Returns (black, white) masks."""
    arm = size * 0.5
    bar = size * 0.12
    wb = size * 0.065
    inside_arm = lambda aa, bb, ww: (np.abs(aa) < arm) & (np.abs(bb) < ww)
    black = inside_arm(a, b, bar) | inside_arm(b, a, bar)
    # white borders: the corner L shapes (wider arms, clipped at the arm ends)
    white = (inside_arm(a, b, bar + wb) | inside_arm(b, a, bar + wb)) & ~black
    white &= (np.abs(a) < arm) & (np.abs(b) < arm)
    if outline_only:
        # wing tops: only the white L's and a thin black edge
        inner = (inside_arm(a, b, bar - size * 0.03) | inside_arm(b, a, bar - size * 0.03))
        black = black & ~inner
    return black.astype(float), white.astype(float)


def paint(part, name, P, N, u, v):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    s = z + ZOFF
    col = np.zeros(P.shape[:-1] + (3,))
    alpha = np.ones(P.shape[:-1])
    big = fbm3(P, 0.9, 3)
    fine = fbm3(P, 0.12, 5, 2)
    if name == "dark":
        col[:] = RLM66 * 0.7
    elif name == "spinner":
        th = np.arctan2(x, y) / (2 * np.pi)
        sp = np.mod(th + s * 1.3, 1.0)
        col[:] = RLM70
        col = np.where((sp < 0.17)[..., None] & (s > 0.06)[..., None], WHITE, col)
    elif name == "exhaust":
        col[:] = np.array([0.11, 0.08, 0.07]) * (0.8 + 0.4 * fine[..., None])
    elif name == "radiator":
        col[:] = RLM76
        grill = (np.abs(np.mod(x * 40, 1.0) - 0.5) < 0.2) & (N[..., 2] < -0.5)
        col = np.where(grill[..., None], RLM66 * 0.5, col)
    elif name == "pilot":
        col[:] = np.array([0.2, 0.15, 0.11])
    elif name == "mast":
        col[:] = RLM74
    elif name == "canopy":
        # glass with the frames (RLM 66), alpha = coverage
        col[:] = np.array([0.55, 0.65, 0.72])
        alpha[:] = 0.32
        fr = np.zeros_like(s)
        for sf in (2.62, 2.98, 3.58, 3.96):
            fr = np.maximum(fr, line(s - sf, 0.035))
        sill = np.abs(np.arcsin(np.clip(x / 0.42, -1, 1)))
        fr = np.maximum(fr, (np.abs(x) > 0.33).astype(float) * (y < 0.68))
        fr = np.maximum(fr, line(y - (0.56 + 0.3), 0.025) * (s > 2.98))
        col = col * (1 - fr[..., None]) + RLM66 * fr[..., None]
        alpha = np.maximum(alpha, fr)
    else:
        # ---- camouflage
        up = N[..., 1]
        is_wing = name.startswith(("wing", "stab", "ail", "elev"))
        is_fin = name.startswith(("fin", "rud"))
        # splinter on the upper surfaces: straight-edged 74 / 75 areas
        ang = 0.6
        q = x * np.cos(ang) + s * np.sin(ang)
        r = -x * np.sin(ang) + s * np.cos(ang)
        spl = (np.floor(q / 1.15 + 0.3 * np.floor(r / 1.6)) + np.floor(r / 1.6)) % 2
        splinter = np.where((spl > 0.5)[..., None], RLM74, RLM75)
        # fuselage-side mottling: soft blotches of 74 / 75 / 02 on 76
        mot = fbm3(P * np.array([1.0, 1.4, 1.0]), 0.32, 11)
        mot2 = fbm3(P, 0.22, 21)
        mott = RLM76.copy() * np.ones_like(col)
        dens = smoothstep(-0.35, 0.45, up + (y - 0.0) * 0.6)
        m1 = smoothstep(0.56, 0.6, mot + dens * 0.18)
        m2 = smoothstep(0.6, 0.64, mot2 + dens * 0.15)
        mott = mott * (1 - m1[..., None]) + RLM75 * m1[..., None]
        mott = mott * (1 - (m2 * 0.9)[..., None]) + RLM02 * (m2 * 0.9)[..., None]
        if is_wing:
            topm = smoothstep(-0.15, 0.15, up)
            col = splinter * topm[..., None] + RLM76 * (1 - topm)[..., None]
        elif is_fin:
            col = mott
        else:
            # spine: splinter-ish 74/75, sides mottled, belly 76
            spine = smoothstep(0.55, 0.8, up + 0.15 * (big - 0.5))
            col = mott * (1 - spine[..., None]) + splinter * spine[..., None]
            belly = smoothstep(-0.45, -0.7, up)
            col = col * (1 - belly[..., None]) + RLM76 * belly[..., None]
            # yellow lower cowling and the aft band (Eastern Front)
            yc_ = smoothstep(-0.22, -0.32, y) * smoothstep(0.6, 0.66, s) * (1 - smoothstep(2.38, 2.44, s))
            col = col * (1 - yc_[..., None]) + RLM04 * yc_[..., None]
            band = smoothstep(6.55, 6.58, s) * (1 - smoothstep(6.9, 6.93, s))
            col = col * (1 - band[..., None]) + RLM04 * band[..., None]
            # cockpit interior under the glass
            pit = (s > 2.7) & (s < 3.95) & (up > 0.85) & (y > 0.5)
            col = np.where(pit[..., None], RLM66, col)
        if name.startswith(("wing", "ail")):
            eta = np.abs(x) / SEMI
            tipy = (eta > 0.86) & (up < 0)
            col = np.where(tipy[..., None], RLM04, col)
        # ---- markings
        if not is_wing and not is_fin and name == "fuselage":
            side = np.sign(x)
            b, w = cross(s - 5.55, y - 0.08, 0.84)
            m = (np.abs(N[..., 0]) > 0.35).astype(float)
            col = col * (1 - (w * m)[..., None]) + WHITE * (w * m)[..., None]
            col = col * (1 - (b * m)[..., None]) + BLACK * (b * m)[..., None]
            # tactical number: a black chevron ahead of the cross
            chev = (np.abs(np.abs(y - 0.08) - (s - 4.62) * 0.55) < 0.05) & (s > 4.62) & (s < 4.98) & (np.abs(y - 0.08) < 0.22)
            col = np.where((chev & (np.abs(N[..., 0]) > 0.35))[..., None], BLACK, col)
        if name.startswith("wing"):
            eta = np.abs(x) / SEMI
            cs = (np.abs(x) - 0.62 * SEMI)
            c_, le_ = wing(1).chord_le(np.full_like(x, 0.62))
            cz = s - (le_ + c_ * 0.42)
            if True:
                bot = up < 0
                b, w = cross(cs, cz, 0.95, outline_only=False)
                bt, wt = cross(cs, cz, 0.85, outline_only=True)
                b = np.where(bot, b, bt)
                w = np.where(bot, w, wt)
                col = col * (1 - w[..., None]) + WHITE * w[..., None]
                col = col * (1 - b[..., None]) + BLACK * b[..., None]
        # ---- panel lines and rivets
        pl = np.zeros_like(s)
        rv = np.zeros_like(s)
        if name == "fuselage":
            for st in (0.64, 1.38, 2.42, 2.64, 3.98, 4.62, 5.36, 6.1, 6.86, 7.56, 8.22):
                pl = np.maximum(pl, line(s - st, 0.006))
                rv = np.maximum(rv, line(s - st - 0.022, 0.004) * line(np.mod(y * 25 + x * 25, 1.0) - 0.5, 0.2))
            pl = np.maximum(pl, line(y - 0.06, 0.006) * (s < 2.42) * (np.abs(N[..., 0]) > 0.4))
            pl = np.maximum(pl, line(x, 0.006) * (s > 3.98) * (np.abs(N[..., 1]) > 0.5))
            # radio hatch, left side
            hatch = (np.abs(s - 4.85) < 0.2) & (np.abs(y - 0.15) < 0.14) & (x < 0)
            edge = hatch & ((np.abs(np.abs(s - 4.85) - 0.2) < 0.008) | (np.abs(np.abs(y - 0.15) - 0.14) < 0.008))
            pl = np.maximum(pl, edge.astype(float))
            # exhaust soot along the sides
            soot = smoothstep(0.95, 1.4, s) * np.exp(-((y - 0.02 - (s - 1.6) * 0.04) / (0.08 + (s - 1.0) * 0.06)) ** 2)
            soot *= (1 - smoothstep(1.8, 4.6, s)) * (np.abs(N[..., 0]) > 0.2) * (0.6 + 0.6 * fine)
            col = col * (1 - np.clip(soot, 0, 0.85)[..., None]) + np.array([0.07, 0.07, 0.07]) * np.clip(soot, 0, 0.85)[..., None]
        elif name.startswith(("wing", "ail")):
            eta = np.abs(x) / SEMI
            c_, le_ = wing(1).chord_le(eta)
            f = (s - le_) / c_
            for e in np.arange(0.1, 1.0, 0.07):
                pl = np.maximum(pl, 0.5 * line(eta - e, 0.0012) * (f > 0.05) * (f < 0.7))
            pl = np.maximum(pl, line((f - 0.72) * c_, 0.006) * (eta > 0.08) * (eta < 0.86))
            pl = np.maximum(pl, line((f - 0.12) * c_, 0.006) * (eta > 0.5) * (eta < 0.86))
            pl = np.maximum(pl, line((eta - 0.56) * SEMI, 0.006) * (f > 0.72))
            pl = np.maximum(pl, line((f - 0.3) * c_, 0.005) * 0.6)
            rv = np.maximum(rv, line((f - 0.33) * c_, 0.004) * line(np.mod(eta * SEMI * 25, 1.0) - 0.5, 0.2))
            # worn paint on the wing root walkway
            wear = (eta < 0.2) & (f < 0.55) & (up > 0) & (fbm3(P, 0.05, 31, 2) > 0.62 - 0.12 * (0.2 - eta) / 0.2)
            col = np.where(wear[..., None], ALU, col)
        elif name.startswith(("stab", "elev", "fin", "rud")):
            pl = np.maximum(pl, line(np.mod(s * 4.0, 1.0) - 0.5, 0.004) * 0.3)
        col = col * (1 - 0.55 * pl[..., None]) * (1 - 0.18 * rv[..., None])
        # light edge beside each line (raised panel look)
        # fading and grime
        col = col * (0.93 + 0.12 * big[..., None]) * (0.96 + 0.06 * fine[..., None])
        # wing-root and belly occlusion
        if name.startswith("wing"):
            col *= (0.75 + 0.25 * smoothstep(0.42, 0.9, np.abs(x)))[..., None]
    return np.concatenate([np.clip(col, 0, 1), alpha[..., None]], -1)


def main():
    os.makedirs(OUT, exist_ok=True)
    atlas = np.zeros((TEX, TEX, 4))
    wr, wl = wing(1), wing(-1)
    sr = Lifting(axis="x", side=1, dihedral=0.0, **STAB)
    sl = Lifting(axis="x", side=-1, dihedral=0.0, **STAB)
    fin = Lifting(axis="y", side=1, dihedral=0.0, **FIN)
    up_out = lambda p: np.stack([np.zeros(len(p)), np.sign(p[:, 1] - 0.6), np.zeros(len(p))], -1)
    side_out = lambda p: np.stack([np.sign(p[:, 0]) + 1e-3, np.zeros(len(p)), np.zeros(len(p))], -1)

    fus = [Patch(fus_fn, (0.0, 0.0, 1.0, 0.34), 140, 64, fus_out, name="fuselage")]
    spin = [Patch(spinner_fn, (0.0, 0.82, 0.15, 0.1), 16, 32, lambda p: p - np.array([0, 0, -ZOFF + 0.2]), name="spinner")]
    canopy = [Patch(canopy_fn, (0.75, 0.70, 0.25, 0.2), 30, 20, lambda p: p - np.array([0, 0.45, p[:, 2].mean()]), name="canopy")]
    pilot = [Patch(pilot_fn, (0.5, 0.86, 0.06, 0.06), 8, 12, lambda p: p - np.array([0, 0.72, 3.45 - ZOFF]), name="pilot")]
    exh = []
    for sd in (1, -1):
        fn = box_rail(0.9, 1.68, 0.02, sd * 0.46, 0.035, 0.045, n_stacks=6)
        exh.append(Patch(fn, (0.35, 0.82, 0.1, 0.06), 36, 8,
                         lambda p, sd=sd: p - np.stack([np.full(len(p), sd * 0.47), np.full(len(p), 0.02), p[:, 2]], -1), name="exhaust"))
    rads = [Patch(radiator_fn(sd), (0.15 + (0.1 if sd < 0 else 0), 0.82, 0.1, 0.08), 16, 16,
                  lambda p, sd=sd: p - np.array([sd * 1.05, -0.4, p[:, 2].mean()]), name="radiator") for sd in (1, -1)]
    mast = [Patch(mast_fn, (0.56, 0.86, 0.04, 0.04), 4, 6, lambda p: p - np.array([0, 0.6, p[:, 2].mean()]), name="mast")]
    wing_r = wing_patches(wr, (0.0, 0.34, 0.5, 0.36), "wing")
    wing_l = wing_patches(wl, (0.5, 0.34, 0.5, 0.36), "wing")
    stab_r = surface_patches(sr, (0.0, 0.70, 0.25, 0.12), "stab", ELEV[:2], ELEV[2], up_out)
    stab_l = surface_patches(sl, (0.25, 0.70, 0.25, 0.12), "stab", ELEV[:2], ELEV[2], up_out)
    fin_p = surface_patches(fin, (0.5, 0.70, 0.25, 0.12), "fin", RUD[:2], RUD[2], side_out)
    # fin: the airfoil's 'top' is its right (+x) side, 'bottom' its left
    fin_fix = fin_p
    ail_r = surface_patches(wr, (0.0, 0.34, 0.5, 0.36), "ail", AIL[:2], AIL[2], None, hinge_part=True, nu=16, nv=16)
    ail_l = surface_patches(wl, (0.5, 0.34, 0.5, 0.36), "ail", AIL[:2], AIL[2], None, hinge_part=True, nu=16, nv=16)
    for ps in (ail_r, ail_l):
        for p in ps:
            if p.name != "dark":
                p.outward = lambda q: np.stack([np.zeros(len(q)), np.sign(q[:, 1] - (-0.42 + np.abs(q[:, 0]) * 0.114)), np.zeros(len(q))], -1)
    elev = surface_patches(sr, (0.0, 0.70, 0.25, 0.12), "elev", ELEV[:2], ELEV[2], up_out, hinge_part=True, nu=14, nv=12) \
        + surface_patches(sl, (0.25, 0.70, 0.25, 0.12), "elev", ELEV[:2], ELEV[2], up_out, hinge_part=True, nu=14, nv=12)
    rud = surface_patches(fin, (0.5, 0.70, 0.25, 0.12), "rud", RUD[:2], RUD[2], side_out, hinge_part=True, nu=14, nv=12)
    body = fus + wing_r + wing_l + stab_r + stab_l + fin_fix + exh + rads + mast + pilot
    parts = {"body": body, "ail_r": ail_r, "ail_l": ail_l, "elev": elev, "rudder": rud, "spinner": spin, "canopy": canopy}
    stats = {}
    for k, ps in parts.items():
        stats[k] = write_obj(os.path.join(OUT, k + ".obj"), ps)
        paint_patches(atlas, ps, paint, k)
        print(k, stats[k], flush=True)
    save_atlas(os.path.join(OUT, "paint.png"), atlas)
    # hinge lines (model space): point + axis
    def hinge(w, e0, e1, fh):
        a = w.point(np.array([e0]), np.array([fh]), True)[0] * 0.5 + w.point(np.array([e0]), np.array([fh]), False)[0] * 0.5
        b = w.point(np.array([e1]), np.array([fh]), True)[0] * 0.5 + w.point(np.array([e1]), np.array([fh]), False)[0] * 0.5
        return [list(map(float, a)), list(map(float, (b - a) / np.linalg.norm(b - a)))]
    meta = {
        "name": "Bf 109 G-6", "length": L, "span": 2 * SEMI,
        "hinges": {"ail_l": hinge(wl, *AIL), "ail_r": hinge(wr, *AIL), "elev": hinge(sr, *ELEV[:2], ELEV[2]),
                   "rudder": hinge(fin, *RUD[:2], RUD[2])},
        "prop": [0.0, 0.0, S_SP - ZOFF - 0.05], "prop_radius": 1.5,
        "cockpit": [0.0, 0.88, 3.4 - ZOFF], "tris": {k: int(v[1]) for k, v in stats.items()},
    }
    write_meta(os.path.join(OUT, "meta.json"), meta)
    print("done", meta["tris"])


if __name__ == "__main__":
    main()
