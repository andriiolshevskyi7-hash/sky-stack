// The painted mountains (scripts/painted_mountains.gd): the light pack's
// material (assets/painted_mountains/src/mountain_light.gdshader) - two
// reads of the atlas a pixel, the picture (main by UV, side by UV2) chosen
// by the camera's direction in the model's frame and the vertex colour's
// red - then the game's air over it: the valley mist and the aerial haze
// (lighter and bluer with the distance), like the ground and the firs.
// Changes from the pack's file:
// - the camera in the model's frame comes once a frame from the script
//   (the pack inverted MODEL_MATRIX in every vertex);
// - the picture chosen more by the paint's stretch than by the camera's
//   side, with a wide cross-fade (no dark strip at 45 degrees);
// - crisper: anisotropic filtering, the paint drawn out against its blur
//   two mips up, a little more contrast and colour (it read soapy);
// - the painted grass and the foot (COLOR.b) drawn as the ground's own
//   meadow (the terrain's textures, palette and world scale), in the
//   painting's light and shade, opaque behind a ragged edge (a thin
//   painted wash let the rock show through the grass);
// - the night tint follows the game.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable; // the mountain's atlas (anisotropic: its steep faces are seen at a slant)
uniform sampler2D tex_meadow_sun : filter_linear_mipmap, repeat_enable; // the terrain's meadows
uniform sampler2D tex_meadow_shade : filter_linear_mipmap, repeat_enable;
uniform float contrast = 1.18;
uniform float saturation = 1.08;
uniform float stretch_k = 3.0; // how much the paint's stretch (COLOR.r) outweighs the camera's side
uniform float pick_soft = 0.15; // half width of the cross-fade between the two pictures
uniform float sharpen = 0.55; // the paint's edges drawn out against its own blur (a mip above)
uniform float grass_lo = 0.03; // how grassy a painted pixel is to turn to meadow
uniform float grass_hi = 0.07;
uniform vec3 cam_model = vec3(0.0, 0.0, 1.0); // the camera in the model's frame (front +Z)
uniform float model_h = 2.0; // the model's height (its units; the base at 0)
uniform float low_foot = 0.13; // the bottom of every mountain, a share of its height, in the ground's sunny meadow
uniform float side_foot = 0.0; // the same in the side picture only (where it ends in a painted grey cut)
// the one sun over the painted light: the faces turned from the sun a touch
// darker and cooler, those turned to it a touch warmer (by day; the
// pictures were painted each lit from its own side)
uniform float sun_shade = 0.22;
// the painted snow kept only on the top of the mountain (this share of its
// height; 0: none, on the lower ones): lower down it turns to the rock it
// lies on (most views were painted snowy all over, a winter look)
uniform float snow_cap = 0.0;

varying float pick;
varying float ground;
varying vec3 wpos;
varying float hy;
varying vec3 wnrm;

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
	// picture's paint is stretched (COLOR.r far from 0.5) the other - the
	// stretch outweighing the side (at 45 degrees the pack's own formula
	// kept the main picture everywhere, its flank a thin dark strip drawn
	// out across the face)
	pick = (COLOR.r - 0.5) * stretch_k + smoothstep(0.5, 0.9, s2);
	ground = COLOR.b; // into the ground at the foot
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hy = VERTEX.y / model_h;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL); // (right under a width other than the height)
}

void fragment() {
	// (a narrow cross-fade laid the two pictures over each other; a wide
	// one, picked by the stretch the pack measured on each vertex, hides
	// the seam where a flank at 45 degrees passes from one to the other)
	float w = smoothstep(0.5 - pick_soft, 0.5 + pick_soft, pick);
	vec3 t1 = texture(atlas, UV).rgb;
	vec3 t2 = texture(atlas, UV2).rgb;
	vec3 c = mix(t1, t2, w);
	// crisper paint: drawn out against its own blur, two mips up
	vec3 blur = mix(texture(atlas, UV, 2.0).rgb, texture(atlas, UV2, 2.0).rgb, w);
	c = clamp(c + sharpen * (c - blur), 0.0, 1.0);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	{
		// painted snow: light and grey or blue-white (not green, not warm)
		float sat = max(max(c.r, c.g), c.b) - min(min(c.r, c.g), c.b);
		float snow = smoothstep(0.50, 0.66, lum) * (1.0 - smoothstep(0.12, 0.24, sat - 0.5 * max(c.b - c.r, 0.0)));
		snow *= 1.0 - smoothstep(0.0, 0.06, c.g - 0.5 * (c.r + c.b));
		float sl = 1.0 - snow_cap + (vn(wpos.xz / 160.0) - 0.5) * 0.08;
		float above = snow_cap <= 0.0 ? 0.0 : smoothstep(sl - 0.04, sl + 0.04, hy);
		float k = snow * (1.0 - above);
		if (k > 0.001) {
			float bl = dot(blur, vec3(0.3, 0.59, 0.11));
			vec3 rock = mix(vec3(0.36, 0.39, 0.47), vec3(0.74, 0.72, 0.69), smoothstep(0.5, 0.95, lum));
			rock *= 0.92 + 1.4 * (lum - bl);
			c = mix(c, clamp(rock, 0.0, 1.0), k);
			lum = dot(c, vec3(0.3, 0.59, 0.11));
		}
	}
	// the painting's light, read before the grading (the foot's grass takes it)
	float lit = smoothstep(0.30, 0.55, lum);
	// the painted grass (greener than its red and blue together, not under its red: a green-grey wash over rock too): its own colour
	// muddy and washed out next to the ground's, and where the painting
	// laid a thin wash over rock the rock showed through it - drawn as the
	// ground's meadow instead, in the painting's light and shade
	float grass = smoothstep(grass_lo, grass_hi, min(c.g - 0.5 * (c.r + c.b), c.g - c.r + 0.12));
	// (not the pale ice of a glacier: its blue over its green, and lighter
	// than the shaded grass, which can be as blue; measured on the views)
	grass *= 1.0 - smoothstep(0.46, 0.54, lum) * smoothstep(0.93, 1.0, c.b / max(c.g, 0.01));
	// a little more contrast and colour, round a middle grey
	c = mix(vec3(lum), c, saturation);
	c = clamp((c - 0.5) * contrast + 0.5, 0.0, 1.0);
	// the foot: the ground's meadow (terrain shader, style2_col), opaque
	// behind a ragged edge broken by two scales of noise
	float edge = ground + (vn(wpos.xz / 70.0) - 0.5) * 0.35 + (vn(wpos.xz / 17.0) - 0.5) * 0.15;
	// the bottom: the ground's meadow up to a ragged line, in the ground's
	// own sun (the shaded side's dark painted grass met the sunlit ground
	// in a hard ring), and the side picture's grey cut
	float hn = hy + (vn(wpos.xz / 55.0) - 0.5) * 0.07 + (vn(wpos.xz / 14.0) - 0.5) * 0.03;
	float low = 1.0 - smoothstep(low_foot * 0.45, low_foot, hn);
	float sidef = w * (1.0 - smoothstep(side_foot * 0.75, side_foot, hn));
	float g = max(max(smoothstep(0.42, 0.56, edge), grass), max(low, sidef));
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
		float sunfoot = max(smoothstep(0.6, 1.0, ground), 1.0 - smoothstep(low_foot * 0.2, low_foot * 0.9, hn));
		float gl = mix(lit, 0.92, sunfoot);
		// (higher up a touch darker and greener than the open meadow: it
		// read brighter and yellower than the ground next to it)
		vec3 meadow = mix(g_shade, g_sun, gl) * mix(vec3(0.9, 0.95, 0.95), vec3(0.98, 1.02, 0.92), sunfoot); // (at the bottom the ground's own green: measured on both sides of the line)
		c = mix(c, meadow, g);
	}
	// (smooth normals; a mirrored model's turn out with its mirrored scale)
	vec3 n = normalize(wnrm);
	vec3 sl = normalize(vec3(sun_dir.x, max(sun_dir.y, 0.3), sun_dir.z));
	float lam = smoothstep(-0.35, 0.65, dot(n, sl));
	float sk = sun_shade * clear_day();
	c *= mix(vec3(1.0 - sk, 1.0 - sk * 0.9, 1.0 - sk * 0.55), vec3(1.0 + sk * 0.25, 1.0 + sk * 0.2, 1.0 + sk * 0.08), lam);
	c *= mix(vec3(1.0), vec3(0.3, 0.36, 0.6), night); // the pack's tint: white by day, dark blue at night
	c = aerial(mist(c, wpos), wpos);
	ALBEDO = fogged_q(c, wpos, FOG_STEPS);
}
