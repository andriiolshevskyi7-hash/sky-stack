// Mountain test sky: a plain gradient whose horizon is exactly the terrain
// shader's far haze, so distant slopes and the edge of the area melt into it.
shader_type sky;

uniform vec3 zenith : source_color = vec3(0.30, 0.50, 0.82);
uniform vec3 horizon : source_color = vec3(0.80, 0.86, 0.95);
uniform vec3 ground : source_color = vec3(0.32, 0.34, 0.38);
uniform float energy = 1.0;

void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, zenith, pow(y, 0.55));
	// below the horizon (only seen by the ambient light: the terrain and its
	// haze cover it on screen) a darker ground, so faces turned down get less
	c = mix(c, ground, smoothstep(0.0, -0.25, EYEDIR.y));
	COLOR = c * energy;
}
