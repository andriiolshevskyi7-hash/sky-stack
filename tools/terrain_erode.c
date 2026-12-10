// Droplet hydraulic erosion for the mountain heightmaps (offline tool, run
// by tools/bake_mountains.gd; the results are committed in assets/terrain).
//   terrain_erode <in.f32> <out.f32> <n> <cell> <droplets> <seed>
// Heights are float32 world units on an n x n grid, `cell` world units
// apart. Thousands of rain droplets run downhill, picking up sediment
// where they speed up and dropping it where they slow down: dendritic
// gullies, sharp ridges and aretes between them, fans at the foot.
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

static unsigned int rs;
static float rnd(void) { rs = rs * 1664525u + 1013904223u; return (rs >> 8) / 16777216.0f; }

int main(int argc, char **argv) {
	if (argc < 7) { fprintf(stderr, "usage\n"); return 1; }
	int n = atoi(argv[3]);
	float cell = atof(argv[4]);
	long drops = atol(argv[5]);
	rs = (unsigned)atoi(argv[6]) * 2654435761u + 1u;
	float *h = malloc(sizeof(float) * n * n);
	FILE *f = fopen(argv[1], "rb");
	if (!f || fread(h, sizeof(float), n * n, f) != (size_t)(n * n)) { fprintf(stderr, "read\n"); return 1; }
	fclose(f);
	// work in units where one cell is 1 and heights are scaled by S, so
	// a 45 degree slope has gradient S
	float S = getenv("ER_S") ? atof(getenv("ER_S")) : 0.12f;
	for (int i = 0; i < n * n; i++) h[i] = h[i] / cell * S;
	// tunables (environment overrides for experiments)
	float INERTIA = 0.08f, CAP = 6.0f, MIN_SLOPE = 0.01f, ERODE = 0.35f, DEPOSIT = 0.25f, EVAP = 0.015f, GRAV = 6.0f;
	int NOFILL = getenv("ER_NOFILL") ? atoi(getenv("ER_NOFILL")) : 1;
	if (getenv("ER_CAP")) CAP = atof(getenv("ER_CAP"));
	if (getenv("ER_ERODE")) ERODE = atof(getenv("ER_ERODE"));
	if (getenv("ER_DEP")) DEPOSIT = atof(getenv("ER_DEP"));
	if (getenv("ER_EVAP")) EVAP = atof(getenv("ER_EVAP"));
	if (getenv("ER_INERTIA")) INERTIA = atof(getenv("ER_INERTIA"));
	const int LIFE = 64, R = 2;
	int bo[64]; float bw[64]; int nb = 0; float ws = 0;
	for (int dy = -R; dy <= R; dy++)
		for (int dx = -R; dx <= R; dx++) {
			float d = sqrtf(dx * dx + dy * dy);
			if (d <= R) { bo[nb] = dy * n + dx; bw[nb] = R - d + 0.5f; ws += bw[nb]; nb++; }
		}
	for (int k = 0; k < nb; k++) bw[k] /= ws;
	for (long d = 0; d < drops; d++) {
		float px = R + 1 + rnd() * (n - 2 * R - 3), py = R + 1 + rnd() * (n - 2 * R - 3);
		float dx = 0, dy = 0, speed = 1, water = 1, sed = 0;
		for (int life = 0; life < LIFE; life++) {
			int ix = (int)px, iy = (int)py;
			float u = px - ix, v = py - iy;
			int i = iy * n + ix;
			float h00 = h[i], h10 = h[i + 1], h01 = h[i + n], h11 = h[i + n + 1];
			float gx = (h10 - h00) * (1 - v) + (h11 - h01) * v;
			float gy = (h01 - h00) * (1 - u) + (h11 - h10) * u;
			float hc = h00 * (1 - u) * (1 - v) + h10 * u * (1 - v) + h01 * (1 - u) * v + h11 * u * v;
			dx = dx * INERTIA - gx * (1 - INERTIA);
			dy = dy * INERTIA - gy * (1 - INERTIA);
			float l = sqrtf(dx * dx + dy * dy);
			if (l < 1e-7f) break;
			dx /= l; dy /= l;
			px += dx; py += dy;
			if (px < R + 1 || py < R + 1 || px >= n - R - 2 || py >= n - R - 2) break;
			int jx = (int)px, jy = (int)py;
			float a = px - jx, b = py - jy;
			int j = jy * n + jx;
			float hn = h[j] * (1 - a) * (1 - b) + h[j + 1] * a * (1 - b) + h[j + n] * (1 - a) * b + h[j + n + 1] * a * b;
			float dh = hn - hc;
			float cap = fmaxf(-dh, MIN_SLOPE) * speed * water * CAP;
			if (dh > 0 && NOFILL) break; // carving only: no ponds of sediment
			if (sed > cap || dh > 0) {
				float dep = dh > 0 ? fminf(dh, sed) : (sed - cap) * DEPOSIT;
				sed -= dep;
				h[i] += dep * (1 - u) * (1 - v);
				h[i + 1] += dep * u * (1 - v);
				h[i + n] += dep * (1 - u) * v;
				h[i + n + 1] += dep * u * v;
			} else {
				float er = fminf((cap - sed) * ERODE, -dh);
				for (int k = 0; k < nb; k++) {
					float t = er * bw[k];
					float *q = &h[i + bo[k]];
					if (t > *q) t = *q;
					*q -= t;
					sed += t;
				}
			}
			speed = sqrtf(fmaxf(0.0f, speed * speed - dh * GRAV));
			water *= 1 - EVAP;
		}
	}
	for (int i = 0; i < n * n; i++) h[i] = h[i] / S * cell;
	f = fopen(argv[2], "wb");
	fwrite(h, sizeof(float), n * n, f);
	fclose(f);
	return 0;
}
