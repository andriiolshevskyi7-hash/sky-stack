// Painted cumulus (MountainWorld) - each cloud is a cluster of round puffs drawn
// as sphere impostors with crisp edges (alpha scissor, own depth so puffs
// intersect), lit by the sun in soft bands: warm white tops, blue-grey
// undersides (sunset: orange edges, dark violet bodies), hazed far away.
// Cumulus shape: puffs on the surface of a dome (cauliflower tops), lit with
// a normal blended towards the whole cloud's (one coherent light and shade
// across the cloud, not a pile of balls), a flat base cut at the
// condensation level, noisy edges.
// INSTANCE_CUSTOM: x = radius, y = cloud base height, z = seed, w = cloud height.
// COLOR.rgb: the cloud's centre (world).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/common.gdshaderinc"

varying vec3 centre;
varying float rad;
varying float seed;
varying float base_y;
varying float ch;
varying vec3 cc;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	rad = INSTANCE_CUSTOM.x;
	base_y = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z;
	ch = INSTANCE_CUSTOM.w;
	cc = COLOR.rgb;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= rad * 2.0;
	// pull the quad towards the camera so the sphere's front is inside it
	VERTEX.z += rad;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float nz = texture(water_nrm, UV * 0.45 + seed).b;
	float nz2 = texture(water_nrm, UV * 1.3 + seed * 3.0).b;
	float r2 = dot(d, d) + (nz - 0.5) * 0.4 + (nz2 - 0.5) * 0.18;
	if (r2 > 1.0) discard;
	vec3 nv = vec3(d.x, -d.y, sqrt(max(1.0 - dot(d, d), 0.0)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	vec3 wp = centre + n * rad;
	if (wp.y < base_y) {
		// flat base: where the view ray crosses the condensation level
		vec3 rd = normalize(wp - cam_pos);
		if (abs(rd.y) < 1e-4) discard;
		float t = (base_y - cam_pos.y) / rd.y;
		vec3 hp = cam_pos + rd * t;
		if (t <= 0.0 || length(hp - centre) > rad) discard;
		wp = hp;
		n = vec3(0.0, -1.0, 0.0);
	}
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	// light the cloud as one body: the puff's normal leans towards the
	// direction from the cloud's centre
	vec3 nc = normalize((wp - cc) * vec3(1.0, 1.6, 1.0));
	vec3 ns = normalize(n * 0.3 + nc * 0.85);
	float ndl = dot(ns, sd);
	float band = smoothstep(-0.3, -0.12, ndl) * 0.4 + smoothstep(0.15, 0.32, ndl) * 0.38 + smoothstep(0.62, 0.75, ndl) * 0.22;
	// lower in the cloud = darker (self-shadowed belly), crevices darker
	float hgt = clamp((wp.y - base_y) / max(ch, 1.0), 0.0, 1.0);
	float crev = smoothstep(0.7, 1.0, sqrt(max(dot(d, d), 0.0))) * 0.05;
	vec3 shadow_c = mix(fog_low, fog_color, 0.45) * vec3(0.84, 0.88, 1.04);
	shadow_c *= mix(0.72, 1.0, hgt) * (1.0 - crev);
	vec3 lit_c = mix(vec3(1.0), sun_col, 0.45) * vec3(1.02, 0.99, 0.93);
	vec3 col = mix(shadow_c, lit_c, band * day * mix(0.55, 1.0, hgt));
	// silver edges against the sun
	vec3 v = normalize(cam_pos - wp);
	float back = pow(max(dot(sd, -v), 0.0), 3.0);
	col += sun_col * pow(1.0 - max(dot(n, v), 0.0), 4.0) * back * 0.9 * day;
	ALBEDO = fogged(col, wp);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	DEPTH = ndc_depth(clip);
}
