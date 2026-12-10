// The airfield's ground (Airfield.ground image, a texel a metre): the
// runway's asphalt and its markings, the apron's concrete slabs, the
// taxiways and their yellow lines, packed snow, wheel ruts and snow banks
// - painted with the palette like the terrain under it (the same snow and
// stone ramps, the light's hard step), a hair above the ground.
// The image: R the tone (snow: an offset on the snow ramp, stone: its
// place on the stone ramp), G the kind (0 snow, 0.5 stone, 1 the yellow
// paint), A where there is anything.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

uniform sampler2D ground : filter_nearest, repeat_disable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// (kept above the terrain's coarser rings far off)
	float d = length(wpos - cam_pos);
	VERTEX.y += 0.25 + d * 0.0016;
	wpos.y += 0.25 + d * 0.0016;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 g = texture(ground, UV);
	if (g.a < 0.5) discard;
	vec2 px = floor(UV * vec2(textureSize(ground, 0)));
	float j = (h21(px) - 0.5) * 0.12;
	float b = steps3(max(light_dir().y, 0.0) * light_strength() + 0.08);
	vec3 col;
	if (g.g < 0.25) {
		col = tone(P_SNOW, 0.85 + b * 0.8 + (g.r - 0.5) * 2.0 + j);
	} else if (g.g < 0.75) {
		// concrete and asphalt: the stone ramp's lightness in the snow's
		// shade hue (grey-violet as on the plan, not the rock's brown)
		vec3 rk = tone(P_ROCK, g.r * 3.0 + (b - 1.5) * 0.35 + j);
		vec3 sh = tone(P_SNOW, 0.6);
		float lr = dot(rk, vec3(0.3, 0.59, 0.11));
		float ls = max(dot(sh, vec3(0.3, 0.59, 0.11)), 0.01);
		col = mix(rk, sh * (lr / ls), 0.8);
	} else {
		vec3 st = palc(P_SNOW + 3) / vec3(0.86, 0.86, 0.96);
		col = vec3(0.86, 0.7, 0.32) * st * (b > 0.5 ? 1.0 : 0.75);
	}
	ALBEDO = fogged(col, wpos);
}
