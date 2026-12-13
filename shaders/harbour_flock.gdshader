shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/common.gdshaderinc"

varying float tip;

void vertex() {
	// Each group glides around the basin, with independent wing beats.
	float phase = INSTANCE_CUSTOM.x;
	float angle = TIME * INSTANCE_CUSTOM.y + phase;
	vec2 radial = vec2(cos(angle), sin(angle));
	float beat = TIME * 15.0 + phase * 19.0;
	float flap = smoothstep(0.0, 0.6, sin(TIME * 1.7 + phase * 3.0));
	tip = abs(VERTEX.x);
	VERTEX.y += tip * (0.18 + 0.48 * flap * sin(beat));
	VERTEX.xz = radial * (INSTANCE_CUSTOM.z + VERTEX.x)
		+ vec2(-radial.y, radial.x) * VERTEX.z;
	VERTEX.y += 3.0 * sin(angle * 3.0 + phase) + 2.0 * sin(phase * 11.0);
}

void fragment() {
	ALBEDO = mix(vec3(0.93, 0.94, 1.0), vec3(0.19, 0.21, 0.28), step(1.35, tip))
		* (1.0 - 0.78 * night);
}
