// The painted mountains (scripts/painted_mountains.gd): the light pack's
// material (assets/painted_mountains/src/mountain_light.gdshader) - two
// reads of the atlas a pixel, the picture (main by UV, side by UV2) chosen
// by the camera's direction in the model's frame and the vertex colour's
// red - then the game's air over it: the valley mist and the aerial haze
// (lighter and bluer with the distance), like the ground and the firs.
// Changes from the pack's file: the camera in the model's frame comes once
// a frame from the script (the pack inverted MODEL_MATRIX in every vertex);
// the foot (COLOR.b) turns into the painted grass texture (one more read,
// there only) instead of one flat colour; the night tint follows the game.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable; // the mountain's atlas
uniform sampler2D tex_grass : filter_linear_mipmap, repeat_enable; // painted grass
uniform vec3 grass_tint = vec3(1.0);
uniform float grass_scale = 2.5; // grass repeats per model unit (~360 m)
uniform vec3 cam_model = vec3(0.0, 0.0, 1.0); // the camera in the model's frame (front +Z)

varying float pick;
varying float ground;
varying vec3 mpos;
varying vec3 wpos;

void vertex() {
	float s2 = cam_model.x * cam_model.x / max(cam_model.x * cam_model.x + cam_model.z * cam_model.z, 0.0001);
	pick = COLOR.r + smoothstep(0.5, 0.9, s2) * 1.3 - 0.65; // the main picture or the side one
	ground = COLOR.b; // into the ground at the foot
	mpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = mix(texture(atlas, UV).rgb, texture(atlas, UV2).rgb, smoothstep(0.38, 0.62, pick));
	vec2 guv = mpos.xz * grass_scale;
	vec2 gdx = dFdx(guv);
	vec2 gdy = dFdy(guv);
	if (ground > 0.02) {
		c = mix(c, textureGrad(tex_grass, guv, gdx, gdy).rgb * grass_tint, ground);
	}
	c *= mix(vec3(1.0), vec3(0.3, 0.36, 0.6), night); // the pack's tint: white by day, dark blue at night
	c = aerial(mist(c, wpos), wpos);
	ALBEDO = fogged_q(c, wpos, FOG_STEPS);
}
