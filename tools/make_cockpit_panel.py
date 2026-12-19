"""The cockpit's instrument panel texture from the painted draft
(docs/art/cockpit/panel_v1_b.jpg): the sky in the two top corners cut out
(alpha 0: the shader discards it, the arched top shows), 2048 px wide.

Run: python3 tools/make_cockpit_panel.py   (needs numpy, opencv-python-headless, Pillow)
"""
import os

import cv2
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "art", "cockpit", "panel_v1_b.jpg")
OUT = os.path.join(ROOT, "assets", "cockpit", "panel.png")
WIDTH = 2048

rgb = np.asarray(Image.open(SRC).convert("RGB"))
h, w, _ = rgb.shape
f = rgb.astype(np.int32)
# light sky blue: bright, blue over red
sky = ((f[..., 2] > 170) & (f[..., 0] > 120) & (f[..., 2] - f[..., 0] > 15)).astype(np.uint8)
# only what touches the image's top or sides (flood from the border)
mask = np.zeros((h + 2, w + 2), np.uint8)
outside = np.zeros((h, w), np.uint8)
for x0, y0 in [(0, 0), (w - 1, 0), (0, h // 3), (w - 1, h // 3)]:
	if sky[y0, x0]:
		tmp = sky.copy() * 255
		cv2.floodFill(tmp, mask, (x0, y0), 128)
		outside |= (tmp == 128).astype(np.uint8)
outside = cv2.dilate(outside, np.ones((5, 5), np.uint8))
alpha = (1 - outside) * 255
img = Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), "RGBA")
img = img.resize((WIDTH, round(h * WIDTH / w)), Image.LANCZOS)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT, optimize=True)
print("wrote", OUT, img.size, "cut", int(outside.sum()), "px")
