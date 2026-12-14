# Cuts the cumulus masses out of the painted skies (assets/style/alpine_sky.png,
# harbour_sky.png) into assets/style/painted_clouds.png: four cells of 1024x512,
# each cloud bottom-centred with its own alpha (PaintedClouds).
# python3 tools/make_cloud_atlas.py assets/style assets/style/painted_clouds.png
import sys, numpy as np
from PIL import Image, ImageFilter
src_dir, out = sys.argv[1], sys.argv[2]
# (image, x0, y0, x1, y1) crops of whole cloud masses in the painted skies
crops = [("alpine_sky.png", 1110, 8, 2125, 640),
         ("alpine_sky.png", 0, 255, 640, 660),
         ("harbour_sky.png", 840, 0, 2165, 650),
         ("harbour_sky.png", 0, 310, 560, 655)]
CW, CH = 1024, 512
atlas = np.zeros((CH * 2, CW * 2, 4), np.uint8)
def dilate(m):
    o = m.copy()
    o[1:] |= m[:-1]; o[:-1] |= m[1:]; o[:, 1:] |= m[:, :-1]; o[:, :-1] |= m[:, 1:]
    return o
for k, (name, x0, y0, x1, y1) in enumerate(crops):
    im = np.asarray(Image.open(f"{src_dir}/{name}").convert("RGB").crop((x0, y0, x1, y1))).astype(float) / 255
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    # sky: saturated blue; cloud: pale or warm. Flood the sky in from the
    # crop's top and sides through sky-coloured pixels: what it cannot reach
    # (the shaded hollows inside a cloud) stays cloud.
    # (the painted sky is smooth, the clouds' shaded hollows are brushy:
    # the local texture tells them apart where their colours meet)
    lum = 0.3 * r + 0.55 * g + 0.15 * b
    L = Image.fromarray((lum * 255).astype(np.uint8))
    m1 = np.asarray(L.filter(ImageFilter.BoxBlur(3))).astype(float) / 255
    m2 = np.asarray(Image.fromarray((lum * lum * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(3))).astype(float) / 255
    var = np.clip(m2 - m1 * m1, 0, 1)
    smooth = var < 0.0016
    sky_like = (r < 0.40) & ((b - r) > 0.25) & (smooth | (r < 0.14))
    reach = np.zeros_like(sky_like)
    reach[0, :] = sky_like[0, :]; reach[:, 0] = sky_like[:, 0]; reach[:, -1] = sky_like[:, -1]
    if k == 3: reach[-1, :] = sky_like[-1, :]  # (its base is open sky)
    for _ in range(4000):
        nxt = dilate(reach) & sky_like
        if (nxt == reach).all(): break
        reach = nxt
    cloud = ~reach
    # drop specks and wisps: keep only cloud with plenty of cloud round it
    big = np.asarray(Image.fromarray((cloud * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(16))).astype(float) / 255
    cloud = cloud & (big > 0.5)
    # where the crop cut through a cloud bank (base and sides), end the cloud
    # in a lumpy edge that follows its painted puffs: the bright, lit puffs
    # reach further out than the shaded hollows between them
    h, w = cloud.shape
    yy = np.linspace(0, 1, h)[:, None]; xx = np.linspace(0, 1, w)[None, :]
    env = np.minimum(np.minimum((1 - yy) / 0.2, xx / 0.17), (1 - xx) / 0.17)
    lit = np.asarray(L.filter(ImageFilter.GaussianBlur(5))).astype(float) / 255
    rng = np.random.default_rng(k + 7)
    nz = np.asarray(Image.fromarray((rng.random((h // 24 + 2, w // 24 + 2)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float) / 255
    cloud = cloud & (env * (0.45 + 0.9 * lit + 0.35 * (nz - 0.5)) > 0.55)
    if k == 0:
        cloud[: int(h * 0.32), int(w * 0.8):] = False  # (stray wisps above its shoulder)
    a = Image.fromarray((cloud * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))
    alpha = np.asarray(a).astype(float) / 255
    if name == "harbour_sky.png":
        # (its shadows lean lilac: turn them to the alpine sky's teal so
        # every cloud is painted in the one hand)
        shade = np.clip(1 - lum, 0, 1)[..., None]
        im = np.clip(im + shade * np.array([-0.24, 0.06, -0.03]), 0, 1)
    rgba = np.dstack([im, alpha])
    img = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")
    s = min(CW / w, CH / h)
    img = img.resize((int(w * s), int(h * s)), Image.LANCZOS)
    cx, cy = (k % 2) * CW, (k // 2) * CH
    ox, oy = (CW - img.width) // 2, CH - img.height  # bottom-centred in its cell
    atlas[cy + oy: cy + oy + img.height, cx + ox: cx + ox + img.width] = np.asarray(img)
    print(name, (w, h), "->", img.size, "cell", k, "rect", (ox / CW, oy / CH, (ox + img.width) / CW, 1.0))
# bleed colour into transparent texels so filtering leaves no dark halo
rgb = atlas[..., :3].astype(float); al = atlas[..., 3:].astype(float) / 255
Image.fromarray(atlas, "RGBA").save(out)
