// PROTOTYPE: billboard puffs for smoke trails / fire (MultiMesh: COLOR =
// colour + alpha, INSTANCE_CUSTOM.x = size, .y = 1 for fire). Round,
// lumpy edges from noise, lit on the sun side.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/common.gdshaderinc"

varying vec3 wpos;
varying float fire;
varying float seed;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= INSTANCE_CUSTOM.x;
	fire = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z;
	wpos = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float nz = texture(water_nrm, UV * 0.6 + seed).b;
	float r = length(d) + (nz - 0.5) * 0.45;
	if (r > 1.0) discard;
	vec3 n = normalize(vec3(d.x, -d.y, sqrt(max(1.0 - dot(d, d), 0.0))));
	vec3 col = COLOR.rgb;
	if (fire > 0.5) {
		col = mix(vec3(1.0, 0.95, 0.6), col, smoothstep(0.0, 0.8, r));
	} else {
		vec3 vs = (VIEW_MATRIX * vec4(normalize(sun_dir), 0.0)).xyz;
		float l = 0.55 + 0.45 * dot(n, vs);
		col = col * (max(ambient, vec3(0.3)) * 0.8 + sun_col * l * 0.45 * (1.0 - night));
		col = fogged(col, wpos);
	}
	ALBEDO = col;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.7, 1.0, r));
}
