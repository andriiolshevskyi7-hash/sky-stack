// PROTOTYPE: mountain terrain from a heightmap. Snow by height and slope,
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

varying vec3 wpos;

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
	vec2 s1 = texture(detail, wpos.xz / 900.0).rg - 0.5;
	vec2 s2 = texture(detail, wpos.xz / 260.0).rg - 0.5;
	n = normalize(n + vec3(s1.x + s2.x * 0.6, 0.0, s1.y + s2.y * 0.6) * 0.9 * smoothstep(fields_h - 60.0, fields_h + 60.0, wpos.y));
	float h = wpos.y;
	float var1 = texture(detail, wpos.xz / 3100.0).b;
	float var2 = texture(detail, wpos.xz / 610.0).b;
	float trees = texture(detail, wpos.xz / 41.0 + vec2(0.37, 0.11)).b;
	float trees2 = texture(detail, wpos.xz / 17.0).b;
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
		vec2 cell = floor(q / vec2(240.0, 170.0));
		vec2 f = fract(q / vec2(240.0, 170.0));
		float r = hash12(cell);
		vec3 fc = r < 0.25 ? vec3(0.55, 0.50, 0.28) : (r < 0.5 ? vec3(0.40, 0.48, 0.24) : (r < 0.75 ? vec3(0.50, 0.40, 0.28) : vec3(0.33, 0.40, 0.21)));
		fc *= 0.9 + 0.2 * hash12(cell + 7.0);
		if (min(min(f.x, 1.0 - f.x) * 240.0, min(f.y, 1.0 - f.y) * 170.0) < 7.0) fc = FOREST;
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
	// sunlight with marched shadows
	vec3 sd = normalize(sun_dir);
	float sh = 1.0;
	vec3 p = wpos + n * 4.0;
	float t = 25.0;
	for (int i = 0; i < 26; i++) {
		vec3 q = p + sd * t;
		if (q.y > 3200.0) break;
		float hq = H(q.xz);
		sh = min(sh, clamp((q.y - hq) / (t * 0.05) + 0.2, 0.0, 1.0));
		if (sh < 0.02) break;
		t *= 1.22;
	}
	float ndl = max(dot(n, sd), 0.0) * sh;
	float band = smoothstep(0.0, 0.07, ndl) * 0.45 + ndl * 0.75;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	vec3 lit = col * (sky * 0.6 + sun_col * band * (1.0 - night));
	lit *= 1.0 - shadow_amount(wpos) * 0.45;
	ALBEDO = fogged(lit, wpos);
}
