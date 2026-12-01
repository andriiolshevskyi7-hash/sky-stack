// Rivers and lakes of the mountain map: the shared water shading (waves,
// sky / cloud reflections, sun path) plus a broad glittering path towards a
// low sun.
shader_type spatial;
render_mode unshaded;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float size = 36000.0;
uniform float water_y = 60.0;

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
	// shore ice: snowy shelves along the banks, broken floes drifting in
	// the open channel, cracks in the ice
	float depth = water_y - texture(hmap, wpos.xz / size + 0.5).r;
	float px = length(fwidth(wpos.xz));
	vec2 fc = floor(wpos.xz / 22.0);
	float fl = hash12(fc);
	// ice from the banks in towards an open channel down the middle
	vec2 AX = vec2(-0.5667, -0.8239);
	float va = dot(wpos.xz, AX);
	float dc = abs(-wpos.x * AX.y + wpos.z * AX.x - (1500.0 * sin(va / 3400.0) + 600.0 * sin(va / 1150.0 + 1.0)));
	float rw = 150.0 + 80.0 * sin(va / 1700.0);
	float open_w = rw * (0.22 + 0.16 * sin(va / 530.0) + 0.1 * hash12(floor(wpos.xz / 40.0)));
	float ice = step(open_w, dc);
	ice = max(ice, 1.0 - smoothstep(4.0, 7.0, depth));
	vec2 fo = fract(wpos.xz / 22.0) - 0.5;
	float floe = step(0.78, fl) * step(max(abs(fo.x), abs(fo.y)), 0.28 + 0.15 * hash12(fc + 2.0));
	ice = max(ice, floe * step(px, 12.0));
	vec3 ice_col = mix(vec3(0.62, 0.7, 0.8), vec3(0.85, 0.89, 0.95), step(0.5, hash12(floor(wpos.xz / 7.0))));
	float crack = step(abs(fract((wpos.x + wpos.z * 0.6) / 31.0) - 0.5), 0.03) * step(0.6, hash12(floor(wpos.xz / 31.0)));
	ice_col *= 1.0 - crack * 0.25 * step(px, 6.0);
	vec3 lit_ice = ice_col * (fog_color * 0.45 + sun_col * 0.6 * max(sun_dir.y, 0.1) * (1.0 - night) + ambient * 0.1);
	c = mix(c, lit_ice, ice);
	ALBEDO = fogged(c, wpos);
}
