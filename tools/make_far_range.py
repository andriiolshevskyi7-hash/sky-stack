# assets/style/far_range.png (the far ranges in sky.gdshader) from the
# painted panoramas in assets/style/src/far_range_*.jpg (Nano Banana, white
# sky, a band of even haze at the foot):
# - the sky cut out (from the top down to the first painted pixel);
# - each cut at its own horizon (where the haze turns even), all to one
#   height above it: the same degrees a pixel in all;
# - in a row: the panoramas, then their mirror images in another order,
#   each joint (and the wrap) crossfaded;
# - the long strip folded into two rows of one 4096-wide texture (the
#   shader reads the second half from the lower row).
# Prints FAR_TILE (the strip's degrees across) and FAR_UP for the shader.
# /usr/local/bin/python3 tools/make_far_range.py   (needs PIL, numpy)
import glob, numpy as np
from PIL import Image
UP_PEAK = 4.8 # degrees from the horizon to the tallest panorama's top peak
FADE = 240 # source pixels crossfaded at each joint
W, GAP = 4096, 16
cuts = []
for p in sorted(glob.glob('assets/style/src/far_range_*.jpg')):
    im = np.asarray(Image.open(p).convert('RGB')).astype(np.float32) / 255
    mn = im.min(-1)
    first = np.argmax(mn < 0.95, axis=0)
    sd = im.mean(-1).std(1)
    hz = max(r for r in range(len(sd)) if sd[r] > 0.015)
    cuts.append((im, first, hz))
band = max(hz - first.min() for im, first, hz in cuts)
hc = band + 20
parts = []
for im, first, hz in cuts:
    im = im[hz - hc:hz]
    first = first - (hz - hc)
    mn = im.min(-1)
    sky = np.arange(hc)[:, None] < first[None, :]
    a = np.where(sky, np.clip((0.995 - mn) / 0.045, 0, 1), 1.0)
    # (the white the edge was painted over taken back out)
    rgb = np.clip((im - (1 - a[..., None])) / np.maximum(a[..., None], 1e-3), 0, 1)
    parts.append(np.dstack([rgb, a]))
n = len(parts)
order = parts + [parts[(i * 2 + 1) % n][:, ::-1] for i in range(n)] if n > 1 else [parts[0], parts[0][:, ::-1]]
w = sum(p.shape[1] for p in order) - FADE * len(order)
strip = np.zeros((hc, w, 4), np.float32)
x = 0
ramp = np.linspace(0, 1, FADE)[None, :, None]
for p in order:
    p = p.copy()
    if x > 0:
        p[:, :FADE] = strip[:, x:x + FADE] * (1 - ramp) + p[:, :FADE] * ramp
    end = min(x + p.shape[1], w)
    strip[:, x:end] = p[:, :end - x]
    if x + p.shape[1] > w: # (the wrap: the last one's tail over the start)
        tail = p[:, end - x:]
        strip[:, :tail.shape[1]] = tail * (1 - ramp) + strip[:, :tail.shape[1]] * ramp
    x += p.shape[1] - FADE
half = w // 2
rh = int(round(hc * W / half))
tex = np.zeros((rh * 2 + GAP, W, 4), np.float32)
for r in range(2):
    row = Image.fromarray((strip[:, r * half:(r + 1) * half] * 255).astype(np.uint8), 'RGBA').resize((W, rh), Image.LANCZOS)
    tex[r * (rh + GAP):r * (rh + GAP) + rh] = np.asarray(row) / 255
Image.fromarray((tex * 255).astype(np.uint8), 'RGBA').save('assets/style/far_range.png')
up = UP_PEAK * hc / band
print('far_range.png %d x %d (rows %d, gap %d); FAR_TILE %.2f deg, FAR_UP %.2f deg' % (W, tex.shape[0], rh, GAP, up * w / hc, up))
