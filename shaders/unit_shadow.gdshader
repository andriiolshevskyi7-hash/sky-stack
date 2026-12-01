// Soft dark footprint under each ground unit (GroundForces): grounds the
// voxel vehicles on the snow. A horizontal quad, darkest in the middle.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float strength = 0.42;
varying float wreck;

void vertex() {
	wreck = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float e = max(pow(q.x, 3.0) + pow(q.y, 3.0), 0.0);
	float a = (1.0 - smoothstep(0.35, 1.0, e)) * strength * (1.0 + wreck * 0.5);
	ALBEDO = vec3(0.04, 0.05, 0.08);
	ALPHA = a;
}
