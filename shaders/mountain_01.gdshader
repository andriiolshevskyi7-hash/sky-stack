// mountain_01 v3 (scripts/mountain_01.gd): the pack's own material
// (assets/mountain_01/mountain_v3.gdshader) as it is - the picture chosen
// by the camera's direction in the model's frame (front/back by UV,
// right/left by UV2, the vertex colour's four channels steering it), rock
// detail on the stretched faces, the ground's grass at the foot - then the
// game's air over it: the valley mist and the aerial haze (lighter and
// bluer with the distance), like the ground and the firs.
// Changes from the pack's file: the haze and mist added at the end; `tint`
// follows the game's night (white by day, dark blue at night) instead of
// a uniform set by hand; `side_view` computed from the model's matrix's
// inverse as in the pack (works with the mountain's yaw on the map).
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D tex_main : filter_linear_mipmap, repeat_disable;    // front or back
uniform sampler2D tex_side : filter_linear_mipmap, repeat_disable;    // right or left
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable;   // rock_detail, grey, 0.5 = no change
uniform sampler2D tex_grass : filter_linear_mipmap, repeat_enable;    // the ground's grass
uniform float detail_scale = 1.6;   // repeats per model unit
uniform float detail_power : hint_range(0.0, 1.0) = 0.45;
uniform float grass_scale = 0.8;
uniform vec3 grass_tint = vec3(1.0);

varying vec3 mpos;
varying vec3 mnrm;
varying vec3 wpos;
varying flat float side_view; // 0 = the camera in front or behind, 1 = at a side

void vertex() {
	mpos = VERTEX;
	mnrm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the camera's direction in the mountain's frame (its front faces +Z)
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float s2 = cam.x * cam.x / max(cam.x * cam.x + cam.z * cam.z, 0.0001);
	side_view = smoothstep(0.5, 0.9, s2);
}

vec3 overlay(vec3 a, float b) {
	return mix(2.0 * a * b, 1.0 - 2.0 * (1.0 - a) * (1.0 - b), step(0.5, a));
}

void fragment() {
	// COLOR.r = leaning to the side picture, COLOR.g = stretch of the main
	// one, COLOR.b = grass at the ground, COLOR.a = 1 - stretch of the side one
	float k = smoothstep(0.38, 0.62, COLOR.r + side_view * 1.3 - 0.65);
	float stretched = mix(COLOR.g, 1.0 - COLOR.a, k);
	vec3 paint = mix(texture(tex_main, UV).rgb, texture(tex_side, UV2).rgb, k);
	vec3 soft = mix(textureLod(tex_main, UV, 5.0).rgb, textureLod(tex_side, UV2, 5.0).rgb, k);
	vec2 w = abs(mnrm.xz) + 0.001;
	w /= w.x + w.y;
	float d = texture(tex_detail, mpos.zy * detail_scale).r * w.x + texture(tex_detail, mpos.xy * detail_scale).r * w.y;
	vec3 c = mix(paint, overlay(soft, d), stretched);
	c = mix(c, overlay(c, d), detail_power);
	c = mix(c, texture(tex_grass, mpos.xz * grass_scale).rgb * grass_tint, COLOR.b);
	vec3 tint = mix(vec3(1.0), vec3(0.3, 0.36, 0.6), night);
	c *= tint;
	c = mist(c, wpos);
	ALBEDO = fogged_q(c, wpos, FOG_STEPS);
}
