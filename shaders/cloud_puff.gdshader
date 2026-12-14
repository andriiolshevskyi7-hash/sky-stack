// Painted cumulus (MountainWorld) - each cloud is a cluster of round puffs drawn
// as sphere impostors with crisp edges (alpha scissor, own depth so puffs
// intersect), lit by the sun in soft bands: warm white tops, blue-grey
// undersides (sunset: orange edges, dark violet bodies), hazed far away.
// INSTANCE_CUSTOM: x = radius, y = cloud base height, z = seed, w = cloud height.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/common.gdshaderinc"


varying vec3 centre;
varying float rad;
varying float seed;
varying float base_y;
varying float ch;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	rad = INSTANCE_CUSTOM.x * (1.0 - smoothstep(0.1, 0.9, clear_day()));
	base_y = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z;
	ch = INSTANCE_CUSTOM.w;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= rad * 2.0;
	// pull the quad towards the camera so the sphere's front is inside it
	VERTEX.z += rad;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float nz = texture(water_nrm, UV * 0.45 + seed).b;
	float r2 = dot(d, d) + (nz - 0.5) * 0.35;
	if (r2 > 1.0) discard;
	vec3 nv = vec3(d.x, -d.y, sqrt(max(1.0 - dot(d, d), 0.0)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	vec3 wp = centre + n * rad;
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	float ndl = dot(n, sd);
	float band = smoothstep(-0.25, -0.1, ndl) * 0.45 + smoothstep(0.25, 0.4, ndl) * 0.35 + smoothstep(0.7, 0.8, ndl) * 0.2;
	// lower in the cloud = darker (self-shadowed belly)
	float hgt = clamp((wp.y - base_y) / max(ch, 1.0), 0.0, 1.0);
	vec3 shadow_c = mix(fog_low * 0.85, fog_color, 0.6) * vec3(0.86, 0.9, 1.0) * 1.05;
	shadow_c *= mix(0.8, 1.0, hgt);
	vec3 lit_c = vec3(1.0) * mix(vec3(1.0), sun_col, 0.55) * 1.02;
	vec3 col = mix(shadow_c, lit_c, band * day * mix(0.6, 1.0, hgt));
	// silver edges against the sun
	vec3 v = normalize(cam_pos - wp);
	float back = pow(max(dot(sd, -v), 0.0), 3.0);
	col += sun_col * pow(1.0 - max(dot(n, v), 0.0), 4.0) * back * 0.9 * day;
	ALBEDO = fogged(col, wp);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	DEPTH = ndc_depth(clip);
}
