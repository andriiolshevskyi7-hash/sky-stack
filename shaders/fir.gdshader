// The near firs (FirForest): flat-shaded tiers in the map's pixel-art palette
// (pixel_palette.gdshaderinc), light in hard steps, snow lying on the tiers'
// upper parts in a scalloped edge, the trunk dark; hazed like the ground.
// INSTANCE_CUSTOM: x, y random per tree, z its scale.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

varying vec3 wpos;
varying vec3 wn;
varying vec3 lpos;
varying vec2 rnd;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lpos = VERTEX;
	rnd = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 sd = light_dir();
	float sun_k = light_strength();
	vec3 sun_t = light_tint();
	float b = steps3(max(dot(n, sd), 0.0) * sun_k + 0.12);
	vec3 col;
	if (UV.x > 0.5) {
		col = RK_J;
	} else {
		// snow on the upper part of each tier, its edge scalloped round
		// the tree; more on some trees than others
		float ang = atan(lpos.z, lpos.x);
		float edge = 0.42 + 0.14 * sin(ang * 7.0 + rnd.x * 6.28) + (rnd.y - 0.5) * 0.3;
		float snow = step(UV.y, edge);
		col = mix(ramp(b, FR_S, FR_M, FR_L, sun_t), ramp(b, SN_S, SN_M, SN_L, sun_t), snow);
	}
	col = day_tint(col);
	col = mist(col, wpos);
	ALBEDO = fogged_q(col, wpos, FOG_STEPS);
}
