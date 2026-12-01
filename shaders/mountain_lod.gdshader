// Baked mountain terrain drawn by TerrainLOD (CDLOD quadtree of grid nodes).
// Heights, colours, sun shadows and ambient occlusion all come from the
// offline bake (tools/bake): the phone only samples them. Vertices glide
// onto the next coarser grid at the end of each LOD range (no cracks, no
// popping). Outside the map the textures are mirrored, so the ranges run
// on to the horizon.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D albedo : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D light : filter_linear_mipmap, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float size = 36000.0;
uniform float hn = 2048.0;
uniform float range0 = 1100.0;
uniform float grid = 16.0;

varying vec3 wpos;

vec2 muv(vec2 xz) {
	vec2 u = xz / size + 0.5;
	return 1.0 - abs(1.0 - mod(u, 2.0));
}

float H(vec2 xz) {
	return textureLod(hmap, muv(xz), 0.0).r;
}

// 0 inside LOD l's range, rising to 1 over its last 30%
float morphk(float d, float l) {
	float e = range0 * exp2(l);
	float s = e - 0.3 * (e - (l > 0.5 ? e * 0.5 : 0.0));
	return clamp((d - s) / (e - s), 0.0, 1.0);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sp = length(MODEL_MATRIX[0].xyz) / grid;
	float m = INSTANCE_CUSTOM.x;
	vec2 corner = vec2(-1.5 * size);
	float d = distance(cam_pos, vec3(w.x, H(w.xz), w.z));
	// glide onto the grid of LOD m+1, then (far end) onto m+2
	float k1 = max(INSTANCE_CUSTOM.y, morphk(d, m));
	vec2 g = round((w.xz - corner) / sp);
	w.xz -= mod(g, 2.0) * sp * k1;
	float k2 = morphk(d, m + 1.0);
	vec2 g2 = round((w.xz - corner) / (2.0 * sp));
	w.xz -= mod(g2, 2.0) * 2.0 * sp * k2;
	w.y = H(w.xz);
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec2 uv = muv(wpos.xz);
	vec3 alb = texture(albedo, uv).rgb;
	vec3 L = texture(light, uv).rgb;
	float e = size / hn;
	vec3 n = normalize(vec3(H(wpos.xz - vec2(e, 0.0)) - H(wpos.xz + vec2(e, 0.0)), 2.0 * e,
		H(wpos.xz - vec2(0.0, e)) - H(wpos.xz + vec2(0.0, e))));
	// close up: fine relief and grain, projected onto the face (no stretch
	// on the cliffs)
	float dist = length(cam_pos - wpos);
	float near_k = 1.0 - smoothstep(600.0, 2600.0, dist);
	if (near_k > 0.0) {
		float steep = 1.0 - smoothstep(0.5, 0.8, n.y);
		vec2 tp = abs(n.x) > abs(n.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
		tp = mix(wpos.xz, tp, step(0.5, steep));
		vec3 s3 = texture(detail, tp / 47.0).rgb - 0.5;
		vec3 s4 = texture(detail, tp / 13.0).rgb - 0.5;
		n = normalize(n + (vec3(s3.x, s3.y * 0.4, s3.y) * 1.1 + vec3(s4.x, s4.y * 0.4, s4.y) * 0.6) * near_k * (0.3 + steep * 0.8));
		alb *= 1.0 + (s3.z * 0.3 + s4.z * 0.25) * near_k;
	}
	vec3 sd = normalize(sun_dir);
	float ndl = max(dot(n, sd), 0.0) * L.r;
	// soft banded sunlight (painted look), blue sky fill in the shade
	float band = smoothstep(0.0, 0.09, ndl) * 0.4 + ndl * 0.8;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	// painted palette: warm cream sunlight, lavender-blue shade
	vec3 shade = sky * vec3(0.86, 0.93, 1.12) * (0.42 + 0.38 * L.g);
	vec3 lit = alb * (shade + sun_col * vec3(1.06, 0.95, 0.8) * band * (1.0 - night));
	// sun glints on the snow crust
	float gl = step(0.985, hash12(floor(wpos.xz * 0.5))) * L.b * step(0.3, ndl) * (1.0 - smoothstep(300.0, 1500.0, dist));
	lit += sun_col * gl * 0.6;
	lit *= 1.0 - shadow_amount(wpos) * 0.45;
	ALBEDO = fogged(lit, wpos);
}
