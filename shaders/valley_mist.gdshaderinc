// The Valdmark detail (MountainWorld.VALDMARK_DETAIL) and the low haze in
// its valleys. Shared by the terrain, the firs and the rock blocks.
//
// The detail: over the 64 km battle area (`det_rect` x0, z0, size, texels a
// side; 7.8 m a texel) the height's residual against the coarse map (r8:
// metres + 128), faded out with the distance from the eye over
// det_near .. det_far: the far rings show the coarse map alone, which over
// the battle area holds the detail's 4 x 4 means (smoothed, no ripple).
//
// The haze: in every weather but a clear mission's (`valley_mist` 0..1) the
// ground below its surroundings' mean height (the coarse map's mipmap, ~1 km
// blocks) fades into a pale haze, more so farther from the eye.
uniform bool has_det = false;
uniform sampler2D det_tex : filter_linear, repeat_disable;
uniform vec4 det_rect = vec4(-32000.0, -32000.0, 64000.0, 8192.0);
uniform float det_near = 3500.0;
uniform float det_far = 6000.0;
// the coarse map again, with mipmaps (its size: `hmean_size`)
uniform sampler2D hmean : filter_linear_mipmap, repeat_disable;
uniform float hmean_size = 80000.0;
uniform float valley_mist = 0.0;

vec2 det_uv(vec2 xz) {
	return (xz - det_rect.xy) / det_rect.z;
}

bool in_det(vec2 u) {
	return has_det && u.x > 0.0 && u.y > 0.0 && u.x < 1.0 && u.y < 1.0;
}

// the detail's weight at a point: 1 near the eye, 0 past det_far
float det_w(vec2 xz) {
	return 1.0 - smoothstep(det_near, det_far, length(xz - cam_pos.xz));
}

// the residual (metres) at a point, faded with the distance
float det_res(vec2 xz) {
	vec2 u = det_uv(xz);
	if (!in_det(u)) return 0.0;
	float dk = det_w(xz);
	if (dk <= 0.0) return 0.0;
	return (textureLod(det_tex, u, 0.0).r * 255.0 - 128.0) * dk;
}

vec3 mist(vec3 col, vec3 w) {
	if (valley_mist <= 0.0 || fog_far <= 0.0) return col;
	// (the mean over ~2 km: over ~1 km the gorge walls rose through its
	// bilinear steps and the haze stood on them in pale columns)
	float havg = textureLod(hmean, w.xz / hmean_size + 0.5, 6.0).r;
	float m = 1.0 - smoothstep(-420.0, -100.0, w.y - havg);
	float d = length(w - cam_pos);
	m *= 0.3 + 0.7 * smoothstep(400.0, 6000.0, d);
	vec3 mc = mix(mix(fog_low, fog_color, 0.6), vec3(0.86, 0.87, 0.95) * mix(vec3(1.0), ambient, 0.7), 0.5);
	mc = mix(mc, mc * vec3(0.55, 0.6, 0.95), night);
	// Separate receding ridges and pool mist in the sheltered valleys.
	// Keep the sea, central plain and foreground clear of this extra veil.
	float alpine = smoothstep(12800.0, 18000.0, abs(w.z)) * smoothstep(280.0, 760.0, havg);
	float layer = 0.42 * smoothstep(1200.0, 9500.0, d);
	float pool = 0.28 * m * smoothstep(650.0, 3000.0, d);
	// (summer: clear mountain air - the milky veil over the lower slopes
	// thinned, the far ridges still layered by the aerial haze)
	float clear_air = 1.0 - 0.85 * clear_day();
	float veil = (m * 0.22 + alpine * (layer + pool) * clamp(haze_k * 1.8, 0.0, 1.0)) * clear_air;
	// Wind breaks up two layers below the local ridge line. Use the
	// existing cloud field, skipping the texture lookup on low quality.
	float reach = alpine * smoothstep(340.0, 1850.0, d) * clamp(haze_k * 3.0, 0.0, 1.0);
	if (reach > 0.0 && gfx_quality >= 1.0) {
		float wind = textureLod(cloud_cov_tex, (w.xz + cloud_offset * 0.21) / 1800.0, 0.0).r;
		float depth = havg - w.y + (wind - 0.5) * 195.0;
		float lower = smoothstep(90.0, 370.0, depth);
		float wisp = 1.0 - smoothstep(8.0, 88.0, abs(depth - 48.0));
		float density = (0.32 * lower + 0.21 * wisp) * smoothstep(0.18, 0.67, wind);
		veil += (1.0 - veil) * reach * density * clear_air;
	}
	// A deeper cool bank behind the headland, fading out over open sea.
	float inlet = 1.0 - smoothstep(1500.0, 4800.0, length(cam_pos.xz - vec2(-6400.0,-24320.0)));
	float offshore = smoothstep(500.0, 2600.0, -w.x - 6400.0);
	float bank = inlet * offshore * smoothstep(1500.0, 5800.0, d);
	veil = mix(veil, 0.83, bank);
	return mix(col, mc, veil * valley_mist);
}

// Clear-day aerial perspective (the references' blue distance): the land
// cools and pales toward the sky's horizon blue with the distance, the
// near meadows untouched. Shared by the terrain and the painted mountains
// so the two recede alike.
vec3 aerial(vec3 col, vec3 w) {
	float d = length(w - cam_pos);
	float ak = smoothstep(1200.0, 16000.0, d);
	ak = ak * (2.0 - ak) * 0.5 * clear_day() * (1.0 - night);
	vec3 air = mix(vec3(0.56, 0.72, 0.90), fog_color, 0.3);
	// the far greens first lose their yellow, then fade into the air
	col = mix(col, col * vec3(0.82, 0.95, 1.15), smoothstep(0.0, 0.5, ak));
	return mix(col, air, ak);
}
