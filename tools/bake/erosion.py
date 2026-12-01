"""Terrain erosion for the offline bakes (numba-compiled).

stream_power(): landscape evolution with tectonic uplift against fluvial
  incision (the stream power law, implicit solver of Braun & Willett 2013).
  Rivers are routed by a priority flood from the outlets (map edge and the
  main river), so every cell drains (no pits) and side valleys branch into
  the main one: this is what gives real mountains their dendritic ridges
  and V-shaped valleys.
droplets(): classic particle hydraulic erosion (rain droplets with inertia,
  sediment capacity, erosion brush) for the fine gullies and scree fans.
thermal(): material slides off slopes steeper than the angle of repose.
"""
import numpy as np
from numba import njit

DX8 = np.array([1, 1, 0, -1, -1, -1, 0, 1], dtype=np.int64)
DY8 = np.array([0, 1, 1, 1, 0, -1, -1, -1], dtype=np.int64)
DD8 = np.array([1.0, 1.41421356, 1.0, 1.41421356, 1.0, 1.41421356, 1.0, 1.41421356])


# ------------------------------------------------------------- binary heap

@njit(cache=True)
def _push(hk, hv, size, k, v):
    i = size
    hk[i] = k
    hv[i] = v
    while i > 0:
        p = (i - 1) >> 1
        if hk[p] <= hk[i]:
            break
        hk[p], hk[i] = hk[i], hk[p]
        hv[p], hv[i] = hv[i], hv[p]
        i = p
    return size + 1


@njit(cache=True)
def _pop(hk, hv, size):
    k = hk[0]
    v = hv[0]
    size -= 1
    hk[0] = hk[size]
    hv[0] = hv[size]
    i = 0
    while True:
        l = 2 * i + 1
        r = l + 1
        m = i
        if l < size and hk[l] < hk[m]:
            m = l
        if r < size and hk[r] < hk[m]:
            m = r
        if m == i:
            break
        hk[m], hk[i] = hk[i], hk[m]
        hv[m], hv[i] = hv[i], hv[m]
        i = m
    return k, v, size


@njit(cache=True)
def route(h, outlet):
    """Priority flood from the outlets. Returns (receiver, stack): every cell
    drains to its receiver, and stack lists cells receivers-first."""
    ny, nx = h.shape
    n = nx * ny
    rcv = np.full(n, -1, dtype=np.int64)
    stack = np.empty(n, dtype=np.int64)
    seen = np.zeros(n, dtype=np.bool_)
    hk = np.empty(n, dtype=np.float64)
    hv = np.empty(n, dtype=np.int64)
    size = 0
    for i in range(n):
        if outlet[i // nx, i % nx]:
            size = _push(hk, hv, size, h[i // nx, i % nx], i)
            seen[i] = True
            rcv[i] = i
    k = 0
    while size > 0:
        z, c, size = _pop(hk, hv, size)
        stack[k] = c
        k += 1
        cx = c % nx
        cy = c // nx
        for d in range(8):
            x = cx + DX8[d]
            y = cy + DY8[d]
            if x < 0 or y < 0 or x >= nx or y >= ny:
                continue
            j = y * nx + x
            if seen[j]:
                continue
            seen[j] = True
            rcv[j] = c
            size = _push(hk, hv, size, max(h[y, x], z + 1e-6), j)
    return rcv, stack[:k]


@njit(cache=True)
def _steepest(h, rcv, stack, nx):
    """Within the flood tree, let each cell drain to its steepest lower
    neighbour when it has one (straighter, more natural channels)."""
    n = stack.shape[0]
    order = np.empty(rcv.shape[0], dtype=np.int64)
    for k in range(n):
        order[stack[k]] = k
    ny = rcv.shape[0] // nx
    for k in range(n):
        c = stack[k]
        if rcv[c] == c:
            continue
        cx = c % nx
        cy = c // nx
        hc = h[cy, cx]
        best = 0.0
        bj = -1
        for d in range(8):
            x = cx + DX8[d]
            y = cy + DY8[d]
            if x < 0 or y < 0 or x >= nx or y >= ny:
                continue
            j = y * nx + x
            if order[j] >= k:
                continue  # must already be processed (keeps the order valid)
            s = (hc - h[y, x]) / DD8[d]
            if s > best:
                best = s
                bj = j
        if bj >= 0:
            rcv[c] = bj
    return rcv


@njit(cache=True)
def _sp_step(h, uplift, outlet, rcv, stack, k_er, m_exp, dt, kd, talus):
    ny, nx = h.shape
    n = nx * ny
    area = np.ones(n)
    for k in range(stack.shape[0] - 1, -1, -1):
        c = stack[k]
        r = rcv[c]
        if r != c:
            area[r] += area[c]
    flat = h.ravel()
    # uplift
    for i in range(n):
        if not outlet[i // nx, i % nx]:
            flat[i] += uplift[i // nx, i % nx] * dt
    # implicit fluvial incision, receivers first
    for k in range(stack.shape[0]):
        c = stack[k]
        r = rcv[c]
        if r == c:
            continue
        dx = abs((c % nx) - (r % nx))
        dy = abs((c // nx) - (r // nx))
        dist = 1.41421356 if dx + dy == 2 else 1.0
        f = k_er * dt * area[c] ** m_exp / dist
        if flat[c] > flat[r]:
            flat[c] = (flat[c] + f * flat[r]) / (1.0 + f)
        # threshold hillslopes: nothing stands steeper than the angle of
        # repose towards where it drains (landslides keep up with uplift)
        lim = flat[r] + talus[c // nx, c % nx] * dist
        if flat[c] > lim:
            flat[c] = lim
    # hillslope diffusion (soil creep): rounds the smallest bumps
    if kd > 0.0:
        out = flat.copy()
        for y in range(1, ny - 1):
            for x in range(1, nx - 1):
                i = y * nx + x
                if outlet[y, x]:
                    continue
                lap = flat[i - 1] + flat[i + 1] + flat[i - nx] + flat[i + nx] - 4.0 * flat[i]
                out[i] = flat[i] + kd * dt * lap
        flat[:] = out
    return area


def stream_power(h, uplift, outlet, iters, k_er=0.02, m_exp=0.45, dt=1.0, kd=0.0, talus=None, log=None):
    """h, uplift: float64 arrays (grid units); outlet: bool array (fixed cells);
    talus: max slope per cell (rise / run) along the drainage. Returns
    (h, drainage area)."""
    h = h.astype(np.float64).copy()
    if talus is None:
        talus = np.full(h.shape, 1e9)
    area = None
    for it in range(iters):
        rcv, stack = route(h, outlet)
        rcv = _steepest(h, rcv, stack, h.shape[1])
        area = _sp_step(h, uplift, outlet, rcv, stack, k_er, m_exp, dt, kd, talus)
        if log and it % 20 == 0:
            log("  stream power %d/%d" % (it, iters))
    return h, area.reshape(h.shape)


# ------------------------------------------------------------- droplets

def _brush(radius):
    r = int(np.ceil(radius))
    ox, oy, ws = [], [], []
    for y in range(-r, r + 1):
        for x in range(-r, r + 1):
            d = (x * x + y * y) ** 0.5
            if d < radius:
                ox.append(x)
                oy.append(y)
                ws.append(1.0 - d / radius)
    w = np.array(ws)
    return np.array(ox, dtype=np.int64), np.array(oy, dtype=np.int64), w / w.sum()


@njit(cache=True)
def _hgrad(h, px, py):
    nx = h.shape[1]
    x = int(px)
    y = int(py)
    fx = px - x
    fy = py - y
    h00 = h[y, x]
    h10 = h[y, x + 1]
    h01 = h[y + 1, x]
    h11 = h[y + 1, x + 1]
    gx = (h10 - h00) * (1 - fy) + (h11 - h01) * fy
    gy = (h01 - h00) * (1 - fx) + (h11 - h10) * fx
    hh = h00 * (1 - fx) * (1 - fy) + h10 * fx * (1 - fy) + h01 * (1 - fx) * fy + h11 * fx * fy
    return hh, gx, gy


def droplets(h, flow, drops, seed, radius=3.0, inertia=0.05, capacity=4.0, min_cap=0.01,
             erode=0.3, deposit=0.3, evap=0.01, gravity=4.0, life=30):
    """Lague-style hydraulic erosion in place. h is scaled so slopes per cell
    are small (heights / max height * a few)."""
    ox, oy, bw = _brush(radius)
    _droplets(h, flow, drops, seed, ox, oy, bw, inertia, capacity, min_cap, erode, deposit, evap, gravity, life)


@njit(cache=True)
def _droplets(h, flow, drops, seed, ox, oy, bw, inertia, capacity, min_cap, erode, deposit, evap, gravity, life):
    np.random.seed(seed)
    ny, nx = h.shape
    for _ in range(drops):
        px = np.random.uniform(1.0, nx - 2.0)
        py = np.random.uniform(1.0, ny - 2.0)
        dx = 0.0
        dy = 0.0
        sp = 1.0
        wa = 1.0
        sed = 0.0
        for _s in range(life):
            ix = int(px)
            iy = int(py)
            fx = px - ix
            fy = py - iy
            hh, gx, gy = _hgrad(h, px, py)
            dx = dx * inertia - gx * (1 - inertia)
            dy = dy * inertia - gy * (1 - inertia)
            ln = np.sqrt(dx * dx + dy * dy)
            if ln < 1e-12:
                break
            dx /= ln
            dy /= ln
            px += dx
            py += dy
            if px < 1 or py < 1 or px >= nx - 2 or py >= ny - 2:
                break
            nh, _a, _b = _hgrad(h, px, py)
            dh = nh - hh
            cap = max(-dh * sp * wa * capacity, min_cap)
            if sed > cap or dh > 0:
                amt = min(dh, sed) if dh > 0 else (sed - cap) * deposit
                sed -= amt
                h[iy, ix] += amt * (1 - fx) * (1 - fy)
                h[iy, ix + 1] += amt * fx * (1 - fy)
                h[iy + 1, ix] += amt * (1 - fx) * fy
                h[iy + 1, ix + 1] += amt * fx * fy
            else:
                amt = min((cap - sed) * erode, -dh)
                for b in range(bw.shape[0]):
                    x = ix + ox[b]
                    y = iy + oy[b]
                    if x < 0 or y < 0 or x >= nx or y >= ny:
                        continue
                    e = amt * bw[b]
                    if h[y, x] < e:
                        e = h[y, x]
                    h[y, x] -= e
                    sed += e
            flow[iy, ix] += wa
            sp = np.sqrt(max(sp * sp - dh * gravity, 0.0))
            wa *= 1 - evap


@njit(cache=True)
def thermal(h, talus, iters, k=0.5):
    """Slope collapse above the angle of repose (talus = max height step per cell)."""
    ny, nx = h.shape
    for _ in range(iters):
        for y in range(1, ny - 1):
            for x in range(1, nx - 1):
                hc = h[y, x]
                dmax = 0.0
                tot = 0.0
                for d in range(8):
                    hn = h[y + DY8[d], x + DX8[d]]
                    dd = (hc - hn) / DD8[d]
                    if dd > talus:
                        tot += dd - talus
                        if dd > dmax:
                            dmax = dd
                if tot <= 0.0:
                    continue
                move = k * (dmax - talus) * 0.5
                for d in range(8):
                    hn = h[y + DY8[d], x + DX8[d]]
                    dd = (hc - hn) / DD8[d]
                    if dd > talus:
                        q = move * (dd - talus) / tot
                        h[y + DY8[d], x + DX8[d]] += q
                        h[y, x] -= q
