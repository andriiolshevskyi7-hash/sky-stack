// Rivers and lakes of the mountain map: the shared water shading (waves,
// sky / cloud reflections, sun path) plus a broad glittering path towards a
// low sun.
shader_type spatial;
render_mode unshaded;

#include "res://shaders/common.gdshaderinc"

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 body = vec3(0.03, 0.08, 0.1) * (ambient * 0.8 + 0.2);
	vec3 c = water_shade(body, wpos, 0.8);
	vec3 v = normalize(cam_pos - wpos);
	vec3 r = reflect(-v, vec3(0.0, 1.0, 0.0));
	float rs = max(dot(r, normalize(sun_dir)), 0.0);
	float glit = step(0.55, texture(water_nrm, wpos.xz / 9.0 + TIME * 0.02).b);
	c += sun_col * (pow(rs, 40.0) * (1.0 + 3.0 * glit) + pow(rs, 6.0) * 0.15) * (1.0 - night);
	// dark winter river: keep the reflections, deepen the water itself
	c = mix(c, body * 0.6, 0.35);
	ALBEDO = fogged(c, wpos);
}
