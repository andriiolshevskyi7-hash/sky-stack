"""The cockpit panorama (assets/cockpit/panorama.png) from the painted draft
(docs/art/cockpit/panorama_v1.jpg: 360 x 154 degrees, equirectangular,
2576 x 1104, the nose at the middle column):

- the green glass keyed out (alpha 0) with soft edges and the green spill
  pulled out of the frames' edges;
- the gunsight's glass cut out (the game draws it, tinted, with the ring);
- the painted control stick painted out (the game draws a 3D stick that
  follows the input).

Cockpit3D maps it on a sphere round the pilot's eye (PANO_* constants
there hold the same pixel places as below).

Run: python3 tools/make_cockpit_panorama.py   (needs numpy, opencv-python-headless, Pillow)
"""
import os

import cv2
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "art", "cockpit", "panorama_v1.jpg")
OUT = os.path.join(ROOT, "assets", "cockpit", "panorama.png")

SIGHT_GLASS = (1234, 404, 1340, 458) # x0, y0, x1, y1
STICK = [(1258, 800, 1310, 1000), (1240, 990, 1335, 1080)] # the column, the boot


def main() -> None:
	rgb = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32) / 255.0
	h, w, _ = rgb.shape
	r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
	spill = g - np.maximum(r, b)
	alpha = 1.0 - np.clip((spill - 0.14) / 0.3, 0.0, 1.0)
	# (the glass is pure green: whole windows out, no speckles)
	hard = (spill > 0.35).astype(np.uint8)
	hard = cv2.morphologyEx(hard, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
	alpha = np.minimum(alpha, 1.0 - hard.astype(np.float32))
	alpha = cv2.GaussianBlur(alpha, (3, 3), 0)
	# the green spill on the frames' edges: green no higher than red / blue
	out = rgb.copy()
	out[..., 1] = np.minimum(g, np.maximum(r, b) * 1.04)
	x0, y0, x1, y1 = SIGHT_GLASS
	alpha[y0:y1, x0:x1] = np.minimum(alpha[y0:y1, x0:x1], (spill[y0:y1, x0:x1] < 0.08).astype(np.float32))
	# the stick: painted out from the floor round it
	img8 = (np.clip(out, 0, 1) * 255).astype(np.uint8)
	mask = np.zeros((h, w), np.uint8)
	for (a0, b0, a1, b1) in STICK:
		mask[b0:b1, a0:a1] = 255
	img8 = cv2.inpaint(img8, mask, 7, cv2.INPAINT_TELEA)
	a8 = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
	os.makedirs(os.path.dirname(OUT), exist_ok=True)
	Image.fromarray(np.dstack([img8, a8]), "RGBA").save(OUT, optimize=True)
	print("wrote", OUT, (w, h))


if __name__ == "__main__":
	main()
