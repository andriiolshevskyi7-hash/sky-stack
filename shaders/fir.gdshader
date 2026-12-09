// The firs (FirForest), as on zone_01 / zone_06: ragged tiers wearing the
// user's pixel-art needles texture (tex_fir_needles, 64 px grid), flat
// shaded (one normal a face) with the light in hard steps like the ground,
// snow lying on the upper part of each tier with a scalloped edge, the
// trunk dark, the tiers' undersides in shade; hazed like the ground.
// INSTANCE_CUSTOM: x, y random per tree, z its scale.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D tex_needles : filter_nearest_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 lpos;
varying vec2 rnd;
varying float tier_v;
varying float trunk;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	rnd = INSTANCE_CUSTOM.xy;
	tier_v = COLOR.g;
	trunk = COLOR.r;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	vec3 vd = normalize(cam_pos - wpos);
	// (a tier's outer face always looks up; seen from its other side the
	// eye is under the tier)
	if (trunk > 0.5 ? dot(n, vd) < 0.0 : n.y < 0.0) n = -n;
	vec3 sd = light_dir();
	float under = trunk < 0.5 && dot(n, vd) < 0.0 ? 1.0 : 0.0;
	float b = steps3(max(dot(n, sd), 0.0) * light_strength() * (1.0 - under) + 0.12);
	vec3 lt = light_tint();
	// (the needles' shade less lavender than the snow's: they stay dark
	// blue-green)
	vec3 lm = b > 1.5 ? vec3(0.95, 0.94, 0.92) * mix(vec3(1.0), lt, 0.35) : (b > 0.5 ? vec3(0.8, 0.83, 0.84) * mix(vec3(1.0), lt, 0.4) : vec3(0.56, 0.61, 0.66));
	vec3 col;
	if (trunk > 0.5) {
		col = RK_J;
	} else {
		col = texture(tex_needles, UV + rnd).rgb * vec3(0.9, 1.04, 0.95) * lm;
		// snow on the upper part of each tier, its edge scalloped round
		// the tree, more on some trees than others (not underneath)
		float ang = atan(lpos.z, lpos.x);
		float edge = 0.38 + 0.12 * sin(ang * 9.0 + rnd.x * 6.28) + (rnd.y - 0.5) * 0.25;
		if (tier_v < edge && under < 0.5) col = ramp(b, SN_S, SN_M, SN_L, lt);
		col *= mix(1.0, 0.55, under);
	}
	col = day_tint(col);
	col = mist(col, wpos);
	ALBEDO = fogged_q(col, wpos, FOG_STEPS);
}
