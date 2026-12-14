// Painted cumulus (MountainWorld): each cloud is a cluster of round puffs
// drawn as sphere impostors with their own depth, so the puffs intersect
// into one lumpy mass. Lit as in a hand-painted summer sky: cream-white
// crowns towards the sun, cool blue middle tones, a deeper blue belly cut
// level at the base, a bright lining on edges seen against the sun.
// INSTANCE_CUSTOM: x = radius, y = cloud base height, z = seed, w = cloud height.
// The instance basis' x column: the offset from the puff to its tower's core.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/common.gdshaderinc"


varying vec3 centre;
varying vec3 core;
varying float rad;
varying float seed;
varying float base_y;
varying float ch;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	core = centre + MODEL_MATRIX[0].xyz;
	rad = INSTANCE_CUSTOM.x;
	base_y = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z;
	ch = INSTANCE_CUSTOM.w;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= rad * 2.0;
	// pull the quad towards the camera so the sphere's front is inside it
	VERTEX.z += rad;
}

float lobe_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	// small cauliflower lobes along each puff's rim
	float ang = atan(d.y, d.x);
	float lobes = lobe_noise(vec2(ang * 2.2 + seed * 40.0, seed * 7.0)) * 0.6 + lobe_noise(vec2(ang * 5.5 - seed * 13.0, 3.0)) * 0.4;
	float r2 = dot(d, d) * (1.0 + (lobes - 0.5) * 0.22);
	if (r2 > 1.0) discard;
	vec3 nv = vec3(d.x, -d.y, sqrt(max(1.0 - dot(d, d), 0.0)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	vec3 wp = centre + n * rad;
	// a level base: what hangs below it is cut away
	if (wp.y < base_y - 2.0) discard;
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	// the mass's roundness (from the tower's core) carries the light, the
	// puff's own round face breaks it into billows
	vec3 mass = normalize(wp - core + vec3(0.0, 1e-3, 0.0));
	vec3 nn = normalize(mix(n, mass, 0.5));
	// (skylight from above too: the crowns stay white whatever the sun)
	float ndl = max(dot(nn, sd), nn.y * 0.75 - 0.05);
	float hgt = clamp((wp.y - base_y) / max(ch, 1.0), 0.0, 1.0);
	float sun_up = clamp(sd.y * 2.0, 0.0, 1.0);
	// the palette: cream crown, airy blue middle, deep blue belly
	vec3 crown = vec3(1.0, 0.985, 0.94);
	vec3 middle = vec3(0.79, 0.86, 0.97);
	vec3 shade = vec3(0.56, 0.66, 0.88);
	vec3 belly = vec3(0.44, 0.54, 0.80);
	float t1 = smoothstep(-0.25, -0.08, ndl + 0.2 * hgt);
	float t2 = smoothstep(0.12, 0.26, ndl + 0.22 * hgt);
	vec3 col = mix(shade, middle, t1);
	col = mix(col, crown, t2);
	col = mix(belly, col, smoothstep(0.0, 0.22, hgt + 0.08 * ndl));
	// the creases between billows a touch deeper
	float rim = 1.0 - nv.z;
	col *= 1.0 - 0.07 * smoothstep(0.55, 1.0, rim) * (1.0 - t2);
	// the bright lining where the sun shines through the edge
	vec3 v = normalize(cam_pos - wp);
	float back = pow(max(dot(sd, -v), 0.0), 3.0);
	col = mix(col, vec3(1.0, 0.97, 0.9), smoothstep(0.75, 1.0, rim) * back * 0.8);
	// the time of day: warm grazing light, cool night
	float dusk = 1.0 - smoothstep(0.02, 0.32, sd.y);
	vec3 warm = mix(col, col * vec3(1.0, 0.66, 0.52) + vec3(0.06, 0.0, 0.04), dusk * (1.0 - overcast) * day);
	col = mix(warm, warm * vec3(0.3, 0.36, 0.42), night * 0.85);
	float grey = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, vec3(grey) * vec3(0.92, 0.94, 1.0) * 0.9, overcast * 0.6);
	col = mix(col * vec3(0.78, 0.84, 0.95), col, sun_up * 0.5 + 0.5);
	// (the clouds stand in clean air above the haze: only half hazed,
	// fully at the world's edge)
	vec3 hazed = fogged(col, wp);
	float edge_k = smoothstep(fog_far * 0.45, fog_far * 0.95, length(wp - cam_pos));
	ALBEDO = mix(mix(col, hazed, 0.45), hazed, edge_k);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	DEPTH = ndc_depth(clip);
}
