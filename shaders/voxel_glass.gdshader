// Canopy glass of the voxel planes: see-through (pilot and frames inside),
// reflecting the sky more at grazing angles, a hard sun glint.
shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_opaque;

#include "res://shaders/common.gdshaderinc"

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(cam_pos - wpos);
	vec3 r = reflect(-v, n);
	float f = 0.08 + 0.6 * pow(1.0 - max(dot(n, v), 0.0), 3.0);
	vec3 col = mix(vec3(0.03, 0.05, 0.06), sky_refl(r) * 0.6, f);
	float glint = pow(max(dot(r, normalize(sun_dir)), 0.0), 200.0) * 3.0 * (1.0 - night);
	ALBEDO = fogged(col + sun_col * glint, wpos);
	ALPHA = clamp(0.45 + f * 0.5 + glint, 0.0, 1.0);
}
