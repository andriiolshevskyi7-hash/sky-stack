// Mountain test, stage 2A: sharp relief, light, plain colours, haze.
// No textures yet. The mesh is light (512 x 512 over 20 km) and displaced by
// the far height grid; the fine relief (5 m near the mountain) only lives in
// the baked maps: RG = normal x/z, B = ambient occlusion, A = concavity.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D far_nao : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D near_nao : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float height_m = 4000.0;
uniform float size_m = 20000.0;
uniform float near_size_m = 12800.0;
uniform bool colored = true;
uniform int debug_view = 0;  // 1 = baked normal, 2 = AO, 3 = concavity, 4 = near/far

// colours (sRGB)
uniform vec3 snow_col : source_color = vec3(0.93, 0.95, 0.99);
uniform vec3 rock_col : source_color = vec3(0.50, 0.45, 0.41);
uniform vec3 rock_dark : source_color = vec3(0.36, 0.33, 0.31);
uniform vec3 grass_col : source_color = vec3(0.45, 0.62, 0.25);
uniform vec3 grass_low : source_color = vec3(0.26, 0.45, 0.18);
uniform vec3 grey_col : source_color = vec3(0.62, 0.62, 0.62);
uniform float snowline = 2550.0;   // m above the lowest point of the area
uniform float treeline = 1550.0;
uniform float detail_gain = 2.0;  // fine relief (near map) against the far map's broad shape

// haze: further = lighter and bluer; the same colours as the sky's horizon
uniform vec3 haze_near : source_color = vec3(0.56, 0.68, 0.86);
uniform vec3 haze_far : source_color = vec3(0.80, 0.86, 0.95);
uniform float haze_density = 0.00005;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return 0.55 * vnoise(p) + 0.3 * vnoise(p * 2.03) + 0.15 * vnoise(p * 4.1);
}

vec3 unpack_n(vec2 c) {
	vec2 xz = c * 2.0 - 1.0;
	return vec3(xz.x, sqrt(max(1.0 - dot(xz, xz), 0.02)), xz.y);
}

void vertex() {
	float h = texture(hmap, UV).r * height_m;
	VERTEX.y += h;
	vec2 px = 1.0 / vec2(textureSize(hmap, 0));
	float s = size_m * px.x;
	float l = texture(hmap, UV - vec2(px.x, 0.0)).r;
	float r = texture(hmap, UV + vec2(px.x, 0.0)).r;
	float u = texture(hmap, UV - vec2(0.0, px.y)).r;
	float d = texture(hmap, UV + vec2(0.0, px.y)).r;
	NORMAL = normalize(vec3((l - r) * height_m, 2.0 * s, (u - d) * height_m));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 fuv = wpos.xz / size_m + 0.5;
	vec2 nuv = wpos.xz / near_size_m + 0.5;
	vec4 mf = texture(far_nao, fuv);
	vec4 m = mf;
	float in_near = 1.0 - smoothstep(0.44, 0.49, max(abs(nuv.x - 0.5), abs(nuv.y - 0.5)));
	if (in_near > 0.0) {
		m = mix(m, texture(near_nao, nuv), in_near);
	}
	vec3 nf = unpack_n(mf.rg);
	vec3 n = normalize(nf + (unpack_n(m.rg) - nf) * mix(1.0, detail_gain, in_near));
	float ao = m.b;
	float conc = m.a * 2.0 - 1.0;  // > 0 gullies, < 0 ridges
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	vec3 col = grey_col;
	if (colored) {
		float h = wpos.y;
		float flatness = n.y;  // 1 = flat, 0 = vertical
		float nz = fbm(wpos.xz / 180.0) - 0.5;
		float nz2 = fbm(wpos.xz / 45.0 + 17.0) - 0.5;
		// rock where steep; grass on the gentler slopes below the treeline
		float rock = smoothstep(0.74, 0.6, flatness + nz2 * 0.12);
		float grass = smoothstep(treeline + 220.0, treeline - 220.0, h + nz * 500.0) * (1.0 - rock);
		vec3 rc = mix(rock_dark, rock_col, clamp(0.5 + nz * 1.6 + conc * 0.6, 0.0, 1.0));
		vec3 gc = mix(grass_low, grass_col, smoothstep(300.0, treeline, h + nz * 300.0));
		col = mix(rc, gc, grass);
		// snow: above the snowline, more on flat ground and down the
		// gullies, none on the steepest walls; the edge broken by noise
		float nzl = fbm(wpos.xz / 1100.0 + 5.0) - 0.5;
		float snow_s = (h - snowline) / 260.0 + (flatness - 0.55) * 2.5 + conc * 2.5 + nzl * 1.6 + nz2 * 0.3;
		float snow = smoothstep(-0.25, 0.25, snow_s);
		snow *= smoothstep(0.28, 0.42, flatness + max(conc, 0.0) * 0.8 + nz2 * 0.1);
		col = mix(col, snow_col, snow);
	}
	if (debug_view == 1) { col = n * 0.5 + 0.5; }
	if (debug_view == 2) { col = vec3(ao); }
	if (debug_view == 3) { col = vec3(m.a); }
	if (debug_view == 4) { col = vec3(in_near, 0.0, 1.0 - in_near); }
	ALBEDO = col;
	ROUGHNESS = 1.0;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;

	// aerial perspective; the edge of the 20 km square melts into it
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float t = 1.0 - exp(-dist * haze_density);
	vec3 hc = mix(haze_near, haze_far, smoothstep(2000.0, 18000.0, dist));
	float edge = smoothstep(0.40, 0.49, max(abs(fuv.x - 0.5), abs(fuv.y - 0.5)));
	FOG = vec4(mix(hc, haze_far, edge), max(t, edge));
}
