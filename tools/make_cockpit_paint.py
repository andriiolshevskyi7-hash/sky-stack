"""The cockpit's painted atlas (assets/cockpit/paint.png, 1024 x 1024): the
surfaces of the propeller fighter's cockpit in the hand-painted look of the
concept (docs/art/cockpit/cockpit_v1_scene.jpg): soft mottled paint, brush
streaks, ink seams, rivets with a lit edge, worn edges and a little rust.
Regions (pixels) match Cockpit3D.P.

Run: python3 tools/make_cockpit_paint.py   (needs numpy, opencv-python-headless, Pillow)
"""
import os

import cv2
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "cockpit", "paint.png")
N = 1024
rng = np.random.default_rng(1938)

# x, y, w, h  (keep in step with Cockpit3D.P)
REG = {
	"wall": (0, 0, 512, 512), # olive panels, seams, rivets
	"frame": (512, 0, 512, 128), # canopy frame steel: a rivet row along u
	"leather": (512, 128, 512, 128), # the padded sill rolls, the coaming lip
	"coaming": (512, 256, 512, 128), # navy painted coaming
	"cowl": (512, 384, 512, 128), # red cowling, panel lines along u
	"khaki": (0, 512, 256, 256), # trousers
	"seat": (256, 512, 256, 256), # dark brown leather
	"steel": (512, 512, 256, 256), # bare worn steel (stick, quadrant)
	"grip": (768, 512, 256, 256), # dark rubber / bakelite grip
	"wing": (0, 768, 512, 256), # red wing skin
	"glass": (512, 768, 64, 64),
	"brass": (576, 768, 128, 128),
	"console": (768, 768, 256, 256), # olive console top
}


def noise(h, w, scale, octaves=4):
	"""Smooth value noise in -1..1 (blurred random fields, octaves)."""
	out = np.zeros((h, w), np.float32)
	amp, tot = 1.0, 0.0
	for o in range(octaves):
		s = max(1, int(scale / (2 ** o)))
		f = rng.standard_normal((h // s + 2, w // s + 2)).astype(np.float32)
		f = cv2.resize(f, (w + 2 * s, h + 2 * s), interpolation=cv2.INTER_CUBIC)[s:s + h, s:s + w]
		out += f * amp
		tot += amp
		amp *= 0.5
	out /= tot
	return out / (np.abs(out).max() + 1e-6)


def streaks(h, w, length, angle=0.0):
	"""Brush streaks: noise smeared along `angle` (degrees)."""
	f = rng.standard_normal((h, w)).astype(np.float32)
	k = np.zeros((length, length), np.float32)
	k[length // 2, :] = 1.0 / length
	m = cv2.getRotationMatrix2D((length / 2 - 0.5, length / 2 - 0.5), angle, 1.0)
	k = cv2.warpAffine(k, m, (length, length))
	f = cv2.filter2D(f, -1, k / max(k.sum(), 1e-6), borderType=cv2.BORDER_WRAP)
	f = cv2.GaussianBlur(f, (0, 0), 1.2)
	return f / (np.abs(f).max() + 1e-6)


def paint(h, w, base, mottle=0.1, streak=0.06, angle=0.0, scale=90):
	c = np.ones((h, w, 3), np.float32) * (np.array(base, np.float32) / 255.0)
	n = noise(h, w, scale)
	tone = 1.0 + mottle * n
	tone += streak * streaks(h, w, 31, angle)
	c *= tone[..., None]
	# a slight hue drift (warm in the light patches, cool in the dark)
	c[..., 0] *= 1.0 + 0.03 * n
	c[..., 2] *= 1.0 - 0.03 * n
	return c


def ink_line(c, p0, p1, width=2, dark=0.35, light=True):
	"""An inked seam: a dark line and a lit edge under it."""
	img = (np.clip(c, 0, 1) * 255).astype(np.uint8).copy()
	col = tuple(int(v) for v in (np.array([30, 30, 28]) * 1.0))
	cv2.line(img, p0, p1, col, width, cv2.LINE_AA)
	if light:
		off = (0, width) if abs(p1[0] - p0[0]) > abs(p1[1] - p0[1]) else (width, 0)
		q0 = (p0[0] + off[0], p0[1] + off[1])
		q1 = (p1[0] + off[0], p1[1] + off[1])
		over = img.copy()
		cv2.line(over, q0, q1, (255, 250, 230), 1, cv2.LINE_AA)
		img = cv2.addWeighted(over, 0.35, img, 0.65, 0)
	c[:] = img.astype(np.float32) / 255.0


def rivet(c, x, y, r, base):
	img = (np.clip(c, 0, 1) * 255).astype(np.uint8)
	b = tuple(int(v) for v in base)
	cv2.circle(img, (x + 1, y + 2), r, (25, 25, 22), -1, cv2.LINE_AA) # shadow
	cv2.circle(img, (x, y), r, b, -1, cv2.LINE_AA)
	cv2.circle(img, (x, y), r, (30, 30, 28), 1, cv2.LINE_AA) # ink
	hl = (min(255, b[0] + 90), min(255, b[1] + 90), min(255, b[2] + 80))
	cv2.circle(img, (x - r // 3, y - r // 3), max(1, r // 3), hl, -1, cv2.LINE_AA)
	c[:] = img.astype(np.float32) / 255.0


def wear(c, amount, rust=0.0):
	"""Chipped paint (light scratches) and a few rust blotches."""
	h, w, _ = c.shape
	img = (np.clip(c, 0, 1) * 255).astype(np.uint8)
	over = img.copy()
	for _ in range(int(amount * h * w / 4000)):
		x, y = rng.integers(0, w), rng.integers(0, h)
		l = rng.integers(3, 14)
		a = rng.uniform(0, np.pi)
		cv2.line(over, (int(x), int(y)), (int(x + l * np.cos(a)), int(y + l * np.sin(a))), (200, 200, 185), 1, cv2.LINE_AA)
	img = cv2.addWeighted(over, 0.5, img, 0.5, 0)
	c[:] = img.astype(np.float32) / 255.0
	if rust > 0:
		m = (noise(h, w, 24, 3) > 0.55).astype(np.float32)
		m = cv2.GaussianBlur(m, (0, 0), 2.0) * rust
		rc = np.array([120, 62, 34], np.float32) / 255.0
		c[:] = c * (1 - m[..., None]) + rc * m[..., None]


def edge_shade(c, k=0.25):
	"""Darker towards the region's border (paint pooled in the seams)."""
	h, w, _ = c.shape
	y = np.minimum(np.arange(h), np.arange(h)[::-1])[:, None] / (h * 0.5)
	x = np.minimum(np.arange(w), np.arange(w)[::-1])[None, :] / (w * 0.5)
	d = np.minimum(np.clip(x * 6, 0, 1), np.clip(y * 6, 0, 1))
	c *= (1 - k + k * d)[..., None]


def region_wall():
	w = h = 512
	c = paint(h, w, (104, 116, 76), mottle=0.14, streak=0.07, angle=80)
	# panels: two seams across, one down; rivet rows along them
	for y in (170, 340):
		ink_line(c, (0, y), (w, y), 2)
		for x in range(14, w, 28):
			rivet(c, x, y - 9, 4, (120, 132, 92))
	ink_line(c, (256, 0), (256, h), 2)
	for y in range(14, h, 28):
		rivet(c, 256 + 10, y, 4, (120, 132, 92))
	wear(c, 1.2, rust=0.35)
	edge_shade(c, 0.15)
	return c


def region_strip(base, rivets, angle=0, rust=0.0, lines=()):
	w, h = 512, 128
	c = paint(h, w, base, mottle=0.12, streak=0.08, angle=angle, scale=60)
	for y in lines:
		ink_line(c, (0, y), (w, y), 2)
	if rivets:
		for x in range(16, w, 32):
			rivet(c, x, h // 2, 6, tuple(min(255, v + 15) for v in base))
	wear(c, 0.8, rust)
	return c


def region_leather():
	w, h = 512, 128
	c = paint(h, w, (152, 84, 50), mottle=0.18, streak=0.1, angle=0, scale=50)
	# the roll: a light band along the top, shadow under it, stitching
	y = np.linspace(0, 1, h)[:, None]
	shade = 0.7 + 0.5 * np.exp(-((y - 0.32) ** 2) / 0.02) - 0.25 * y
	c *= shade[..., None]
	for x in range(0, w, 128):
		ink_line(c, (x, 0), (x, h), 2, light=False)
	img = (np.clip(c, 0, 1) * 255).astype(np.uint8)
	for x in range(4, w, 12):
		cv2.line(img, (x, 104), (x + 6, 104), (210, 170, 120), 1, cv2.LINE_AA)
	return img.astype(np.float32) / 255.0


def region_plain(size, base, mottle=0.12, streak=0.06, angle=0, wear_k=0.5, rust=0.0):
	c = paint(size[1], size[0], base, mottle, streak, angle, scale=60)
	if wear_k:
		wear(c, wear_k, rust)
	return c


def region_cowl():
	c = region_strip((205, 72, 56), False, angle=0, lines=(40, 100))
	# a sheen along the top of the hood
	h = c.shape[0]
	y = np.linspace(0, 1, h)[:, None]
	c *= (1.0 + 0.18 * np.exp(-((y - 0.5) ** 2) / 0.03))[..., None]
	for x in range(20, 512, 40):
		rivet(c, x, 40 - 7, 3, (215, 90, 70))
	return c


def region_console():
	c = region_plain((256, 256), (98, 110, 72), 0.14, 0.06, 90, 1.0, 0.25)
	for p in ((20, 20), (236, 20), (20, 236), (236, 236)):
		rivet(c, p[0], p[1], 5, (120, 130, 95))
	ink_line(c, (0, 128), (256, 128), 2)
	edge_shade(c, 0.25)
	return c


def main():
	atlas = np.zeros((N, N, 3), np.float32)
	parts = {
		"wall": region_wall(),
		"frame": region_strip((122, 134, 140), True, angle=0, rust=0.12, lines=(6, 121)),
		"leather": region_leather(),
		"coaming": region_strip((66, 80, 112), False, angle=0, lines=()),
		"cowl": region_cowl(),
		"khaki": region_plain((256, 256), (168, 142, 100), 0.16, 0.1, 70, 0.0),
		"seat": region_plain((256, 256), (96, 58, 38), 0.2, 0.1, 90, 0.3),
		"steel": region_plain((256, 256), (140, 146, 148), 0.12, 0.12, 90, 1.2, 0.1),
		"grip": region_plain((256, 256), (52, 38, 30), 0.15, 0.08, 90, 0.2),
		"wing": region_strip((205, 72, 56), False, angle=0, lines=(64,)),
		"glass": np.ones((64, 64, 3), np.float32),
		"brass": region_plain((128, 128), (176, 132, 70), 0.18, 0.1, 0, 0.6),
		"console": region_console(),
	}
	for k, (x, y, w, h) in REG.items():
		p = parts[k]
		if p.shape[:2] != (h, w):
			p = cv2.resize(p, (w, h), interpolation=cv2.INTER_AREA)
		atlas[y:y + h, x:x + w] = p
	img = Image.fromarray((np.clip(atlas, 0, 1) * 255).astype(np.uint8), "RGB").convert("RGBA")
	os.makedirs(os.path.dirname(OUT), exist_ok=True)
	img.save(OUT, optimize=True)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
