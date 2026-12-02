// Winter mountain terrain (MountainWorld) from a heightmap: deep snow,
// dark conifer woods (big masses in the valley, thinning up the slopes),
// bare rock ribs on the steep faces with snow on the ledges, the valley
// road and the front trenches; lit by the sun in soft bands with shadows
// marched across the heightmap, sky fill, cloud shadows, haze.
//
// Rendered at a low pixel resolution, so everything small is band-limited
// by the size of one screen pixel on the ground (`px`): edges are
// antialiased over a pixel, and a detail fades into its average tone before
// it gets smaller than a couple of pixels - nothing flickers as the camera
// moves.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float size = 24000.0;
uniform float hn = 1024.0; // heightmap texels per side
uniform float snowline = 950.0;
uniform float fields_h = 300.0;
uniform float k = 1.3; // scale of the ground detail
uniform float top_h = 4600.0; // highest peak: shadow rays stop above it
uniform bool winter = true; // (the only style this world has)
uniform float treeline = 2300.0;

varying vec3 wpos;

const vec3 CONIFER = vec3(0.065, 0.12, 0.125);

float H(vec2 xz) {
	return texture(hmap, xz / size + 0.5).r;
}

// coverage of a shape `d` units inside its edge, antialiased over one pixel
float cover(float d, float px) {
	return clamp(d / px + 0.5, 0.0, 1.0);
}

// smooth value noise 0..1
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Conifer cover 0..1 at a point: two octaves of value noise (no texture,
// so no repeating grid) cut at `thr` (0.5 = half the ground under trees,
// lower = denser), the cut antialiased over a pixel. Once the speckles get
// smaller than a few pixels the pattern fades into its expected coverage
// (measured: a logistic in thr), so a wood far away is an even tone.
float tree_cov(vec2 xz, float thr, float px) {
	float kf = 1.0 - smoothstep(2.0, 4.5, px); // the fine octave still shows
	vec2 r2 = mat2(vec2(0.45, -0.89), vec2(0.89, 0.45)) * xz;
	float v = 0.62 * vnoise(xz / 9.0) + 0.38 * mix(0.5, vnoise(r2 / 3.6 + 40.0), kf);
	float w = fwidth(v) * 0.75 + 0.01;
	float sharp = smoothstep(thr - w, thr + w, v);
	float avg = 1.0 / (1.0 + exp((thr - 0.5) / 0.095));
	return mix(avg, sharp, 1.0 - smoothstep(6.0, 14.0, px));
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y = H(w.xz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// one screen pixel on the ground (world units): the size of its
	// footprint (grazing views stretch it one way only)
	float px = max(sqrt(length(dFdx(wpos.xz)) * length(dFdy(wpos.xz))), 0.05);
	float h = wpos.y;
	float e = size / hn;
	float hl = H(wpos.xz - vec2(e, 0.0));
	float hr = H(wpos.xz + vec2(e, 0.0));
	float hd = H(wpos.xz - vec2(0.0, e));
	float hu = H(wpos.xz + vec2(0.0, e));
	vec3 n0 = normalize(vec3(hl - hr, 2.0 * e, hd - hu));
	vec3 n = n0;
	// curvature over a wider stencil: > 0 in gullies and hollows (snow
	// collects), < 0 on ridges and buttresses (the wind scours them)
	float e2 = e * 2.5;
	float curv = (H(wpos.xz + vec2(e2, 0.0)) + H(wpos.xz - vec2(e2, 0.0)) + H(wpos.xz + vec2(0.0, e2)) + H(wpos.xz - vec2(0.0, e2)) - 4.0 * H(wpos.xz)) / (e2 * 4.0);
	// rocky relief: broad bumps everywhere above the valley floor, finer
	// ones only while they are several pixels big
	float relief = smoothstep(fields_h - 60.0, fields_h + 60.0, h);
	vec2 s1 = texture(detail, wpos.xz / (900.0 * k)).rg - 0.5;
	vec2 s2 = texture(detail, wpos.xz / (260.0 * k)).rg - 0.5;
	float k2 = 1.0 - smoothstep(40.0, 90.0, px);
	n = normalize(n + vec3(s1.x + s2.x * 0.6 * k2, 0.0, s1.y + s2.y * 0.6 * k2) * 0.9 * relief);
	float steep0 = 1.0 - smoothstep(0.5, 0.8, n.y);
	vec2 tp = abs(n.x) > abs(n.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	tp = mix(wpos.xz, tp, step(0.5, steep0));
	float k3 = 1.0 - smoothstep(7.0, 16.0, px);
	float k4 = 1.0 - smoothstep(2.5, 5.5, px);
	if (k3 > 0.0) {
		vec2 s3 = texture(detail, tp / 58.0).rg - 0.5;
		vec2 s4 = texture(detail, tp / 19.0).rg - 0.5;
		n = normalize(n + (vec3(s3.x, s3.y * 0.4, s3.y) * 0.9 * k3 + vec3(s4.x, s4.y * 0.4, s4.y) * 0.5 * k4) * (0.35 + steep0 * 0.7));
	}
	float var1 = texture(detail, wpos.xz / (3100.0 * k)).b;
	float var2 = texture(detail, wpos.xz / (610.0 * k)).b;
	float grain = mix(0.5, texture(detail, wpos.xz / (17.0 * k)).b, k4);
	vec3 SNOW_W = mix(vec3(0.82, 0.85, 0.91), vec3(0.88, 0.9, 0.95), grain);
	vec3 ROCK_W = mix(vec3(0.14, 0.15, 0.18), vec3(0.24, 0.245, 0.26), var2); // cool dark granite
	// rock strata: bands 36 units apart, faded out once a band is under ~3 px
	float py = max(fwidth(wpos.y), 0.05);
	float strata_k = 1.0 - smoothstep(6.0, 12.0, py);
	float strata = fract(wpos.y / 36.0 + texture(detail, tp / 340.0).b * 0.9);
	ROCK_W *= mix(0.97, 0.9 + 0.14 * smoothstep(0.3, 0.7, strata), strata_k);
	vec3 col = SNOW_W;

	if (h < fields_h) {
		// valley floor. Coordinates along / across the valley (as
		// MountainWorld.valley_point / river_c)
		vec2 AX = vec2(-0.5667, -0.8239);
		float va = dot(wpos.xz, AX);
		float vc = -wpos.x * AX.y + wpos.z * AX.x;
		float dc = vc - (1500.0 * sin(va / 3400.0) + 600.0 * sin(va / 1150.0 + 1.0));
		float d_road = abs(dc - 380.0);
		// snowed-over fields
		vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wpos.xz;
		vec2 fsz = vec2(240.0, 170.0) * k;
		vec2 cell = floor(q / fsz);
		col *= 0.975 + 0.04 * hash12(cell);
		// woods: big masses with ragged edges, never on the road or the
		// river banks
		float clump = vnoise(wpos.xz / 900.0) * 0.55 + vnoise(wpos.xz / 2300.0 + 17.0) * 0.45 + vnoise(wpos.xz / 170.0) * 0.16;
		clump -= 0.3 * (1.0 - smoothstep(40.0, 140.0, d_road)) + 0.4 * (1.0 - smoothstep(250.0, 420.0, abs(dc)));
		float wood = smoothstep(0.58, 0.74, clump);
		float thr = mix(0.77, 0.47, wood);
		float tc = tree_cov(wpos.xz, thr, px);
		// crowns: dark needles, a lighter top where the fine texture is high
		vec3 crown = CONIFER * mix(1.0, 1.35, smoothstep(0.55, 0.75, grain) * (1.0 - smoothstep(4.0, 9.0, px)));
		col = mix(col, crown, tc);
		// zigzag fire trenches in front of each side's pillboxes
		for (int side = -1; side <= 1; side += 2) {
			float zig = abs(fract(vc / 84.0) - 0.5) * 2.0 * 20.0 + 14.0 * sin(vc / 260.0 + float(side));
			float zig1 = abs(fract((vc + 1.0) / 84.0) - 0.5) * 2.0 * 20.0 + 14.0 * sin((vc + 1.0) / 260.0 + float(side));
			float dt = abs(va - float(side) * 1100.0 - zig) / sqrt(1.0 + (zig1 - zig) * (zig1 - zig));
			float on = step(260.0, abs(dc)) * step(abs(dc), 1500.0);
			col = mix(col, vec3(0.62, 0.62, 0.64), cover(7.0 - dt, px) * on * 0.7); // spoil
			col = mix(col, vec3(0.2, 0.19, 0.19), cover(3.2 - dt, px) * on);
		}
		// the valley road: packed, dirty snow, two ruts while they show
		if (abs(va) < 9000.0) {
			vec3 rd = vec3(0.6, 0.58, 0.58) * (0.97 + 0.03 * grain);
			float rut = cover(1.1 - abs(d_road - 3.8), px) * (1.0 - smoothstep(1.5, 3.0, px));
			rd *= 1.0 - 0.28 * rut;
			col = mix(col, rd, cover(11.0 - d_road, px));
		}
	} else {
		// slopes. Snow lies where the ground is gentle enough to hold it
		// (up to ~35 deg), slides off the steep faces, fills gullies and
		// hollows, is blown off the ridges; on steep ground it runs in
		// streaks down the fall line between ribs of bare rock.
		float slope_y = n0.y;
		vec2 down = normalize(n0.xz + vec2(1e-5));
		vec2 across = vec2(-down.y, down.x);
		float fu = dot(wpos.xz, across);
		float fv = dot(wpos.xz, down);
		// streaks: narrow across the slope, long down it; the fine set only
		// while it is a few pixels wide
		float ks = 1.0 - smoothstep(10.0, 22.0, px);
		float kf = 1.0 - smoothstep(4.0, 9.0, px);
		float streak = mix(0.5, vnoise(vec2(fu / 38.0, fv / 260.0)), ks) * 0.65
			+ mix(0.5, vnoise(vec2(fu / 13.0, fv / 90.0) + 31.0), kf) * 0.35;
		float patches = vnoise(wpos.xz / 700.0) * 0.6 + vnoise(wpos.xz / 2100.0 + 9.0) * 0.4;
		float hold = slope_y
			+ clamp(curv * 0.9, -0.16, 0.2)
			+ (streak - 0.5) * 0.34 * (1.0 - smoothstep(0.86, 0.95, slope_y))
			+ (patches - 0.5) * 0.12
			+ 0.1 * smoothstep(1600.0, 3200.0, h); // snow plastered on the high faces
		float snow = smoothstep(0.57, 0.65, hold);
		// couloirs: thin lines of snow running down the steep rock faces
		float coul = vnoise(vec2(fu / 24.0, fv / 320.0) + 57.0);
		snow = max(snow, 0.9 * smoothstep(0.64, 0.7, coul) * smoothstep(0.28, 0.44, slope_y) * ks);
		// a dusting on the rock between the streaks
		snow = max(snow, 0.22 * smoothstep(0.42, 0.57, hold) * kf);
		float rock_tone = 0.85 + 0.3 * vnoise(vec2(fu / 60.0, fv / 140.0) + 7.0);
		vec3 rock = ROCK_W * rock_tone;
		col = mix(rock, SNOW_W, snow);
		// conifers low down where the snow lies, thinning to the treeline
		float dens = smoothstep(0.3, 0.62, var1 * 0.55 + var2 * 0.6) * (1.0 - smoothstep(treeline - 350.0, treeline + 150.0, h));
		dens = max(dens, 0.8 * (1.0 - smoothstep(600.0, 1700.0, h)) * smoothstep(0.22, 0.48, var2 + var1 * 0.4));
		dens *= smoothstep(0.62, 0.8, slope_y);
		float tc = tree_cov(wpos.xz, 0.79 - dens * 0.36, px);
		col = mix(col, mix(CONIFER, SNOW_W, 0.12 * step(0.6, grain)), tc * dens);
		// snow is smooth: the rocky relief only shows on the rock
		n = normalize(mix(n0, n, 1.0 - snow * 0.85));
	}
	if (h < fields_h) n = normalize(mix(n0, n, 0.25));

	// sunlight with marched shadows
	vec3 sd = normalize(sun_dir);
	float sh = 1.0;
	// start on the smooth (bilinear) surface, not the flat triangle under it:
	// no diamond-shaped self-shadows on gentle slopes
	vec3 p = vec3(wpos.x, max(wpos.y, H(wpos.xz)), wpos.z) + n0 * 6.0;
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
