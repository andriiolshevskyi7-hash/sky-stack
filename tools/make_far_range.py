# assets/style/far_range.png (the far ranges in sky.gdshader) from the
# painted panoramas in assets/style/src/far_range_*.jpg (Nano Banana, white
# sky, a band of haze at the foot): the sky cut out, each panorama followed
# by its mirror image (their edges meet without a seam), all in a row, to
# 4096 wide. Prints the tile's width in degrees for FAR_TILE.
# /usr/local/bin/python3 tools/make_far_range.py   (needs PIL, numpy)
import glob, numpy as np
from PIL import Image
UP = 4.8 # degrees from the horizon (the haze's even band) to the top row
TOP, HORIZON = 396, 990 # rows in a 1104-high panorama (scaled for others)
W = 4096
parts = []
for p in sorted(glob.glob('assets/style/src/far_range_*.jpg')):
    im = np.asarray(Image.open(p).convert('RGB')).astype(np.float32) / 255
    k = im.shape[0] / 1104.0
    im = im[int(TOP * k):int(HORIZON * k)]
    mn = im.min(-1)
    # the sky: from the top down, down to the first painted pixel
    first = np.argmax(mn < 0.95, axis=0)
    rows = np.arange(im.shape[0])[:, None]
    sky = rows < first[None, :]
    a = np.where(sky, np.clip((0.995 - mn) / 0.045, 0, 1), 1.0)
    # (the white the edge was painted over taken back out)
    rgb = np.clip((im - (1 - a[..., None])) / np.maximum(a[..., None], 1e-3), 0, 1)
    rgba = np.dstack([rgb, a])
    parts += [rgba, rgba[:, ::-1]]
strip = np.concatenate(parts, axis=1)
h = int(round(strip.shape[0] * W / strip.shape[1]))
out = Image.fromarray((strip * 255).astype(np.uint8), 'RGBA').resize((W, h), Image.LANCZOS)
out.save('assets/style/far_range.png')
print('far_range.png %d x %d; FAR_TILE %.2f deg, FAR_UP %.2f deg' % (W, h, UP * W / h, UP))
