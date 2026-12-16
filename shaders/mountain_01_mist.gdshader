// The low mist round mountain_01's foot: a sheet a few metres over the
// ground, its opacity (vertex alpha) by the distance from the outline,
// thicker seen at a grazing angle, fogged like everything else.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

varying vec3 wpos;
varying float k;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	k = COLOR.a;
}

void fragment() {
	vec3 mc = mix(mix(fog_low, fog_color, 0.6), vec3(0.86, 0.9, 0.95) * mix(vec3(1.0), ambient, 0.7), 0.5);
	mc = mix(mc, mc * vec3(0.55, 0.6, 0.95), night);
	vec3 v = normalize(wpos - cam_pos);
	float graze = 1.0 - abs(v.y);
	// (soft, broken up a little so it is not a flat sheet)
	float n = 0.75 + 0.25 * sin(wpos.x * 0.004 + sin(wpos.z * 0.003) * 2.0) * cos(wpos.z * 0.005 - wpos.x * 0.002);
	ALBEDO = fogged_q(mist(mc, wpos), wpos, FOG_STEPS);
	ALPHA = clamp(k * k * n * mix(0.2, 0.62, graze * graze), 0.0, 0.7);
}
