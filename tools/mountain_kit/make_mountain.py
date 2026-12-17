#!/usr/bin/env python3
"""4 малюнки однієї гори (front, right, back, left) -> легка 3D-гора для Godot.
Запуск:  python3 make_mountain.py --name m03 --front f.jpg --right r.jpg --back b.jpg --left l.jpg --out out/
   або:  python3 make_mountain.py --name m03 --sheet sheet.jpg --out out/     (аркуш 2x2: front, right / back, left)
Результат: <name>.glb (LOD0/1/2), <name>_atlas.jpg, <name>_preview.jpg, <name>_report.json
"""
import argparse, json, math, os, struct, ctypes, sys
import numpy as np, cv2
from scipy.ndimage import gaussian_filter1d as g1, gaussian_filter, map_coordinates, distance_transform_edt as edt

HERE = os.path.dirname(os.path.abspath(__file__))
VIEWS = ('front', 'right', 'back', 'left')
W, H = 1344, 756                  # робочий розмір: усі числа нижче в цих пікселях
TH = math.radians(13)             # нахил камери на малюнках («трохи згори»)
S = 1 / 200.                      # пікселі -> одиниці моделі (ширина гори близько 6 одиниць)
CROP = {}                         # прямокутник гори на кожному малюнку (u0, u1, y0, y1 у частках): в атлас іде тільки він, без білих полів
ss = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1))

# ---------- 1. малюнки ----------
def load(path):
    im = cv2.imdecode(np.fromfile(path, 'u1'), cv2.IMREAD_COLOR)
    if im is None: sys.exit(f'Не можу прочитати {path}')
    return pad(im)

def pad(im):                      # доводимо до 16:9 білим, без розтягування
    h, w = im.shape[:2]
    if w / h < 16 / 9 - .002: n = round(h * 16 / 9) - w; im = cv2.copyMakeBorder(im, 0, 0, n // 2, n - n // 2, 0, value=(255,) * 3)
    elif w / h > 16 / 9 + .002: n = round(w * 9 / 16) - h; im = cv2.copyMakeBorder(im, n // 2, n - n // 2, 0, 0, 0, value=(255,) * 3)
    return im

def mask_of(im):
    m = cv2.morphologyEx((im.min(2) < 238).astype('u1'), cv2.MORPH_CLOSE, np.ones((5, 5)))
    c, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    if not c: sys.exit('Гору не знайдено: потрібен білий фон')
    m[:] = 0; cv2.drawContours(m, [max(c, key=cv2.contourArea)], -1, 1, -1); return m

def depth_of(im, sess):
    i = sess.get_inputs()[0]; h_, w_ = [v if isinstance(v, int) else d for v, d in zip(i.shape[2:], (714, 1260))]
    x = cv2.resize(im, (w_, h_), interpolation=cv2.INTER_AREA)[:, :, ::-1] / 255.
    x = ((x - [.485, .456, .406]) / [.229, .224, .225]).transpose(2, 0, 1)[None].astype('f4')
    return cv2.resize(sess.run(None, {i.name: x})[0].squeeze(), (W, H), interpolation=cv2.INTER_CUBIC).astype(float)

def measure(m):                   # вершина і рівень землі (низ гори біля лівого і правого краю)
    c = np.where(m.any(0))[0]; xs = np.arange(c[0] + 8, c[-1] - 7)
    top = np.array([np.argmax(m[:, x]) for x in xs]); bot = np.array([H - 1 - np.argmax(m[::-1, x]) for x in xs])
    k = max(8, len(xs) // 60)
    return dict(xs=xs, top=top, bot=bot, xc=int(xs[np.argmin(top)]), Y0=float((np.median(top[:k]) + np.median(bot[:k]) + np.median(top[-k:]) + np.median(bot[-k:])) / 4 + 2))

HARMONY = (.45, .6)                # наскільки зближувати яскравість (L) і колір (a, b) чотирьох малюнків

def harmonize(src, V, k):         # світло й колір кожного виду наполовину до спільного: інакше на стику двох малюнків стрибок (тіньовий бік синій і блідий)
    st = {}
    for v in VIEWS:
        m = cv2.resize(V[v]['m'], (src[v].shape[1], src[v].shape[0]), interpolation=cv2.INTER_NEAREST) > 0
        lab = cv2.cvtColor(src[v], cv2.COLOR_BGR2LAB).astype('f4'); st[v] = (lab, m, lab[m].mean(0), lab[m].std(0) + 1e-3)
    mt = np.mean([st[v][2] for v in VIEWS], 0); sd = np.mean([st[v][3] for v in VIEWS], 0); kk = np.array([k[0], k[1], k[1]], 'f4')
    for v in VIEWS:
        lab, m, mu, sg = st[v]; t_m = mu + (mt - mu) * kk; t_s = sg + (sd - sg) * kk
        out = lab.copy(); out[m] = (lab[m] - mu) / sg * t_s + t_m
        src[v] = cv2.cvtColor(out.clip(0, 255).astype('u1'), cv2.COLOR_LAB2BGR)
        V[v]['im'] = cv2.resize(src[v], (W, H), interpolation=cv2.INTER_AREA if src[v].shape[1] > W else cv2.INTER_CUBIC)
        print(f'Світло {v}: L {mu[0]:.0f}->{t_m[0]:.0f}, контраст {sg[0]:.0f}->{t_s[0]:.0f}')

# ---------- 2. рельєф з одного малюнка ----------
def relief(v):
    d, m, Y0, xc = v['d'], v['m'], v['Y0'], v['xc']; d = (d - d[m > 0].min()) / np.ptp(d[m > 0])
    c = np.where(m.any(0))[0]; xs = np.arange(c[0] + 8, c[-1] - 7, 2)
    top = np.array([np.argmax(m[:, x]) for x in xs]) + 3.; bot = np.array([H - 1 - np.argmax(m[::-1, x]) for x in xs]) - 3.
    bot = np.maximum(g1(bot, 2), top + 4); s = np.linspace(0, 1, 320)[:, None]; y = top + (bot - top) * s; X = np.broadcast_to(xs, y.shape)
    k = (m > 0).astype(float); df = gaussian_filter(d * k, 3) / np.maximum(gaussian_filter(k, 3), 1e-3)
    d = np.where(cv2.erode(m, np.ones((5, 5))) > 0, d, df); t = map_coordinates(d, [y, X], order=1); t0, t1 = g1(t[0], 10), g1(t[-1], 22)
    Db = np.maximum(g1(bot, 12) - Y0, 0) / math.sin(TH); Db = np.maximum(Db, 150 * np.clip(1 - np.abs(xs - xc) / max(xc - xs[0], xs[-1] - xc), 0, 1) ** .5)
    D = gaussian_filter(np.clip((t - t0) / np.maximum(t1 - t0, .12), -.05, 1.25) * Db, (1.5, 2.5))
    ht = np.clip((bot - y) / np.maximum(bot - top, 1), 0, 1)
    D = .52 * D + .48 * Db * 1.12 * (1 - ht) ** 1.12          # глибині віримо наполовину, решта звичайний схил
    D *= np.clip(s / .03, 0, 1)                                # перед і зад сходяться точно по гребеню
    Z = (D * math.sin(TH) - (y - Y0)) / math.cos(TH); Z -= Z[-1] * np.clip((s - .75) / .25, 0, 1) ** 2
    return X - float(xc), D * 1.18, Z, X / W, 1 - y / H, xs - float(xc)

def profile(v, left):             # наскільки гора виступає вбік на кожній висоті
    h = v['Y0'] - v['top']; h = h / h.max(); sd = v['xs'] < v['xc'] if left else v['xs'] > v['xc']
    return np.array([np.abs(v['xs'][sd & (h >= q - 1e-6)] - v['xc']).max(initial=0) for q in np.linspace(0, 1, 120)])

def fit(D, Z, T):                 # підганяємо бічний контур під бокові малюнки
    zn = (Z / Z.max()).clip(0, 1); lv = np.linspace(0, 1, 120); cur = np.array([D[zn >= q - 1e-6].max(initial=1) for q in lv])
    return D * np.interp(zn, lv, g1(np.clip(T / np.maximum(cur, 6), .45, 2.6), 3))

# ---------- 3. бокова проєкція та її якість ----------
def side_uv(v, sg, A, x, y, z):
    c = np.where(v['m'].any(0))[0]; xs = np.arange(c[0] + 14, c[-1] - 13); top = np.array([np.argmax(v['m'][:, q]) for q in xs]) + 9.
    bot = H - 1 - np.array([np.argmax(v['m'][::-1, q]) for q in xs]) - 6.; xc = xs[np.argmin(top)]; top = g1(top, 3); bot = np.maximum(g1(bot, 25), top + 5)
    h = sg * A[1]; up = A[2] * math.cos(TH) - sg * A[0] * math.sin(TH); vis = sg * A[0] > -40; n = 200; e = np.linspace(h.min(), h.max(), n + 1)
    k = np.clip(np.digitize(h, e) - 1, 0, n - 1); T = np.full(n, -1e9); np.maximum.at(T, k, up); L = np.full(n, 1e9); np.minimum.at(L, k[vis], up[vis])
    ok = T > -1e8; c = (e[1:] + e[:-1]) / 2; T = np.interp(c, c[ok], T[ok]); L = np.where(L > 1e8, T - 5, L); hc = c[np.argmax(T)]; T = g1(T, 2); L = g1(L, 14); q = sg * y
    u = np.where(q < hc, xs[0] + (q - c[0]) / (hc - c[0]) * (xc - xs[0]), xc + (q - hc) / (c[-1] - hc) * (xs[-1] - xc)).clip(xs[0], xs[-1]); t_, l_ = np.interp(q, c, T), np.interp(q, c, L)
    s = ((t_ - (z * math.cos(TH) - sg * x * math.sin(TH))) / np.maximum(t_ - l_, 5)).clip(0, 1); t, b = np.interp(u, xs, top), np.interp(u, xs, bot)
    return u / W, 1 - (t + (b - t) * s) / H

def stretch(X, Y, Z, u, v):       # у скільки разів фарба розтягнута на поверхні
    f = lambda a: gaussian_filter(a, 1.5); P = [np.gradient(f(a)) for a in (X, Y, Z)]; a, b = np.gradient(f(u * W)); c, d = np.gradient(f(v * H)); det = a * d - b * c; det = np.where(np.abs(det) < 1e-4, 1e-4, det)
    A = np.stack([np.stack([(p[0] * d - p[1] * c) / det, (p[1] * a - p[0] * b) / det], -1) for p in P], -2); G = np.einsum('...ki,...kj->...ij', A, A)
    tr = G[..., 0, 0] + G[..., 1, 1]; dt = G[..., 0, 0] * G[..., 1, 1] - G[..., 0, 1] ** 2; return np.sqrt(np.clip(tr / 2 + np.sqrt(np.maximum(tr * tr / 4 - dt, 0)), 1, 900))

# ---------- 4. сітка ----------
def build(V):
    Xf, Df, Zf, uf, vf, xf = relief(V['front']); Xb, Db, Zb, ub, vb, _ = relief(V['back']); Xb = -Xb
    ridge = np.interp(Xb[0], *(a[np.argsort(xf)] for a in (xf, Zf[0]))); Zb = Zb + (ridge - Zb[0]) * np.linspace(1, 0, len(Zb))[:, None] ** 1.5
    R, L = V['right'], V['left']      # справа видно: ліворуч перед, праворуч зад; зліва навпаки
    Df = fit(Df, Zf, .475 * (profile(R, True) + profile(L, False))); Db = fit(Db, Zb, .475 * (profile(R, False) + profile(L, True)))
    parts = [(Xf, -Df, Zf, uf, vf, 'front'), (Xb, Db, Zb, ub, vb, 'back')]; A = [np.concatenate([p[k].ravel() for p in parts]) for k in range(3)]
    P, U1, U2, C, I = [], [], [], [], []; off = 0
    cell = {'front': (0, 0), 'right': (1, 0), 'back': (0, 1), 'left': (1, 1)}; at = lambda u, v, n: np.stack([(np.clip((u - CROP[n][0]) / (CROP[n][1] - CROP[n][0]), .004, .996) + cell[n][0]) / 2, (np.clip((1 - v - CROP[n][2]) / (CROP[n][3] - CROP[n][2]), .004, .996) + cell[n][1]) / 2], -1)
    for X, Y, Z, u, v, n in parts:
        N = (lambda Q: np.cross(np.gradient(Q, axis=1), np.gradient(Q, axis=0)))(np.stack([gaussian_filter(a, 3) for a in (X, Y, Z)], -1)); N /= np.linalg.norm(N, axis=-1, keepdims=True) + 1e-9
        out = -1 if n == 'front' else 1; flip = np.sign(N[..., 1].mean()) != out; nx = (-N if flip else N)[..., 0]; sg = gaussian_filter(nx, (9, 9)) + 1.1 * np.clip(X / 260, -1, 1); s1 = stretch(X, Y, Z, u, v)
        for side, e in (('right', 1), ('left', -1)):
            su, sv = side_uv(V[side], e, A, X, Y, Z); s2 = stretch(X, Y, Z, su, sv)
            pick = gaussian_filter(np.clip(.5 + .30 * (np.log(s1) - np.log(s2)), .16, 1), 5) * (.55 + .45 * ss(0, .25, e * sg)) + .04
            grass = 1 - ss(8, 62, Z + 16 * np.sin(X / 37) + 12 * np.sin(Y / 23 + X / 51)); b1, b2 = (gaussian_filter(ss(3.2, 7, q), 2) for q in (s1, s2))
            k3 = lambda a: np.concatenate([a[:-1:3], a[-1:]], 0)[:, np.r_[0:a.shape[1] - 1:3, a.shape[1] - 1]]
            q = [k3(a) for a in (X, Y, Z, u, v, su, sv, pick, b1, grass, b2, sg)]; bx, by = q[0][-1], q[1][-1]; r = np.hypot(bx, by) + 1e-6; T = np.array([.15, .35, .6, 1.])[:, None]
            rows = [bx + bx / r * 150 * T, by + by / r * 150 * T, q[2][-1] - 26 * T]   # спідниця, що ховається в землю
            q = [np.concatenate([a, rows[j] if j < 3 else np.ones((4, a.shape[1])) if j == 9 else np.repeat(a[-1:], 4, 0)], 0) for j, a in enumerate(q)]
            M, K = q[0].shape; i = np.arange(M * K).reshape(M, K); F = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); fn = q[11].ravel()[F].mean(1); F = F[fn >= 0] if e > 0 else F[fn < 0]
            us, inv = np.unique(F, return_inverse=True); F = inv.reshape(-1, 4); f3 = np.concatenate([F[:, [0, 1, 2]], F[:, [0, 2, 3]]])
            g = lambda j: q[j].ravel()[us]; p = np.stack([g(0), g(2), -g(1)], -1) * S      # Y вгору, перед дивиться на +Z
            fnrm = np.cross(p[f3[:, 1]] - p[f3[:, 0]], p[f3[:, 2]] - p[f3[:, 0]]); f3 = f3 if fnrm[:, 1].sum() > 0 else f3[:, ::-1]
            P.append(p); U1.append(at(g(3), g(4), n)); U2.append(at(g(5), g(6), side)); C.append(np.stack([g(7), g(8), g(9), 1 - g(10)], -1).clip(0, 1)); I.append(f3 + off); off += len(p)
    return [np.concatenate(a).astype(t) for a, t in ((P, 'f4'), (U1, 'f4'), (U2, 'f4'), (C, 'f4'), (I, 'u4'))]

def simplify(P, U1, U2, C, I, targets):
    from meshoptimizer import simplifier as sm
    f = sm.lib.meshopt_simplifyWithAttributes; v, z = ctypes.c_void_p, ctypes.c_size_t      # обгортка пакета має хибні типи, тому викликаємо напряму
    f.argtypes = [v, v, z, v, z, z, v, z, v, z, v, z, ctypes.c_float, ctypes.c_uint, v]; f.restype = z
    P = np.ascontiguousarray(P); at = np.ascontiguousarray(np.concatenate([U1 * 2, U2 * 2, C], 1).astype('f4')); w = np.array([.35] * 4 + [.15, .02, .15, .02], 'f4'); I = np.ascontiguousarray(I.ravel()).astype('u4'); out = []
    for t in targets:
        d = np.zeros(len(I), 'u4'); e = np.zeros(1, 'f4'); n = f(d.ctypes.data, I.ctypes.data, len(I), P.ctypes.data, len(P), 12, at.ctypes.data, 32, w.ctypes.data, 8, None, t * 3, 1., 0, e.ctypes.data)
        us, inv = np.unique(d[:n], return_inverse=True); out.append((us, inv.reshape(-1, 3)))
    return out

def write_glb(path, P, U1, U2, C, lods):
    b = bytearray(); bv, ac, me, nd = [], [], [], []
    def add(a, ct, ty, tg, norm=False, mm=False):
        while len(b) % 4: b.append(0)
        bv.append(dict(buffer=0, byteOffset=len(b), byteLength=a.nbytes, target=tg)); b.extend(a.tobytes()); e = dict(bufferView=len(bv) - 1, componentType=ct, count=len(a), type=ty)
        if norm: e['normalized'] = True
        if mm: e['min'], e['max'] = a.min(0).tolist(), a.max(0).tolist()
        ac.append(e); return len(ac) - 1
    for l, (us, f) in enumerate(lods):
        g = dict(POSITION=add(P[us], 5126, 'VEC3', 34962, mm=True), TEXCOORD_0=add(U1[us], 5126, 'VEC2', 34962), TEXCOORD_1=add(U2[us], 5126, 'VEC2', 34962), COLOR_0=add((C[us] * 255).round().astype('u1'), 5121, 'VEC4', 34962, True))
        big = len(us) > 65535; me.append(dict(name=f'LOD{l}', primitives=[dict(attributes=g, indices=add(f.ravel().astype('<u4' if big else '<u2'), 5125 if big else 5123, 'SCALAR', 34963), material=0)])); nd.append(dict(name=f'LOD{l}', mesh=l))
    while len(b) % 4: b.append(0)
    J = json.dumps(dict(asset=dict(version='2.0', generator='mountain_kit'), scene=0, scenes=[dict(nodes=list(range(len(nd))))], nodes=nd, meshes=me, materials=[dict(name='mountain')], accessors=ac, bufferViews=bv, buffers=[dict(byteLength=len(b))])).encode(); J += b' ' * (-len(J) % 4)
    with open(path, 'wb') as o: o.write(struct.pack('<III', 0x46546C67, 2, 28 + len(J) + len(b)) + struct.pack('<II', len(J), 0x4E4F534A) + J + struct.pack('<II', len(b), 0x004E4942) + bytes(b))

# ---------- 5. текстура ----------
def fill(im, m):                  # біле тло замінюємо найближчим кольором гори, щоб на краях не було білої кайми
    m = cv2.resize(m, (im.shape[1], im.shape[0]), interpolation=cv2.INTER_NEAREST); k = max(3, round(13 * im.shape[1] / W)) | 1   # (з обводкою контуру: вона 3-4 px)
    _, (i, j) = edt(cv2.erode(m, np.ones((k, k))) == 0, return_indices=True); return im[i, j]

# ---------- 6. картинка для перевірки ----------
def render(P, U1, U2, C, f, atlas, ang, dist, w=640, h=360, lens=1.22, cy=1.0, ch=2.3):
    a = math.radians(ang); eye = np.array([dist * math.sin(a), ch, dist * math.cos(a)]); fw = np.array([0, cy, 0]) - eye; fw /= np.linalg.norm(fw); rt = np.cross(fw, [0, 1, 0]); rt /= np.linalg.norm(rt); up = np.cross(rt, fw)
    q = P - eye; z = q @ fw; sx = w / 2 + (q @ rt) / z * lens * w; sy = h / 2 - (q @ up) / z * lens * w; s2 = math.sin(a) ** 2; pick = C[:, 0] + float(ss(.5, .9, s2)) * 1.3 - .65
    at = np.concatenate([U1, U2, pick[:, None], C[:, 2:3]], 1); im = np.zeros((h, w, 3), 'f4'); im[:] = (235, 190, 130); hz = h / 2 - (-fw[1] * 0 + up[1] * 0) ; D = np.full((h, w), np.inf)
    gy = np.arange(h)[:, None] + .5; gx = np.arange(w)[None] + .5; ry = fw[1] + ((gx - w / 2) / (lens * w)) * rt[1] + ((h / 2 - gy) / (lens * w)) * up[1]; gm = ry < 0; im[np.broadcast_to(gm, (h, w))] = (59, 130, 92); D[np.broadcast_to(gm, (h, w))] = (np.broadcast_to(-ch / np.where(gm, ry, -1), (h, w)))[np.broadcast_to(gm, (h, w))]
    X, Y = sx[f], sy[f]; ar = (X[:, 1] - X[:, 0]) * (Y[:, 2] - Y[:, 0]) - (X[:, 2] - X[:, 0]) * (Y[:, 1] - Y[:, 0]); front = np.where((ar < -1e-6) & (z[f].min(1) > .1))[0]      # cull_back, як у шейдері
    buf = np.zeros((h, w, 6), 'f4'); hit = np.zeros((h, w), bool)
    for t in front:
        x, y = X[t], Y[t]; x0, x1, y0, y1 = max(int(x.min()), 0), min(int(x.max()) + 1, w), max(int(y.min()), 0), min(int(y.max()) + 1, h)
        if x0 >= x1 or y0 >= y1: continue
        px = np.arange(x0, x1) + .5; py = (np.arange(y0, y1) + .5)[:, None]; b1 = ((px - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (py - y[0])) / ar[t]; b2 = ((x[1] - x[0]) * (py - y[0]) - (px - x[0]) * (y[1] - y[0])) / ar[t]; b0 = 1 - b1 - b2
        zz = b0 * z[f[t, 0]] + b1 * z[f[t, 1]] + b2 * z[f[t, 2]]; m = (b0 >= -1e-4) & (b1 >= -1e-4) & (b2 >= -1e-4) & (zz < D[y0:y1, x0:x1])
        if m.any(): D[y0:y1, x0:x1][m] = zz[m]; hit[y0:y1, x0:x1][m] = True; buf[y0:y1, x0:x1][m] = np.stack([b0[m], b1[m], b2[m]], -1) @ at[f[t]]
    th, tw = atlas.shape[:2]; sm = lambda k: cv2.remap(atlas, buf[..., k] * tw, buf[..., k + 1] * th, cv2.INTER_LINEAR).astype('f4'); k = ss(.38, .62, buf[..., 4])[..., None]; c = sm(0) * (1 - k) + sm(2) * k; gr = buf[..., 5:6]; c = c * (1 - gr) + np.array([59, 130, 92], 'f4') * gr
    im[hit] = c[hit]; return im.clip(0, 255).astype('u1')

def preview(path, G, lods, atlas):
    sm = cv2.resize(atlas, (2048, 2048), interpolation=cv2.INTER_AREA); R = []
    for l, a, d in ((0, 0, 9), (0, 45, 9), (0, 90, 9), (0, 135, 9), (0, 180, 9), (0, 225, 9), (0, 270, 9), (0, 315, 9), (0, 0, 5.2), (1, 30, 14), (1, 270, 14), (2, 0, 26)):
        us, f = lods[l]; i = render(*(g[us] for g in G), f, sm, a, d); tx = f'LOD{l}  {a} deg'
        for c, w in (((0, 0, 0), 4), ((255, 255, 255), 1)): cv2.putText(i, tx, (10, 28), 0, .75, c, w, cv2.LINE_AA)
        R.append(i)
    cv2.imwrite(path, np.vstack([np.hstack(R[k:k + 3]) for k in range(0, len(R), 3)]), [1, 92])

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); ap.add_argument('--name', required=True); ap.add_argument('--sheet'); [ap.add_argument('--' + v) for v in VIEWS]; ap.add_argument('--out', default='out')
    ap.add_argument('--models', default=os.path.join(HERE, 'models')); ap.add_argument('--atlas', type=int, default=4096, choices=(2048, 4096)); ap.add_argument('--lods', default='24000,8000,2500'); ap.add_argument('--no-sr', action='store_true', help='без чіткості: швидко, для проби форми'); a = ap.parse_args(); os.makedirs(a.out, exist_ok=True)
    if a.sheet:
        im = load(a.sheet); h, w = im.shape[0] // 2, im.shape[1] // 2; src = {v: pad(im[y * h:y * h + h, x * w:x * w + w]) for v, x, y in (('front', 0, 0), ('right', 1, 0), ('back', 0, 1), ('left', 1, 1))}
    else:
        if not all(getattr(a, v) for v in VIEWS): ap.error('потрібні --front --right --back --left або --sheet')
        src = {v: load(getattr(a, v)) for v in VIEWS}
    import onnxruntime as ort
    mp = os.path.join(a.models, 'depth_anything_v2_vits.onnx')
    if not os.path.exists(mp): sys.exit('Немає моделі глибини. Спершу запусти: bash setup.sh')
    sess = ort.InferenceSession(mp); V = {}; warn = []
    for v in VIEWS:
        im = cv2.resize(src[v], (W, H), interpolation=cv2.INTER_AREA if src[v].shape[1] > W else cv2.INTER_CUBIC); m = mask_of(im); V[v] = dict(im=im, m=m, d=depth_of(im, sess), **measure(m)); q = V[v]
        if m[:, :3].any() or m[:, -3:].any() or m[:3].any() or m[-3:].any(): warn.append(f'{v}: гора торкається краю малюнка, її могло обрізати')
    del sess
    harmonize(src, V, HARMONY)
    ht = {v: V[v]['Y0'] - V[v]['top'].min() for v in VIEWS}; print('Висота гори на малюнках, px:', {k: round(x) for k, x in ht.items()})
    if max(ht.values()) / min(ht.values()) > 1.15: warn.append(f'висоти на малюнках відрізняються більш ніж на 15%: { {k: round(x) for k, x in ht.items()} }')
    for p, r in (('front', 'back'), ('right', 'left')):      # протилежні боки мають бути дзеркальні за контуром
        g = np.linspace(-1, 1, 121); pr = [np.interp(g, *(lambda q, s: (np.sort(s * (q['xs'] - q['xc']) / (len(q['xs']) / 2)), ((q['Y0'] - q['top']) / ht[v])[:: s]))(V[v], s)) for v, s in ((p, 1), (r, -1))]; e = np.abs(pr[0] - pr[1]).mean(); print(f'Контур {p}/{r}: розбіжність {e * 100:.1f}% висоти')
        if e > .08: warn.append(f'{p} і {r} не дзеркальні за контуром ({e * 100:.0f}%), можливі шви')
    for v in VIEWS:                                            # рамка гори з полем 2 %
        ys, xs = np.where(V[v]['m'] > 0); mx, my = .02 * W, .02 * H
        CROP[v] = (max(xs.min() - mx, 0) / W, min(xs.max() + mx, W) / W, max(ys.min() - my, 0) / H, min(ys.max() + my, H) / H)
    P, U1, U2, C, I = build(V); lods = simplify(P, U1, U2, C, I, [int(t) for t in a.lods.split(',')]); write_glb(os.path.join(a.out, a.name + '.glb'), P, U1, U2, C, lods); print('Трикутники:', len(I), '->', [len(f) for _, f in lods])
    if not a.no_sr:
        from sharpen import load_net, upscale, detail; net = load_net(os.path.join(a.models, 'RealESRGAN_x4plus_anime_6B.pth'))
    n = a.atlas // 2; A = np.zeros((a.atlas, a.atlas, 3), 'u1')
    for k, (v, x, y) in enumerate((('front', 0, 0), ('right', 1, 0), ('back', 0, 1), ('left', 1, 1))):
        big = src[v].shape[1] > 2000; im = fill(src[v] if big else V[v]['im'], V[v]['m'])
        if not a.no_sr:
            if not big: print(f'Чіткість: {v} (1–3 хв)...', flush=True); im = upscale(net, im)
            else: im = cv2.resize(im, (5376, 3024), interpolation=cv2.INTER_CUBIC)
            im = detail(im, 10 * k + 1)
        hh, ww = im.shape[:2]; cr = CROP[v]; im = im[int(cr[2] * hh):int(round(cr[3] * hh)), int(cr[0] * ww):int(round(cr[1] * ww))]
        A[y * n:y * n + n, x * n:x * n + n] = cv2.resize(im, (n, n), interpolation=cv2.INTER_AREA if im.shape[1] > n else cv2.INTER_CUBIC)
    cv2.imwrite(os.path.join(a.out, a.name + '_atlas.jpg'), A, [1, 92, cv2.IMWRITE_JPEG_SAMPLING_FACTOR, cv2.IMWRITE_JPEG_SAMPLING_FACTOR_444]); preview(os.path.join(a.out, a.name + '_preview.jpg'), (P, U1, U2, C), lods, A)
    lo, hi = P.min(0), P.max(0); rep = dict(name=a.name, width=round(float(hi[0] - lo[0]), 3), depth=round(float(hi[2] - lo[2]), 3), height=round(float(hi[1]), 3), lod_triangles=[len(f) for _, f in lods], atlas=a.atlas, warnings=warn); json.dump(rep, open(os.path.join(a.out, a.name + '_report.json'), 'w'), ensure_ascii=False, indent=1)
    for w in warn: print('УВАГА:', w)
    print('Готово:', json.dumps(rep, ensure_ascii=False))

if __name__ == '__main__': main()
