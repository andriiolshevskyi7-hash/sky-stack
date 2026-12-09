// Low haze lying in the valleys and gorges of the mountains (zone_06),
// there in every weather but a clear mission's (`valley_mist` 0..1): the
// ground below its surroundings' mean height (the detail patch's mipmap,
// ~1 km blocks) fades into a pale haze, more so farther from the eye.
// Shared by the terrain and the firs. Needs the detail patch's uniforms.
uniform bool has_patch = false;
uniform sampler2D patch_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 patch_rect = vec4(0.0, 0.0, 1.0, 1.0); // x0, z0, size, texels a side
uniform float valley_mist = 0.0;

vec2 patch_uv(vec2 xz) {
	return (xz - patch_rect.xy) / patch_rect.z;
}

bool in_patch(vec2 u) {
	return has_patch && u.x > 0.0 && u.y > 0.0 && u.x < 1.0 && u.y < 1.0;
}

vec3 mist(vec3 col, vec3 w) {
	vec2 u = patch_uv(w.xz);
	if (valley_mist <= 0.0 || !in_patch(u)) return col;
	float havg = textureLod(patch_tex, u, 6.0).r;
	float m = 1.0 - smoothstep(-320.0, -60.0, w.y - havg);
	float d = length(w - cam_pos);
	m *= 0.45 + 0.55 * smoothstep(200.0, 2500.0, d);
	vec3 mc = mix(mix(fog_low, fog_color, 0.6), vec3(0.86, 0.87, 0.95) * mix(vec3(1.0), ambient, 0.7), 0.5);
	mc = mix(mc, mc * vec3(0.55, 0.6, 0.95), night);
	return mix(col, mc, m * 0.6 * valley_mist);
}
