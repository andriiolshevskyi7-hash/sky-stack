// Painted cumulus towers (PaintedClouds): whole cloud masses cut from the
// painted skies (assets/style/painted_clouds.png, four cells), stood up in
// the world as upright cards that turn about their own vertical to face the
// eye. Crisp painted edges (alpha cut), a dissolve as the eye flies into one
// or looks down on it from steeply above, coloured by the time of day.
// INSTANCE_CUSTOM: x = atlas cell, y = width (m), z = +-1 mirror, w = seed.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;

// each cell's painted part (u0, v0, u1, v1 inside its cell) and its aspect
const vec4 RECTS[4] = vec4[](vec4(0.0986, 0.0, 0.9014, 1.0), vec4(0.1045, 0.0, 0.8945, 1.0),
	vec4(0.0, 0.0195, 1.0, 1.0), vec4(0.0938, 0.0, 0.9053, 1.0));
const float ASPECT[4] = float[](1.605, 1.58, 2.04, 1.623);

varying vec2 auv;
varying vec3 world;
varying float keep;
varying float seed;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	int k = clamp(int(INSTANCE_CUSTOM.x + 0.5), 0, 3);
	float w = INSTANCE_CUSTOM.y;
	float h = w / ASPECT[k];
	seed = INSTANCE_CUSTOM.w;
	vec3 to = cam_pos - base;
	vec2 hz = normalize(to.xz + vec2(1e-3, 0.0));
	vec3 right = vec3(hz.y, 0.0, -hz.x);
	world = base + right * VERTEX.x * w + vec3(0.0, (VERTEX.y + 0.5) * h, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	vec2 uv = UV;
	if (INSTANCE_CUSTOM.z < 0.0) uv.x = 1.0 - uv.x;
	vec4 r = RECTS[k];
	vec2 cell = vec2(float(k % 2), float(k / 2)) * 0.5;
	auv = cell + vec2(mix(r.x, r.z, uv.x), mix(r.y, r.w, uv.y)) * 0.5;
	// (a card seen from steeply above or below turns edge-on: let it go;
	// fly into one and it parts round the eye)
	vec3 mid = base + vec3(0.0, h * 0.45, 0.0);
	float elev = abs(normalize(cam_pos - mid).y);
	keep = (1.0 - smoothstep(0.5, 0.82, elev)) * smoothstep(0.18 * w, 0.5 * w, length((cam_pos - mid).xz));
}

void fragment() {
	vec4 t = texture(atlas, auv);
	if (t.a < 0.5) discard;
	if (keep < 0.999 && keep < hash12(floor(FRAGCOORD.xy * 0.5) + seed * 97.0)) discard;
	vec3 c = t.rgb;
	float day = 1.0 - night;
	// warm evening light, cool night, grey under an overcast
	float dusk = 1.0 - smoothstep(0.02, 0.32, sun_dir.y);
	float lumc = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 evening = mix(vec3(0.33, 0.30, 0.52), vec3(1.0, 0.66, 0.47), smoothstep(0.45, 0.95, lumc));
	c = mix(c, evening * (0.6 + 0.5 * lumc), dusk * (1.0 - overcast) * day * 0.85);
	c = mix(c, c * vec3(0.24, 0.29, 0.42), night * 0.88);
	c = mix(c, vec3(lumc) * vec3(0.84, 0.87, 0.93), overcast * 0.7);
	// (they stand in the clear air above the haze: only lightly hazed)
	vec3 hazed = fogged(c, world);
	float edge_k = smoothstep(fog_far * 0.75, fog_far * 0.98, length(world - cam_pos));
	ALBEDO = mix(mix(c, hazed, 0.22), hazed, edge_k);
}
