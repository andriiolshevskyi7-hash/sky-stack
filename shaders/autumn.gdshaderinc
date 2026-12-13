// Stone Tooth's southern basin, grid (89, 33.5). The last kilometre
// feathers back into winter. Use the same treeline for both forest LODs.
float autumn_weight(vec3 w) {
	float radius = distance(w.xz, vec2(24960.0, -10560.0));
	return (1.0 - smoothstep(3100.0, 4200.0, radius))
		* (1.0 - smoothstep(1250.0, 1710.0, w.y));
}

// Stands of golden larch follow the folds of the valley.
float larch(vec2 p) {
	return sin(p.x * 0.008 + sin(p.y * 0.012)) + sin(p.y * 0.016 + p.x * 0.005);
}

vec3 autumn_wood(float gold, float light) {
	vec3 pine = ramp(light, vec3(0.06,0.12,0.19), vec3(0.09,0.24,0.26), vec3(0.21,0.38,0.33), vec3(1.0));
	vec3 amber = ramp(light, vec3(0.31,0.20,0.23), vec3(0.57,0.31,0.16), vec3(0.79,0.49,0.19), vec3(1.0));
	return mix(pine, amber, gold) * ambient;
}
