// Mountain terrain (MountainWorld) from a heightmap. Snow by height and slope,
// bare rock on steep faces, dark speckled forests (also through the snow),
// a patchwork of fields on the valley floor; lit by the sun in soft bands
// with shadows marched across the heightmap, sky fill, cloud shadows, haze.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float size = 24000.0;
uniform float snowline = 950.0;
uniform float fields_h = 300.0;
uniform float k = 1.3; // scale of the ground detail (trees, fields, rock)
uniform float top_h = 4600.0; // highest peak: shadow rays stop above it
uniform bool winter = false; // deep snow everywhere, dark conifers through it
uniform float treeline = 2300.0;

varying vec3 wpos;

// one layer of trees on a jittered grid of cell size cs: round dark crowns
// lit on the sunny side, a little snow on some, a short shadow on the snow.
// dens: share of cells with a tree (< 0: only the rare lone tree, `lone`).
vec3 trees_at(vec2 xz, float cs, float dens, float lone, vec3 ground, vec3 conifer, vec3 snow) {
	vec2 tc = floor(xz / cs);
	vec2 tpos = (tc + 0.5 + (vec2(hash12(tc + 1.3), hash12(tc + 4.1)) - 0.5) * 0.45) * cs;
	float tr = cs * (0.3 + 0.16 * hash12(tc + 8.8));
	float d = dens >= 0.0 ? dens : (hash12(tc + 31.0) < lone ? 1.0 : 0.0);
	if (hash12(tc + 2.2) >= d) return ground;
	vec2 sdir = normalize(sun_dir.xz + vec2(1e-4));
	vec3 c = ground;
	if (length(xz - (tpos - sdir * tr * 1.1)) < tr * 1.05) c = ground * 0.74;
	if (length(xz - tpos) < tr) {
		c = conifer * (dot(xz - tpos, sdir) > tr * 0.25 ? 1.45 : 1.0);
		if (length(xz - tpos - sdir * tr * 0.3) < tr * 0.38 && hash12(tc + 5.5) > 0.4) c = mix(conifer, snow, 0.6);
	}
	return c;
}

// smooth value noise 0..1 (large forest masses)
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float H(vec2 xz) {
	return texture(hmap, xz / size + 0.5).r;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y = H(w.xz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float e = size / 512.0;
	float hl = H(wpos.xz - vec2(e, 0.0));
	float hr = H(wpos.xz + vec2(e, 0.0));
	float hd = H(wpos.xz - vec2(0.0, e));
	float hu = H(wpos.xz + vec2(0.0, e));
	vec3 n = normalize(vec3(hl - hr, 2.0 * e, hd - hu));
	// rocky detail
	vec2 s1 = texture(detail, wpos.xz / (900.0 * k)).rg - 0.5;
	vec2 s2 = texture(detail, wpos.xz / (260.0 * k)).rg - 0.5;
	n = normalize(n + vec3(s1.x + s2.x * 0.6, 0.0, s1.y + s2.y * 0.6) * 0.9 * smoothstep(fields_h - 60.0, fields_h + 60.0, wpos.y));
	// close up: fine rock relief, projected onto the face it lies on (no
	// stretching on cliffs)
	float dist = length(cam_pos - wpos);
	float near_k = 1.0 - smoothstep(700.0, 3200.0, dist);
	float steep0 = 1.0 - smoothstep(0.5, 0.8, n.y);
	vec2 tp = abs(n.x) > abs(n.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	tp = mix(wpos.xz, tp, step(0.5, steep0));
	if (near_k > 0.0) {
		vec2 s3 = texture(detail, tp / 58.0).rg - 0.5;
		vec2 s4 = texture(detail, tp / 19.0).rg - 0.5;
		n = normalize(n + (vec3(s3.x, s3.y * 0.4, s3.y) * 1.3 + vec3(s4.x, s4.y * 0.4, s4.y) * 0.7) * near_k * (0.35 + steep0 * 0.9));
	}
	// rock strata (horizontal bands) and their ledges
	float strata = fract(wpos.y / 36.0 + texture(detail, tp / 340.0).b * 0.9);
	float h = wpos.y;
	float var1 = texture(detail, wpos.xz / (3100.0 * k)).b;
	float var2 = texture(detail, wpos.xz / (610.0 * k)).b;
	float trees = texture(detail, wpos.xz / (41.0 * k) + vec2(0.37, 0.11)).b;
	float trees2 = texture(detail, wpos.xz / (17.0 * k)).b;
	float sl = snowline + (var1 - 0.5) * 700.0;
	float steep = 1.0 - smoothstep(0.55, 0.74, n.y);
	vec3 col;
	vec3 SNOW = vec3(0.93, 0.95, 1.0);
	vec3 ROCK = mix(vec3(0.36, 0.34, 0.35), vec3(0.5, 0.47, 0.44), var2);
	vec3 FOREST = mix(vec3(0.07, 0.13, 0.11), vec3(0.13, 0.21, 0.15), trees2);
	vec3 MEADOW = mix(vec3(0.34, 0.42, 0.22), vec3(0.45, 0.47, 0.25), var2);
	float forest_amt = smoothstep(0.35, 0.6, var1 * 0.6 + var2 * 0.6) * (1.0 - smoothstep(sl + 250.0, sl + 650.0, h));
	bool tree = trees * 0.75 + trees2 * 0.45 > 0.62 - forest_amt * 0.35;
	if (h < fields_h) {
		// patchwork fields on the valley floor (rotated grid, hedges)
		vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz;
		vec2 cell = floor(q / (vec2(240.0, 170.0) * k));
		vec2 f = fract(q / (vec2(240.0, 170.0) * k));
		float r = hash12(cell);
		vec3 fc = r < 0.25 ? vec3(0.55, 0.50, 0.28) : (r < 0.5 ? vec3(0.40, 0.48, 0.24) : (r < 0.75 ? vec3(0.50, 0.40, 0.28) : vec3(0.33, 0.40, 0.21)));
		fc *= 0.9 + 0.2 * hash12(cell + 7.0);
		// furrows / crop rows and a little soil noise inside each field
		float rows = step(0.5, fract(q.x / (9.0 * k) + hash12(cell) * 3.0));
		fc *= 0.93 + 0.07 * rows * step(0.5, hash12(cell + 3.0));
		fc *= 0.94 + 0.12 * var2;
		// hedgerows of dark trees along some field edges
		float edge = min(min(f.x, 1.0 - f.x) * 240.0 * k, min(f.y, 1.0 - f.y) * 170.0 * k);
		if (edge < 3.0 * k && trees2 > 0.35) fc = FOREST;
		col = mix(fc, MEADOW, smoothstep(fields_h - 80.0, fields_h, h));
		if (tree && forest_amt > 0.6) col = FOREST;
	} else {
		col = tree ? FOREST : MEADOW;
		// snow lies on the gentler slopes, trees poke through below the line
		float snow = smoothstep(sl - 80.0, sl + 80.0, h) * smoothstep(0.42, 0.62, n.y);
		vec3 snowy = (tree && h < sl + 500.0) ? mix(FOREST, SNOW, 0.25) : SNOW;
		col = mix(col, snowy, snow);
		col = mix(col, ROCK, steep * (1.0 - snow * 0.6));
	}
	if (winter) {
		// deep winter: snow over everything, dark conifer forests poking
		// through it (dense in the valleys, thinning up to the treeline),
		// rock showing on the steepest faces, snowed-over fields below
		float dens = smoothstep(0.3, 0.62, var1 * 0.55 + var2 * 0.6) * (1.0 - smoothstep(treeline - 350.0, treeline + 150.0, h));
		dens = max(dens, 0.25 * (1.0 - smoothstep(treeline - 600.0, treeline, h)));
		// the valleys and low slopes are thick with forest
		dens = max(dens, 0.8 * (1.0 - smoothstep(600.0, 1700.0, h)) * smoothstep(0.22, 0.48, var2 + var1 * 0.4));
		bool conifer = trees * 0.7 + trees2 * 0.5 > 0.74 - dens * 0.5;
		vec3 SNOW_W = mix(vec3(0.76, 0.8, 0.88), vec3(0.85, 0.88, 0.94), trees2);
		vec3 CONIFER = mix(vec3(0.05, 0.1, 0.11), vec3(0.1, 0.17, 0.17), trees2);
		vec3 ROCK_W = mix(vec3(0.2, 0.21, 0.25), vec3(0.34, 0.32, 0.33), var2);
		ROCK_W *= 0.82 + 0.3 * smoothstep(0.35, 0.65, strata);
		col = SNOW_W;
		// footprint of one screen pixel: fine patterns fade to their
		// average tone before they can shimmer into stripes
		float px = length(fwidth(wpos.xz));
		float fine = 1.0 - smoothstep(10.0, 28.0, px);
		if (h < fields_h) {
			// valley floor: the war's landscape. Coordinates along / across
			// the valley (same as MountainWorld.valley_point)
			vec2 AX = vec2(-0.5667, -0.8239);
			float va = dot(wpos.xz, AX);
			float vc = -wpos.x * AX.y + wpos.z * AX.x;
			float dc = vc - (1500.0 * sin(va / 3400.0) + 600.0 * sin(va / 1150.0 + 1.0));
			float d_road = abs(dc - 380.0);
			// snowed-over fields with dotted hedgerows
			vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz;
			vec2 f = fract(q / (vec2(240.0, 170.0) * k));
			vec2 cell = floor(q / (vec2(240.0, 170.0) * k));
			col *= 0.97 + 0.05 * hash12(cell);
			float edge = min(min(f.x, 1.0 - f.x) * 240.0 * k, min(f.y, 1.0 - f.y) * 170.0 * k);
			if (edge < 2.5 * k && trees2 > 0.45 && hash12(cell + 11.0) > 0.35) col = mix(col, CONIFER, fine);
			// forests in clumps with clear edges; lone trees in the open
			float clump = vnoise(wpos.xz / 900.0) * 0.55 + vnoise(wpos.xz / 2300.0 + 17.0) * 0.45 + vnoise(wpos.xz / 170.0) * 0.16 + (trees - 0.5) * 0.12;
			clump -= 0.3 * (1.0 - smoothstep(40.0, 140.0, d_road)) + 0.4 * (1.0 - smoothstep(250.0, 420.0, abs(dc)));
			// villages along the road (GroundForces.VILLAGES) stand in clearings
			for (int vi = 0; vi < 3; vi++) {
				float vpos = vi == 0 ? -4300.0 : (vi == 1 ? -150.0 : 3900.0);
				clump -= 0.5 * (1.0 - smoothstep(380.0, 560.0, length(vec2(va - vpos, dc - 380.0))));
			}
			bool wood = clump > 0.69;
			float edge_t = smoothstep(0.69, 0.76, clump); // woods thin out at the edge
			// single trees on a jittered grid (near) and tree groups on a
			// coarser one (far), blended by the pixel footprint
			float dens_n = wood ? 0.45 + 0.5 * edge_t : (clump > 0.62 ? 0.22 : -1.0);
			vec3 near_t = trees_at(wpos.xz, 13.0, dens_n, 0.012, col, CONIFER, SNOW_W);
			vec3 far_t = trees_at(wpos.xz, 40.0, wood ? 0.4 + 0.45 * edge_t : (clump > 0.62 ? 0.12 : -1.0), 0.0, col, CONIFER, SNOW_W);
			vec3 far_c = wood ? mix(CONIFER, SNOW_W, 0.22 + 0.2 * vnoise(wpos.xz / 45.0)) : col;
			float fine2 = 1.0 - smoothstep(32.0, 90.0, px);
			col = mix(mix(far_c, far_t, fine2), near_t, fine);
			// the front: no-man's land between the two lines is churned up,
			// shell craters thicken towards it, zigzag trenches in front of
			// each side's pillboxes
			float front = 1.0 - smoothstep(900.0, 2000.0, abs(va));
			float band = smoothstep(2600.0, 1200.0, abs(dc));
			vec2 cc = floor(wpos.xz / 46.0);
			float hr = hash12(cc);
			float nml = 1.0 - smoothstep(500.0, 1300.0, abs(va)); // no-man's land
			if (hr < (0.3 * nml + 0.06 * front) * band * smoothstep(0.35, 0.6, var2 + var1 * 0.3)) {
				vec2 cp = (cc + 0.2 + 0.6 * vec2(hash12(cc + 3.1), hash12(cc + 5.7))) * 46.0;
				float R = 6.0 + 9.0 * hash12(cc + 9.3);
				float dd = length(wpos.xz - cp) / R;
				if (dd < 2.2) col = mix(col, col * 0.72, (1.0 - smoothstep(1.0, 2.2, dd)) * 0.6); // soot splash
				if (dd < 1.0) col = mix(vec3(0.24, 0.22, 0.21), vec3(0.5, 0.52, 0.56), smoothstep(0.55, 0.8, dd)); // pit, rim
				if (dd < 0.45) col = vec3(0.17, 0.16, 0.16);
			}
			for (int side = -1; side <= 1; side += 2) {
				// zigzag fire trench (distance measured across its slope)
				float zig = abs(fract(vc / 84.0) - 0.5) * 2.0 * 20.0 + 14.0 * sin(vc / 260.0 + float(side));
				float zig1 = abs(fract((vc + 1.0) / 84.0) - 0.5) * 2.0 * 20.0 + 14.0 * sin((vc + 1.0) / 260.0 + float(side));
				float dt = abs(va - float(side) * 1100.0 - zig) / sqrt(1.0 + (zig1 - zig) * (zig1 - zig));
				if (abs(dc) > 260.0 && abs(dc) < 1500.0) {
					if (dt < 7.0) col = mix(col, vec3(0.62, 0.62, 0.64), 0.7); // spoil, dirty snow
					if (dt < 3.2) col = vec3(0.2, 0.19, 0.19);
				}
			}
			// the valley road the convoys use: packed, dirty snow with ruts
			if (d_road < 13.0 && abs(va) < 9000.0) {
				vec3 rd = vec3(0.6, 0.58, 0.58) * (0.94 + 0.06 * trees2);
				float rut = abs(abs(dc - 380.0) - 3.8);
				if (rut < 1.1 && fine > 0.3) rd *= 0.72;
				col = mix(rd, col * 1.03, smoothstep(9.0, 13.0, d_road));
			}
		} else if (conifer) {
			col = mix(CONIFER, SNOW_W, 0.12 * step(0.6, trees));
		}
		// dark rock ribs on the steep faces (snow only in the gullies)
		float steep_w = 1.0 - smoothstep(0.62, 0.82, n.y);
		float bare = steep_w * smoothstep(0.28, 0.52, var2 + steep_w * 0.35 + (trees2 - 0.5) * 0.35);
		// snow lodged on the ledges of the strata
		bare *= 1.0 - step(strata, 0.16) * step(0.3, n.y);
		col = mix(col, ROCK_W, bare);
	}
	// sunlight with marched shadows
	vec3 sd = normalize(sun_dir);
	float sh = 1.0;
	// start on the smooth (bilinear) surface, not the flat triangle under it:
	// no diamond-shaped self-shadows on gentle slopes
	vec3 p = vec3(wpos.x, max(wpos.y, H(wpos.xz)), wpos.z) + n * 6.0;
	float t = 25.0;
	for (int i = 0; i < 26; i++) {
		vec3 q = p + sd * t;
		if (q.y > top_h) break;
		float hq = H(q.xz);
		sh = min(sh, clamp((q.y - hq) / (t * 0.05) + 0.2, 0.0, 1.0));
		if (sh < 0.02) break;
		t *= 1.22;
	}
	float ndl = max(dot(n, sd), 0.0) * sh;
	float band = smoothstep(0.0, 0.07, ndl) * 0.45 + ndl * 0.75;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	// painted palette: warm cream sunlight, blue-lavender shade
	vec3 lit = col * (sky * vec3(0.84, 0.92, 1.14) * 0.52 + sun_col * vec3(1.14, 1.02, 0.86) * band * (1.0 - night));
	lit *= 1.0 - shadow_amount(wpos) * 0.45;
	ALBEDO = fogged(lit, wpos);
}
