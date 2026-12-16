// Multiple-flow-direction flow accumulation for the mountain test (offline).
//   flow_accum <in.f32> <out.f32> <n> <cell>
// Every cell gets one unit of rain; cells are visited from the highest down
// and pass their water to the lower neighbours in proportion to slope^P.
// The output (upslope area in cells) marks the drainage lines that the
// gullies are cut along.
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

static float *H;
static int cmp(const void *a, const void *b) {
	float x = H[*(const int *)a], y = H[*(const int *)b];
	return (x < y) - (x > y);  // descending
}

int main(int argc, char **argv) {
	if (argc < 5) { fprintf(stderr, "usage: flow_accum in out n cell\n"); return 1; }
	int n = atoi(argv[3]);
	float cell = atof(argv[4]);
	const float P = 4.0f;
	long nn = (long)n * n;
	H = malloc(sizeof(float) * nn);
	float *A = malloc(sizeof(float) * nn);
	int *ord = malloc(sizeof(int) * nn);
	FILE *f = fopen(argv[1], "rb");
	if (!f || fread(H, sizeof(float), nn, f) != (size_t)nn) { fprintf(stderr, "read\n"); return 1; }
	fclose(f);
	for (long i = 0; i < nn; i++) { A[i] = 1.0f; ord[i] = (int)i; }
	qsort(ord, nn, sizeof(int), cmp);
	const int DX[8] = {1, 1, 0, -1, -1, -1, 0, 1}, DY[8] = {0, 1, 1, 1, 0, -1, -1, -1};
	for (long k = 0; k < nn; k++) {
		int i = ord[k], x = i % n, y = i / n;
		float w[8], ws = 0;
		for (int d = 0; d < 8; d++) {
			int xx = x + DX[d], yy = y + DY[d];
			w[d] = 0;
			if (xx < 0 || yy < 0 || xx >= n || yy >= n) continue;
			float drop = H[i] - H[yy * n + xx];
			if (drop <= 0) continue;
			float s = drop / (cell * ((DX[d] && DY[d]) ? 1.41421f : 1.0f));
			w[d] = powf(s, P);
			ws += w[d];
		}
		if (ws <= 0) continue;
		for (int d = 0; d < 8; d++)
			if (w[d] > 0) A[(y + DY[d]) * n + x + DX[d]] += A[i] * w[d] / ws;
	}
	f = fopen(argv[2], "wb");
	fwrite(A, sizeof(float), nn, f);
	fclose(f);
	return 0;
}
