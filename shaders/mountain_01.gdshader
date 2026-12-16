// mountain_01 (scripts/mountain_01.gd): the pack's own material
// (assets/mountain_01/mountain.gdshader: tex_main by UV, tex_side by UV2,
// mixed by the vertex colour's red, the light already painted in) as it is,
// then the game's air over it: a low mist round the foot, the valley mist
// and the aerial haze (lighter and bluer with the distance), like the
// ground and the firs.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

// (no source_color: the game's colours are display values end to end - the
// post pass undoes the viewport's sRGB encoding, shaders/post.gdshader -
// so the textures are read as they are, like every other texture here;
// with source_color they came out darker and over-saturated)
uniform sampler2D tex_main : filter_linear_mipmap_anisotropic, repeat_disable; // front or back
uniform sampler2D tex_side : filter_linear_mipmap_anisotropic, repeat_disable; // right or left
uniform float foot_y = 0.0; // the levelled ground round the foot (world y)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// the colour of the low mist (shared with mountain_01_mist.gdshader)
vec3 foot_mist_col() {
	vec3 mc = mix(mix(fog_low, fog_color, 0.6), vec3(0.86, 0.9, 0.95) * mix(vec3(1.0), ambient, 0.7), 0.5);
	return mix(mc, mc * vec3(0.55, 0.6, 0.95), night);
}

void fragment() {
	vec3 a = texture(tex_main, UV).rgb;
	vec3 b = texture(tex_side, UV2).rgb;
	// the pack's tint: white by day, dark blue at night
	vec3 tint = mix(vec3(1.0), vec3(0.3, 0.36, 0.6), night);
	vec3 col = mix(a, b, COLOR.r) * tint;
	// the foot fades into the mist lying on the ground
	float fm = 1.0 - smoothstep(foot_y - 5.0, foot_y + 170.0, wpos.y);
	col = mix(col, foot_mist_col(), fm * 0.55);
	col = mist(col, wpos);
	ALBEDO = fogged_q(col, wpos, FOG_STEPS);
}
