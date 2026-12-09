// Winter mountain terrain (MountainWorld) from a heightmap: deep snow,
// bare rock ribs on the steep faces with snow on the ledges and in the
// gullies, the valley road and the front trenches; lit by the sun in soft bands with shadows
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
// The Valdmark map: rings of detail (odd vertices on a ring's outer edge
// take their neighbours' average, see MountainWorld._build_rings) and a
// feature map instead of the old valley formula (no valley road or trenches)
uniform bool rings = false;
uniform bool has_feat = false;
uniform sampler2D feat : filter_linear, repeat_disable;

// The pixel-art style (PROMPT_MAP_STYLE, being tried out on the main base's
// valley first, `style_rect` x0, z0, x1, z1, faded over `style_fade`):
// a limited palette from the zone concepts, light in hard steps, stone
// faces (Voronoi facets with their own tilt and dark joints), snow lying on
// whatever faces up, the fir woods' floor from the density map (the trees
// themselves are FirForest's).
uniform bool style2 = false;
uniform vec4 style_rect = vec4(0.0);
uniform float style_fade = 600.0;
uniform sampler2D trees_tex : filter_linear, repeat_disable;
// FirForest draws the firs closer than this (a little inside FirForest.NEAR,
// whose tiles count from their nearest corner)
// (and only in forest_rect: x0, z0, x1, z1)
const float FOREST_NEAR = 1400.0;
uniform vec4 forest_rect = vec4(0.0);

#include "res://shaders/pixel_palette.gdshaderinc"

varying vec3 wpos;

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

// Streaks running straight down a slope: value noise in (across the face,
// height), narrow across and long down. A face looking along x spans z and
// one looking along z spans x; both are blended by the face's direction, so
// nothing swirls where the slope turns. Each octave fades into its average
// once a cell gets near a pixel across (measured on the coordinate itself,
// so steep faces seen edge-on fade too).
float streak1(float u, float y, vec2 per, float off) {
	vec2 q = vec2(u, y) / per;
	vec2 fw = fwidth(q);
	float kb = 1.0 - smoothstep(0.18, 0.4, max(fw.x, fw.y));
	return kb > 0.0 ? mix(0.5, vnoise(q + off), kb) : 0.5;
}

float streaks(vec2 xz, float y, float wx, float wz, vec2 per, float off) {
	float s = 0.0;
	if (wx > 0.02) s += wx * streak1(xz.y, y, per, off);
	if (wz > 0.02) s += wz * streak1(xz.x, y, per, off + 13.0);
	return s + 0.5 * (1.0 - step(0.02, wx) * wx - step(0.02, wz) * wz);
}

// The Valdmark plains: snowed-over fields in a patchwork (each a slightly
// different white, fences between them), wind drifts, conifer woods in
// clumps, reeds and willow scrub along the river. Every detail fades into
// its average tone before it gets near a pixel, so nothing shimmers.
vec3 plains(vec3 col, vec2 xz, float h, float px, vec3 n0) {
	float rd = texture(feat, xz / size + 0.5).r * 2550.0;
	// fields: a grid that turns slowly across the land
	float ang = vnoise(xz / 9000.0) * 3.0;
	vec2 fq = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * xz;
	vec2 fsz = vec2(260.0, 170.0);
	vec2 fc = floor(fq / fsz);
	float tone = hash12(fc + 7.0);
	float farm = smoothstep(0.35, 0.55, vnoise(xz / 5200.0 + 3.0)) * smoothstep(250.0, 500.0, rd);
	col *= 1.0 - farm * (0.035 * tone + 0.015 * step(0.8, tone));
	vec2 fe = abs(fract(fq / fsz) - 0.5) * fsz; // distance to the field's centre lines
	float edge = min(fsz.x * 0.5 - fe.x, fsz.y * 0.5 - fe.y); // to its edge
	float fence = cover(1.0 - edge, px) * (1.0 - smoothstep(3.0, 7.0, px)) + (1.0 - smoothstep(1.6, 4.0, edge)) * 0.25 * smoothstep(3.0, 7.0, px) * (1.0 - smoothstep(30.0, 60.0, px));
	col = mix(col, vec3(0.66, 0.66, 0.7), fence * farm * 0.7 * step(0.45, hash12(fc + 3.0)));
	// wind drifts and sastrugi
	col *= 0.965 + 0.05 * vnoise(xz / 340.0 + 1.7) + 0.02 * vnoise(xz / 61.0) * (1.0 - smoothstep(4.0, 10.0, px));
	// woods: clumps of dark firs, thinning at their edges, never on the
	// fields, the river banks or steep ground
	float wd = vnoise(xz / 2600.0 + 11.0) * 0.65 + vnoise(xz / 650.0 - 4.0) * 0.35;
	float wood = smoothstep(0.54, 0.64, wd) * (1.0 - farm * 0.8) * smoothstep(260.0, 420.0, rd) * smoothstep(0.75, 0.9, n0.y);
	if (wood > 0.0) {
		// a dark canopy (gaps where the wood thins), snow on single crowns
		vec3 fir = vec3(0.21, 0.27, 0.26);
		float gaps = vnoise(xz / 23.0) * 0.5 + vnoise(xz / 7.0) * 0.5 * (1.0 - smoothstep(2.0, 5.0, px));
		float canopy = smoothstep(0.0, 0.25, wood - (gaps - 0.5) * 0.5 - 0.1);
		vec3 c = mix(col, fir, canopy * 0.85);
		float tk = 1.0 - smoothstep(3.0, 7.0, px);
		if (tk > 0.0) {
			vec2 tc = floor(xz / 7.0);
			vec2 to = fract(xz / 7.0) - 0.5 - (vec2(hash12(tc + 1.0), hash12(tc + 2.0)) - 0.5) * 0.4;
			float crown = step(0.55, hash12(tc)) * cover(1.6 - length(to - vec2(0.08, -0.08)) * 7.0, px);
			c = mix(c, vec3(0.78, 0.8, 0.86), crown * canopy * tk * 0.8);
		}
		col = c;
	}
	// reeds and willow scrub along the river banks
	float scrub = (1.0 - smoothstep(200.0, 480.0, rd)) * mix(0.6, step(0.45, vnoise(xz / 40.0)), 1.0 - smoothstep(5.0, 12.0, px));
	col = mix(col, vec3(0.4, 0.38, 0.38), scrub * 0.55);
	return col * vec3(0.86, 0.87, 0.9);
}

// Voronoi cells: xy = the cell's id, z = distance to its point, w = how far
// inside the cell (to the nearest other cell, roughly), in cell units
vec4 vor(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = i;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash12(i + g), hash12(i + g + 17.3)) * 0.8 + 0.1;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = i + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec4(id, sqrt(d1), (sqrt(d2) - sqrt(d1)) * 0.5);
}

float style_w(vec2 xz) {
	vec2 d = max(style_rect.xy - xz, xz - style_rect.zw);
	return 1.0 - smoothstep(0.0, style_fade, max(d.x, d.y));
}

// The pixel-art ground: returns the lit, hazed colour.
vec3 style2_col(vec3 w, float px, float pxg) {
	float h = w.y;
	float e = max(size / hn, pxg * 0.75);
	vec3 n0 = normalize(vec3(H(w.xz - vec2(e, 0.0)) - H(w.xz + vec2(e, 0.0)), 2.0 * e, H(w.xz - vec2(0.0, e)) - H(w.xz + vec2(0.0, e))));
	float e2 = max(size / hn * 2.5, pxg * 1.5);
	float curv = (H(w.xz + vec2(e2, 0.0)) + H(w.xz - vec2(e2, 0.0)) + H(w.xz + vec2(0.0, e2)) + H(w.xz - vec2(0.0, e2)) - 4.0 * H(w.xz)) / (e2 * 4.0);
	// stone faces: big blocks, then smaller ones while they are several
	// pixels across; on steep ground in (across the face, height)
	float steep = 1.0 - smoothstep(0.55, 0.8, n0.y);
	vec2 tp = abs(n0.x) > abs(n0.z) ? vec2(w.z, w.y) : vec2(w.x, w.y);
	tp = steep > 0.5 ? tp : w.xz;
	vec3 nf = n0;
	float joint = 0.0;
	float tone = 0.5;
	float ledge = 0.0;
	const float C1 = 140.0;
	const float C2 = 42.0;
	float k1 = smoothstep(3.0, 6.0, C1 / px);
	float k2 = smoothstep(4.0, 8.0, C2 / px);
	if (k1 > 0.0) {
		vec4 v = vor(tp / C1 * vec2(1.0, 1.6));
		vec3 t = vec3(hash12(v.xy), hash12(v.xy + 5.1), hash12(v.xy + 9.7)) - 0.5;
		ledge = step(0.62, hash12(v.xy + 2.3));
		nf = normalize(mix(n0 + t * 0.7 * k1, vec3(0.0, 1.0, 0.0), ledge * 0.55 * k1 * steep));
		tone = hash12(v.xy + 7.7);
		joint = max(joint, cover(1.3 - v.w * C1, px) * step(6.0, C1 / px));
		if (k2 > 0.0) {
			vec4 v2 = vor(tp / C2 * vec2(1.0, 1.4) + 31.0);
			vec3 t2 = vec3(hash12(v2.xy), hash12(v2.xy + 5.1), hash12(v2.xy + 9.7)) - 0.5;
			nf = normalize(nf + t2 * 0.45 * k2);
			tone = mix(tone, hash12(v2.xy + 7.7), 0.5 * k2);
			joint = max(joint, cover(1.1 - v2.w * C2, px) * step(9.0, C2 / px) * 0.85);
		}
	}
	// snow lies on whatever faces up enough; a hollow holds it, a ridge
	// is blown bare; the low gentle ground is all snow
	float hold = nf.y + clamp(curv * 0.8, -0.12, 0.15) + 0.06 * smoothstep(1800.0, 3200.0, h);
	float snow = step(0.74, hold);
	snow = max(snow, step(0.9, n0.y));
	// light: the sun in three hard steps (no sun under a grey sky), shadows
	// marched over the heightmap (hard edged)
	vec3 sd = normalize(sun_dir);
	float sh = 1.0;
	vec3 p = vec3(w.x, max(w.y, H(w.xz)), w.z) + n0 * 6.0;
	float t = 25.0;
	for (int i = 0; i < 24; i++) {
		vec3 q = p + sd * t;
		if (q.y > top_h) break;
		if (q.y < H(q.xz)) {
			sh = 0.0;
			break;
		}
		t *= 1.24;
	}
	float sun_k = sun_strength();
	vec3 sun_t = sun_tint();
	vec3 ns = normalize(mix(n0, nf, 0.45));
	float bs = steps3(max(dot(ns, sd), 0.0) * sh * sun_k);
	float br = steps3(max(dot(nf, sd), 0.0) * sh * sun_k + (tone - 0.5) * 0.25);
	vec3 rock = ramp(br, RK_S, RK_M, RK_L, sun_t);
	rock = mix(rock, RK_J, joint);
	vec3 sn = ramp(bs, SN_S, SN_M, SN_L, sun_t);
	vec3 col = mix(rock, sn, snow);
	// the woods (the density map): near, where FirForest's firs stand, their
	// floor a step darker, crisp edged; farther a dark mass of crowns in
	// clumps, some catching the sun, snow on single tops; once the clumps
	// get near a pixel, their average tone
	float dens = texture(trees_tex, w.xz / size + 0.5).r;
	float dcam = length(w - cam_pos);
	float wn = step(0.3, dens + (vnoise(w.xz / 170.0) - 0.5) * 0.14) * snow;
	vec2 fo = max(forest_rect.xy - w.xz, w.xz - forest_rect.zw);
	float far = max(step(FOREST_NEAR, dcam), step(0.0, max(fo.x, fo.y)));
	col = mix(col, bs > 1.5 ? SN_M * mix(vec3(1.0), sun_t, 0.4) : SN_S, wn * (1.0 - far) * step(0.5, bs));
	if (far > 0.0 && dens > 0.02) {
		// crowns in cells of 22 m, clumps of 64 m once those get under a
		// few pixels, at last one crisp-edged mass; snow shows through the
		// gaps (thin woods break up)
		vec3 fc = bs > 1.5 ? FR_M * mix(vec3(1.0), sun_t, 0.5) : FR_S;
		float cc = 22.0 / px > 2.5 ? 22.0 : 64.0;
		float on;
		if (cc / px > 2.5) {
			vec4 v = vor(w.xz / cc + (cc > 30.0 ? 17.0 : 0.0));
			on = step(hash12(v.xy + 3.1), dens * 1.3 - 0.1);
			fc = mix(fc, SN_S, step(v.z, 0.2) * step(0.93, hash12(v.xy + 8.3)) * step(cc, 30.0));
		} else {
			on = step(0.42, dens + (vnoise(w.xz / 170.0) - 0.5) * 0.14);
			fc = mix(fc, mix(SN_S, FR_S, 0.6), 0.3);
		}
		col = mix(col, fc, on * snow);
	}
	// a darker edge where the ground turns away from the eye (ridge lines
	// against what lies behind them)
	vec3 vd = normalize(cam_pos - w);
	col *= mix(0.7, 1.0, smoothstep(0.05, 0.14, dot(n0, vd)));
	// the time of day: everything in the ambient light (dusk warm, night blue)
	col = day_tint(col);
	col *= 1.0 - shadow_amount(w) * 0.4;
	return fogged_q(col, w, FOG_STEPS);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y = H(w.xz);
	if (rings) {
		float sp = UV.x;
		if (COLOR.r > 0.5) VERTEX.y = 0.5 * (H(w.xz - vec2(sp, 0.0)) + H(w.xz + vec2(sp, 0.0)));
		else if (COLOR.g > 0.5) VERTEX.y = 0.5 * (H(w.xz - vec2(0.0, sp)) + H(w.xz + vec2(0.0, sp)));
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// one screen pixel on the surface (world units): the size of its
	// footprint in 3D, so steep faces seen edge-on count their real size
	float px = max(sqrt(length(dFdx(wpos)) * length(dFdy(wpos))), 0.05);
	float pxg = max(sqrt(length(dFdx(wpos.xz)) * length(dFdy(wpos.xz))), 0.05);
	float w2 = style2 ? style_w(wpos.xz) : 0.0;
	vec3 c2 = w2 > 0.0 ? style2_col(wpos, px, pxg) : vec3(0.0);
	ALBEDO = c2;
	if (w2 < 0.999) {
	float h = wpos.y;
	// slope from the heightmap, over at least a pixel: far away the
	// normal (and the snow it decides) is the average over the pixel, not
	// one texel picked at random each frame
	float e = max(size / hn, pxg * 0.75);
	float hl = H(wpos.xz - vec2(e, 0.0));
	float hr = H(wpos.xz + vec2(e, 0.0));
	float hd = H(wpos.xz - vec2(0.0, e));
	float hu = H(wpos.xz + vec2(0.0, e));
	vec3 n0 = normalize(vec3(hl - hr, 2.0 * e, hd - hu));
	vec3 n = n0;
	// curvature over a wider stencil: > 0 in gullies and hollows (snow
	// collects), < 0 on ridges and buttresses (the wind scours them)
	float e2 = max(size / hn * 2.5, pxg * 1.5);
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
	SNOW_W *= 0.97 + 0.05 * var1; // broad wind-packed / fresh drifts
	vec3 ROCK_W = mix(vec3(0.14, 0.15, 0.18), vec3(0.24, 0.245, 0.26), var2); // cool dark granite
	// rock strata on the cliffs only (on gentler rock they would draw
	// contour lines): bands 36 units apart, faded out under ~3 px
	float py = max(fwidth(wpos.y), 0.05);
	float strata_k = (1.0 - smoothstep(6.0, 12.0, py)) * steep0;
	float strata = fract(wpos.y / 36.0 + texture(detail, tp / 340.0).b * 0.9);
	ROCK_W *= mix(0.97, 0.9 + 0.14 * smoothstep(0.3, 0.7, strata), strata_k);
	vec3 col = SNOW_W;

	if (h < fields_h && has_feat) {
		col = plains(col, wpos.xz, h, px, n0);
	} else if (h < fields_h) {
		// valley floor. Coordinates along / across the valley (as
		// MountainWorld.valley_point / river_c)
		vec2 AX = vec2(-0.5667, -0.8239);
		float va = dot(wpos.xz, AX);
		float vc = -wpos.x * AX.y + wpos.z * AX.x;
		float dc = vc - (1500.0 * sin(va / 3400.0) + 600.0 * sin(va / 1150.0 + 1.0));
		float d_road = abs(dc - 380.0);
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
		float wx = n0.x * n0.x;
		float wz = n0.z * n0.z;
		float ws = wx + wz + 1e-4;
		wx /= ws;
		wz /= ws;
		float streak = streaks(wpos.xz, h, wx, wz, vec2(38.0, 260.0), 0.0) * 0.65
			+ streaks(wpos.xz, h, wx, wz, vec2(13.0, 90.0), 31.0) * 0.35;
		float patches = vnoise(wpos.xz / 700.0) * 0.6 + vnoise(wpos.xz / 2100.0 + 9.0) * 0.4;
		float hold = slope_y
			+ clamp(curv * 0.9, -0.16, 0.2)
			+ (streak - 0.5) * 0.34 * (1.0 - smoothstep(0.86, 0.95, slope_y))
			+ (patches - 0.5) * 0.12
			+ 0.1 * smoothstep(1600.0, 3200.0, h); // snow plastered on the high faces
		// the snow line antialiased over a pixel
		float hw = max(fwidth(hold) * 0.6, 0.04);
		float snow = smoothstep(0.61 - hw, 0.61 + hw, hold);
		// couloirs: thin lines of snow running down the steep rock faces
		float coul = streaks(wpos.xz, h, wx, wz, vec2(24.0, 320.0), 57.0);
		float cw = max(fwidth(coul) * 0.6, 0.03);
		snow = max(snow, 0.9 * smoothstep(0.67 - cw, 0.67 + cw, coul) * smoothstep(0.28, 0.44, slope_y));
		float rock_tone = 0.85 + 0.3 * streaks(wpos.xz, h, wx, wz, vec2(60.0, 140.0), 7.0);
		vec3 rock = ROCK_W * rock_tone;
		col = mix(rock, SNOW_W, snow);
		if (has_feat && h < 900.0) {
			// low gentle slopes and valley floors: fields and woods as on the plains
			float low = smoothstep(0.86, 0.95, slope_y) * (1.0 - smoothstep(550.0, 900.0, h)) * snow;
			if (low > 0.0) col = mix(col, plains(col, wpos.xz, h, px, n0), low);
		}
		// snow is smooth: the rocky relief only shows on the rock
		n = normalize(mix(n0, n, 1.0 - snow * 0.85));
	}
	if (h < fields_h) n = normalize(mix(n0, n, has_feat ? 0.5 : 0.25));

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
	ALBEDO = mix(fogged(lit, wpos), c2, w2);
	}
}
