// The painted mountains (scripts/painted_mountains.gd): the light pack's
// material (assets/painted_mountains/src/mountain_light.gdshader) - two
// reads of the atlas a pixel, the picture (main by UV, side by UV2) chosen
// by the camera's direction in the model's frame and the vertex colour's
// red - then the game's air over it: the valley mist and the aerial haze
// (lighter and bluer with the distance), like the ground and the firs.
// Changes from the pack's file: the camera in the model's frame comes once
// a frame from the script (the pack inverted MODEL_MATRIX in every vertex);
// the painting a little more contrasted (it read washed out, soapy); the
// foot (COLOR.b) turns into the ground's own painted meadow - the same
// textures, palette and world scale as the terrain shader, so the two meet
// unseen - opaque behind a ragged edge (a soft blend let the painted rock
// show through the grass), its light taken from the painting under it;
// the night tint follows the game.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable; // the mountain's atlas
uniform sampler2D tex_meadow_sun : filter_linear_mipmap, repeat_enable; // the terrain's meadows
uniform sampler2D tex_meadow_shade : filter_linear_mipmap, repeat_enable;
uniform float contrast = 1.18;
uniform float saturation = 1.08;
uniform float stretch_k = 1.6; // how much the paint's stretch (COLOR.r) outweighs the camera's side
uniform float pick_soft = 0.05; // half width of the cross-fade between the two pictures
uniform float grass_lo = 0.012; // how grassy a painted pixel is to turn to meadow
uniform float grass_hi = 0.06;
uniform vec3 cam_model = vec3(0.0, 0.0, 1.0); // the camera in the model's frame (front +Z)

varying float pick;
varying float ground;
varying vec3 wpos;

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

void vertex() {
	float s2 = cam_model.x * cam_model.x / max(cam_model.x * cam_model.x + cam_model.z * cam_model.z, 0.0001);
	// the main picture or the side one: by the camera's side, but where one
	// picture's paint is badly stretched (COLOR.r far from 0.5) the other
	pick = (COLOR.r - 0.5) * stretch_k + smoothstep(0.5, 0.9, s2);
	ground = COLOR.b; // into the ground at the foot
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = mix(texture(atlas, UV).rgb, texture(atlas, UV2).rgb, smoothstep(0.5 - pick_soft, 0.5 + pick_soft, pick));
	// (a narrow cross-fade: a wide one laid the two pictures over each other,
	// the rock of one showing through the grass of the other)
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	// the painting's light, read before the grading (the foot's grass takes it)
	float lit = smoothstep(0.30, 0.55, lum);
	// the painted grass (green or yellow-green: well over blue, not under red): its own colour
	// muddy and washed out next to the ground's, and where the painting
	// laid a thin wash over rock the rock showed through it - drawn as the
	// ground's meadow instead, in the painting's light and shade
	float grass = smoothstep(grass_lo, grass_hi, min(c.g - c.b - 0.07, c.g - c.r + 0.05));
	// a little more contrast and colour, round a middle grey
	c = mix(vec3(lum), c, saturation);
	c = clamp((c - 0.5) * contrast + 0.5, 0.0, 1.0);
	// the foot: the ground's meadow (terrain shader, style2_col), opaque
	// behind a ragged edge broken by two scales of noise
	float edge = ground + (vn(wpos.xz / 70.0) - 0.5) * 0.35 + (vn(wpos.xz / 17.0) - 0.5) * 0.15;
	float g = max(smoothstep(0.42, 0.56, edge), grass);
	if (g > 0.001) {
		vec2 gq = wpos.xz / 380.0;
		vec3 g_sun = mix(texture(tex_meadow_sun, gq).rgb, texture(tex_meadow_sun, rot(gq, 1.1) * 0.43 + 0.37).rgb, 0.45);
		vec3 g_shade = mix(texture(tex_meadow_shade, gq * 0.9 + 0.5).rgb, texture(tex_meadow_shade, rot(gq, -0.8) * 0.47).rgb, 0.45);
		float broad = vn(wpos.xz / 1900.0 + 5.0) * 0.7 + vn(wpos.xz / 640.0 - 2.0) * 0.3;
		float l_sun = dot(g_sun, vec3(0.3, 0.59, 0.11)) / 0.633;
		float l_shade = dot(g_shade, vec3(0.3, 0.59, 0.11)) / 0.41;
		vec3 pal_sun = mix(vec3(0.45, 0.65, 0.27), vec3(0.68, 0.74, 0.36), smoothstep(0.35, 0.8, broad));
		vec3 pal_shade = mix(vec3(0.13, 0.36, 0.36), vec3(0.19, 0.43, 0.33), smoothstep(0.3, 0.8, broad));
		g_sun = mix(pal_sun * l_sun, g_sun, 0.25);
		g_shade = mix(pal_shade * l_shade, g_shade * vec3(0.8, 0.95, 1.1), 0.25);
		// (lit as the painting under it is, so the painted sun stays
		// one sun; right at the bottom the ground's own sunny meadow)
		float gl = mix(lit, 0.85, smoothstep(0.85, 1.0, ground));
		c = mix(c, mix(g_shade, g_sun, gl), g);
	}
	c *= mix(vec3(1.0), vec3(0.3, 0.36, 0.6), night); // the pack's tint: white by day, dark blue at night
	c = aerial(mist(c, wpos), wpos);
	ALBEDO = fogged_q(c, wpos, FOG_STEPS);
}
