shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/common.gdshaderinc"

// x = billboard diameter, y = particle phase, z = smoke (1) or lamp (0).
varying vec3 centre;
varying float age;
varying float smoke;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	smoke = INSTANCE_CUSTOM.z;
	age = fract(TIME / 14.0 + INSTANCE_CUSTOM.y);
	float span = INSTANCE_CUSTOM.x;
	if (smoke > 0.5) {
		centre += vec3(-125.0 * age * age, 103.0 * age, 49.0 * age);
		centre.x += 8.0 * age * sin(13.0 * age + TIME);
		span *= 0.28 + age;
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(centre, 1.0));
	VERTEX.xy *= span;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	if (smoke > 0.5) {
		float turbulence = texture(water_nrm, floor(UV * 26.0) / 36.0 + age * 0.08).b;
		float density = 1.0 - smoothstep(0.35, 0.97, radius + (turbulence - 0.5) * 0.6);
		ALBEDO = fogged(vec3(0.19, 0.21, 0.3) * (0.65 + 0.45 * turbulence), centre);
		ALPHA = density * (1.0 - age) * 0.49 * smoothstep(0.0, 0.08, age);
	} else {
		float lit = max(night, 1.0 - smoothstep(0.1, 0.32, sun_dir.y));
		ALBEDO = vec3(1.0, 0.78, 0.43);
		ALPHA = lit * pow(max(1.0 - radius, 0.0), 3.0) * 0.58;
	}
}
