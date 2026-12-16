// mountain_01 v3 (scripts/mountain_01.gd), the light version: the pack's
// picture choice (assets/mountain_01/mountain_v3.gdshader: front/back by
// UV, right/left by UV2, chosen by the camera's direction in the model's
// frame and the vertex colour's red) kept; where the projection stretches
// the picture into streaks (COLOR.g main, 1 - COLOR.a side) it is read from
// a blurred mip level of the same texture (no extra reads) and painted
// over with the painted rock or snow texture (mat_rock / mat_snow, the
// picture's own tone kept: the texture's variation over its mean); the
// painted grass at the foot (COLOR.b). Then the game's valley mist and
// aerial haze. Reads a pixel: 2 picture + 1 rock or snow where stretched
// (+1 at the snow's edge) + 1 grass at the foot; the pack's version took 7.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D tex_main : filter_linear_mipmap, repeat_disable;    // front or back
uniform sampler2D tex_side : filter_linear_mipmap, repeat_disable;    // right or left
uniform sampler2D tex_rock : filter_linear_mipmap_anisotropic, repeat_enable;  // painted rock, strokes running down
uniform sampler2D tex_snow : filter_linear_mipmap, repeat_enable;     // painted snow
uniform sampler2D tex_grass : filter_linear_mipmap, repeat_enable;    // painted grass
uniform vec3 rock_mean = vec3(0.512, 0.474, 0.429); // the textures' mean colours
uniform vec3 snow_mean = vec3(0.959, 0.962, 0.951);
uniform vec3 grass_tint = vec3(1.0);
uniform float mat_scale = 3.5;      // rock/snow repeats per model unit (~260 m)
uniform float grass_scale = 2.5;    // grass repeats per model unit (~360 m)
uniform float blur_bias = 4.5;      // mip bias of the picture where fully stretched
uniform float mat_power : hint_range(0.0, 1.5) = 1.0;
// the camera in the model's frame (its front faces +Z): set once a frame
// by the script (the pack inverted MODEL_MATRIX in every vertex)
uniform vec3 cam_model = vec3(0.0, 0.0, 1.0);

varying vec3 mpos;
varying vec3 wpos;

void vertex() {
	mpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s2 = cam_model.x * cam_model.x / max(cam_model.x * cam_model.x + cam_model.z * cam_model.z, 0.0001);
	float side_view = smoothstep(0.5, 0.9, s2); // 0 = in front or behind, 1 = at a side
	float k = smoothstep(0.38, 0.62, COLOR.r + side_view * 1.3 - 0.65);
	float st_main = COLOR.g;
	float st_side = 1.0 - COLOR.a;
	float stretched = mix(st_main, st_side, k);
	// (the stretched streaks read from a blurred level: their tone only)
	vec3 a = texture(tex_main, UV, blur_bias * st_main).rgb;
	vec3 b = texture(tex_side, UV2, blur_bias * st_side).rgb;
	vec3 c = mix(a, b, k);
	// the painted materials across the faces the picture streaks over:
	// the main picture streaks on faces turned to the sides (rock projected
	// along x), the side picture on those turned front or back (along z)
	vec2 muv = (k < 0.5 ? mpos.zy : mpos.xy) * mat_scale;
	muv.y = -muv.y;
	vec2 mdx = dFdx(muv);
	vec2 mdy = dFdy(muv);
	vec2 guv = mpos.xz * grass_scale;
	vec2 gdx = dFdx(guv);
	vec2 gdy = dFdy(guv);
	if (stretched > 0.02) {
		float lum = dot(c, vec3(0.3, 0.5, 0.2));
		float sw = smoothstep(0.66, 0.8, lum);
		vec3 rel = vec3(1.0);
		if (sw < 0.98) rel = textureGrad(tex_rock, muv, mdx, mdy).rgb / rock_mean;
		if (sw > 0.02) rel = mix(rel, textureGrad(tex_snow, muv, mdx, mdy).rgb / snow_mean, sw);
		c = mix(c, clamp(c * rel, 0.0, 1.0), clamp(stretched * mat_power, 0.0, 1.0));
	}
	if (COLOR.b > 0.02) {
		c = mix(c, textureGrad(tex_grass, guv, gdx, gdy).rgb * grass_tint, COLOR.b);
	}
	c *= mix(vec3(1.0), vec3(0.3, 0.36, 0.6), night); // the pack's tint: white by day, dark blue at night
	c = mist(c, wpos);
	ALBEDO = fogged_q(c, wpos, FOG_STEPS);
}
