// The Valdmark airfield (menu scene, later the home base): vertex-coloured
// boxes and strips lit like the voxel world - sun in soft bands, sky fill,
// hazed with distance.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

// the painted world (PROMPT_PALETTE_MOUNTAINS): the buildings' tones from
// the palette (StylePalette BUILD; snow on roofs the snow's), light in hard
// steps like the ground
global uniform float plane_pixel;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	if (plane_pixel > 0.5) {
		vec3 ld = light_dir();
		float b = steps3(max(dot(n, ld), 0.0) * light_strength() + 0.08);
		float lc = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
		vec3 pc;
		if (lc > 0.62 && n.y > 0.5) {
			pc = tone(P_SNOW, 1.0 + b);
		} else {
			// the vertex colour's hue and lightness kept a little, the
			// palette's tone for the light step
			vec3 tint = mix(vec3(1.0), COLOR.rgb / max(lc, 0.05), 0.4);
			float br = clamp(lc / 0.4, 0.55, 1.45);
			pc = palc(P_BUILD + int(b)) * tint * br;
		}
		ALBEDO = fogged(pc, wpos);
	} else {
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	float ndl = dot(n, sd);
	float d = smoothstep(0.0, 0.18, ndl) * 0.6 + smoothstep(0.35, 0.6, ndl) * 0.4;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	vec3 amb = sky * mix(0.62, 0.45, night) + ambient * 0.05;
	vec3 col = COLOR.rgb * (amb + sun_col * d * 0.85 * day);
	ALBEDO = fogged(col, wpos);
	}
}
