// Mountain test, stage 2B: painted textures (rock_cliff, grass_meadow,
// snow_soft) and the snow / rock / grass split, shared by the near mountain
// and the far mountains around it.
//
// Textures are projected from three sides (triplanar). On the side planes the
// image's vertical runs down the wall, so the rock's strokes run downhill; on
// the top plane the image is turned to the downhill direction. Two scales
// (~300 m and ~1200 m a tile) are mixed so the strokes read from afar and
// the tiles do not repeat.

uniform sampler2D tex_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale_near_m = 300.0;
uniform float scale_far_m = 1200.0;
uniform float far_mix = 0.45;
// rock: warm grey-brown; the texture's blue, green and yellow dabs muted
uniform vec3 rock_tint : source_color = vec3(0.57, 0.53, 0.48);
uniform float rock_saturation = 0.3;
uniform float rock_contrast = 1.9;  // the two mixed scales flatten the strokes: give them back
uniform float snow_dim = 0.86;
uniform float grass_tint = 1.0;
// zones, metres in scene height (above the lowest point, x1.2)
uniform float snowline = 2900.0;
uniform float treeline = 1750.0;

float pt_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float pt_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(pt_hash(i), pt_hash(i + vec2(1, 0)), f.x), mix(pt_hash(i + vec2(0, 1)), pt_hash(i + vec2(1, 1)), f.x), f.y);
}

// triplanar sample at one scale; nb = blend normal, dh = downhill (xz)
vec3 tri(sampler2D t, vec3 p, vec3 nb, vec2 dh, float s) {
	vec3 w = pow(abs(nb), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 cx = texture(t, vec2(p.z, -p.y) / s).rgb;
	vec3 cz = texture(t, vec2(p.x, -p.y) / s).rgb;
	vec2 side = vec2(-dh.y, dh.x);
	vec3 cy = texture(t, vec2(dot(p.xz, side), dot(p.xz, dh)) / s).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

vec3 tri2(sampler2D t, vec3 p, vec3 nb, vec2 dh) {
	// the far scale offset so the two tilings never line up
	return mix(tri(t, p, nb, dh, scale_near_m), tri(t, p + vec3(517.0, 0.0, 911.0), nb, dh, scale_far_m), far_mix);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// p: world position (y = height), n: shading normal, zn: normal averaged over
// ~120 m, conc: concavity in metres (> 0 in gullies). Returns the albedo and,
// in `bump`, the rock's stroke luminance for the bump on walls.
vec3 mountain_paint(vec3 p, vec3 n, vec3 zn, float conc, out float bump) {
	vec2 dh = zn.xz;
	dh = length(dh) > 0.02 ? normalize(dh) : vec2(0.0, 1.0);
	vec3 nb = normalize(n + zn);
	vec3 rock = tri2(tex_rock, p, nb, dh);
	float rl = luma(rock);
	bump = rl;
	rock = mix(vec3(rl), rock, rock_saturation) * rock_tint / 0.19;
	rock = max(mix(rock_tint, rock, rock_contrast), vec3(0.0));
	vec3 grass = tri2(tex_grass, p, nb, dh) * grass_tint;
	vec3 snow = tri2(tex_snow, p, nb, dh) * snow_dim;

	float h = p.y;
	float fl = zn.y;  // 1 = level, 0.5 = 60 degrees (averaged over ~120 m)
	float big = pt_noise(p.xz / 650.0) - 0.5;  // only long wavelengths: no spots
	// snow: the upper third; off the steep walls; tongues down the couloirs
	float s = (h - snowline) / 250.0 + (fl - 0.65) * 2.0 + clamp(conc, -10.0, 15.0) / 8.0 + big * 0.3;
	float snow_w = smoothstep(-0.25, 0.25, s);
	snow_w *= smoothstep(0.45, 0.6, fl + max(conc, 0.0) / 25.0);
	float tongue = smoothstep(4.0, 11.0, conc) * smoothstep(snowline - 1100.0, snowline - 300.0, h)
		* smoothstep(0.38, 0.5, fl);
	snow_w = max(snow_w, tongue);
	// grass: low on the gentle ground, in wedges up the hollows between ribs
	float g = (treeline - h) / 260.0 + (fl - 0.80) * 7.0 + clamp(conc, -8.0, 12.0) / 6.0 + big * 0.6;
	float grass_w = smoothstep(-0.25, 0.25, g);
	// painted edges: the strokes decide right at the border
	float edge = (rl - 0.19) / 0.38;  // ~ -0.5 .. 0.5 round the rock's mean (linear 0.19)
	snow_w = smoothstep(0.35, 0.65, snow_w + edge * 0.6);
	grass_w = smoothstep(0.35, 0.65, grass_w - edge * 0.6) * (1.0 - snow_w);
	return mix(mix(rock, grass, grass_w), snow, snow_w);
}
