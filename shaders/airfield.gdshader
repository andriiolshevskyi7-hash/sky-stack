// The Valdmark airfield (menu scene, later the home base): vertex-coloured
// boxes and strips lit like the voxel world - sun in soft bands, sky fill,
// hazed with distance.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	float ndl = dot(n, sd);
	float d = smoothstep(0.0, 0.18, ndl) * 0.6 + smoothstep(0.35, 0.6, ndl) * 0.4;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	vec3 amb = sky * mix(0.62, 0.45, night) + ambient * 0.05;
	vec3 col = COLOR.rgb * (amb + sun_col * d * 0.85 * day);
	ALBEDO = fogged(col, wpos);
}
