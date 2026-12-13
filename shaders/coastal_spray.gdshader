shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/common.gdshaderinc"

varying float age;
varying vec3 centre;
void vertex() {
	age = fract(TIME * 0.28 + INSTANCE_CUSTOM.x);
	centre = MODEL_MATRIX[3].xyz + vec3(-23.0, 19.0, 7.0) * age;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(centre, 1.0));
	VERTEX.xy *= INSTANCE_CUSTOM.y * (0.44 + age);
}
void fragment() {
	float grain = texture(water_nrm, floor(UV*28.0)/48.0 + age*0.16).b;
	float density = 1.0 - smoothstep(0.12,0.52,length(UV-0.5) + 0.12*(grain-0.5));
	ALBEDO = fogged(vec3(0.79,0.89,1.0)*(1.0-0.74*night),centre);
	ALPHA = density * age * (1.0-age) * 0.86;
}
