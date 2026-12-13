shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/common.gdshaderinc"

void vertex() {
	// Wrap in world space so flakes stay in place as the camera moves.
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 drift = vec3(-2.8, -3.6 - INSTANCE_CUSTOM.w, 1.1) * TIME;
	vec3 offset = mod(INSTANCE_CUSTOM.xyz * 64.0 + drift - eye, 64.0) - 32.0;
	vec3 p = eye + offset;
	float size = mix(0.08, 0.17, overcast) * (1.0 - smoothstep(21.0, 31.0, length(offset)));
	size *= smoothstep(0.8, 6.0, length(offset));
	size *= smoothstep(0.0, 4.0, p.y - MODEL_MATRIX[3].y);
	size *= 1.0 - smoothstep(520.0, 780.0, distance(p, MODEL_MATRIX[3].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(p, 1.0));
	VERTEX.xy *= vec2(size, size * 1.5) * (1.0 - harbour_summer);
}

void fragment() {
	ALBEDO = vec3(0.85, 0.9, 1.0) * (1.0 - 0.65 * night);
}
