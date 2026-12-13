// smooth value noise 0..1
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Stone Tooth's southern basin, grid (89, 33.5). The last kilometre
// feathers back into winter. Use the same treeline for both forest LODs.
float autumn_weight(vec3 w) {
	float radius = distance(w.xz, vec2(24960.0, -10560.0));
	return (1.0 - smoothstep(3100.0, 4200.0, radius))
		* (1.0 - smoothstep(1250.0, 1710.0, w.y));
}

// Stands of golden larch follow the folds of the valley.
float larch(vec2 p) {
	return 4.0 * (vnoise(p / 320.0) - 0.5) + 1.8 * (vnoise(p / 83.0) - 0.5);
}

vec3 autumn_wood(float gold, float light) {
	vec3 pine = ramp(light, vec3(0.06,0.12,0.19), vec3(0.09,0.24,0.26), vec3(0.21,0.38,0.33), vec3(1.0));
	vec3 amber = ramp(light, vec3(0.31,0.20,0.23), vec3(0.57,0.31,0.16), vec3(0.79,0.49,0.19), vec3(1.0));
	return mix(pine, amber, gold) * ambient;
}
