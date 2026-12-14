// The bridges (BridgeKit) and their props: the artist's model sheet
// (docs/art/kits/bridges_kit_01.png, cut by tools/bridge_tex.py) on the
// faces, lit as the airfield's buildings (airfield_kit.gdshader): the
// world's three hard light steps, the state's palette through the snow's
// lit tone, the lamps dark by day and lit at dusk and night (`lights`).
// COLOR.a the face's source:
//   1.0  the side view (tex_s), UV its pixels; cut out where not drawn
//   0.9  the ruined side view (tex_r), the same
//   0.8  the deck seen from above (tex_t), UV in tiles (repeating)
//   0.7  a prop's drawing (tex_s), cut out where not drawn
//   0.5  plain: COLOR.rgb (the drawing's own colour there)
// The drawings' alpha: 1 drawn, 0.5 a lamp lit in the drawing, 0 nothing.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

uniform float lights = 0.0;
uniform sampler2D tex_s : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_r : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_t : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (dot(n, cam_pos - wpos) < 0.0) n = -n;
	float m = COLOR.a;
	vec4 dr = vec4(COLOR.rgb, 1.0);
	if (m > 0.95) {
		dr = texture(tex_s, UV);
	} else if (m > 0.85) {
		dr = texture(tex_r, UV);
	} else if (m > 0.75) {
		dr = texture(tex_t, UV);
	} else if (m > 0.65) {
		dr = texture(tex_s, UV);
	}
	// (the cut-out: what the sheet does not draw is not there)
	if (dr.a < 0.25) discard;
	vec3 ld = light_dir();
	float b = 2.*smoothstep(-.24,.91,dot(n,ld)*light_strength());
	vec3 st = palc(P_SNOW + 3) / vec3(0.86, 0.86, 0.96);
	// (the side planes stand upright: lit as the bridge's flank, never
	// darker than its half-lit step, as drawn)
	float k = .74 + .13*b;
	vec3 col = dr.rgb * k * (b > 1.5 ? light_tint() : (b > 0.5 ? vec3(1.0) : vec3(0.9, 0.94, 1.08))) * st;
	if (alpine_light > .5) {
		float chalk = smoothstep(.49,.84,dot(dr.rgb,vec3(.30,.58,.12)));
		vec3 paint = mix(dr.rgb*vec3(1.19,1.14,1.02),vec3(.88,.75,.54),chalk*.85);
		col = summer_lit(paint*k);
	}
	if (dr.a < 0.75) {
		// a lamp: an unlit globe by day, lit as drawn at dusk and night
		vec3 dark = (dr.rgb * 0.3 + vec3(0.08, 0.09, 0.13)) * st;
		col = mix(dark, dr.rgb * 1.15, lights);
	}
	ALBEDO = fogged(wash_surface(col,wpos,0.,distance(cam_pos,wpos)), wpos);
}
