"""Builds the launcher icons from the painted drafts in docs/art/icon.

  icon_v1_green.jpg  the plane on a flat green screen -> keyed foreground
  icon_v1_full.jpg   the same plane in the sky        -> the background
                     (the plane painted out, softly blurred)

Writes assets/icon/:
  icon_512.png      full-bleed square (Play Store, the project's icon)
  icon_192.png      the legacy launcher icon
  icon_fg_432.png   adaptive foreground: the plane inside the safe zone
  icon_bg_432.png   adaptive background: the sky

Run: python3 tools/make_icon.py   (needs numpy, opencv-python-headless, Pillow)
"""
import os
import sys

import cv2
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "art", "icon")
OUT = os.path.join(ROOT, "assets", "icon")
WORK = 1024  # working size of the square drafts
PLANE_IN_FULL = 0.80  # the plane's bbox over the full-bleed icon's side
PLANE_IN_FG = 0.62  # ... over the adaptive foreground (the 66/108 safe zone)


def load(name: str) -> np.ndarray:
	img = Image.open(os.path.join(SRC, name)).convert("RGB").resize((WORK, WORK), Image.LANCZOS)
	return np.asarray(img).astype(np.float32) / 255.0


def key(rgb: np.ndarray) -> np.ndarray:
	"""Green screen -> RGBA: alpha from how far green rises over red and
	blue; the green spill pulled out of the edges and the prop's blur."""
	r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
	spill = g - np.maximum(r, b)
	alpha = 1.0 - np.clip((spill - 0.12) / 0.45, 0.0, 1.0)
	alpha = cv2.GaussianBlur(alpha, (3, 3), 0)
	out = rgb.copy()
	out[..., 1] = np.minimum(g, np.maximum(r, b) * 1.02)
	# (the keyed pixels' colour un-mixed from the green behind them)
	return np.dstack([out, alpha])


def bbox(alpha: np.ndarray) -> tuple:
	ys, xs = np.where(alpha > 0.05)
	return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def place(fg: np.ndarray, side: int, fill: float) -> np.ndarray:
	"""The keyed plane scaled so its bbox's longer side is fill * side,
	centred on a transparent square."""
	x0, y0, x1, y1 = bbox(fg[..., 3])
	crop = fg[y0:y1, x0:x1]
	k = fill * side / max(x1 - x0, y1 - y0)
	w, h = max(1, round((x1 - x0) * k)), max(1, round((y1 - y0) * k))
	crop = cv2.resize(crop, (w, h), interpolation=cv2.INTER_AREA)
	canvas = np.zeros((side, side, 4), np.float32)
	ox, oy = (side - w) // 2, (side - h) // 2
	canvas[oy:oy + h, ox:ox + w] = crop
	return canvas


def background(full: np.ndarray, plane_alpha: np.ndarray) -> np.ndarray:
	"""The full painting with its plane painted out (the drafts share the
	plane's place), softly blurred so the new plane stands out."""
	mask = (plane_alpha > 0.02).astype(np.uint8) * 255
	mask = cv2.dilate(mask, np.ones((25, 25), np.uint8))
	img8 = (full * 255).astype(np.uint8)
	small = cv2.resize(img8, (256, 256), interpolation=cv2.INTER_AREA)
	small_mask = cv2.resize(mask, (256, 256), interpolation=cv2.INTER_NEAREST)
	filled = cv2.inpaint(small, small_mask, 9, cv2.INPAINT_TELEA)
	filled = cv2.resize(filled, (WORK, WORK), interpolation=cv2.INTER_CUBIC)
	m = cv2.GaussianBlur(mask.astype(np.float32) / 255.0, (61, 61), 0)[..., None]
	out = img8.astype(np.float32) * (1 - m) + filled.astype(np.float32) * m
	return cv2.GaussianBlur(out, (0, 0), 2.5) / 255.0


def over(bg: np.ndarray, fg: np.ndarray) -> np.ndarray:
	a = fg[..., 3:4]
	return bg * (1 - a) + fg[..., :3] * a


def save(arr: np.ndarray, name: str, side: int) -> None:
	mode = "RGBA" if arr.shape[2] == 4 else "RGB"
	img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), mode)
	img.resize((side, side), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)
	print("wrote", name, side)


def main() -> int:
	os.makedirs(OUT, exist_ok=True)
	plane = key(load("icon_v1_green.jpg"))
	bg = background(load("icon_v1_full.jpg"), plane[..., 3])
	full = over(bg, place(plane, WORK, PLANE_IN_FULL))
	save(full, "icon_512.png", 512)
	save(full, "icon_192.png", 192)
	save(place(plane, WORK, PLANE_IN_FG), "icon_fg_432.png", 432)
	save(bg, "icon_bg_432.png", 432)
	return 0


if __name__ == "__main__":
	sys.exit(main())
