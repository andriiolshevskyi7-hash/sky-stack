// Mountain test, stage 2B: the game's painted sky (assets/style/alpine_sky.png,
// mapped round the horizon as in shaders/painted_horizon.gdshaderinc), the
// band at the horizon fading into the same rim haze the terrain fades into.
shader_type sky;

uniform sampler2D alpine_sky : source_color, filter_linear, repeat_disable;
uniform vec3 rim_haze = vec3(0.32, 0.69, 0.84);  // linear; = the terrain's haze_far
uniform vec3 ground = vec3(0.10, 0.12, 0.14);
uniform float energy = 1.25;
uniform float turn = 0.39;

void sky() {
	vec3 d = EYEDIR;
	float bearing = atan(d.x, -d.z + 0.00001);
	float u = 0.92 * fract(turn - bearing / PI);
	float v = clamp(1.0 - d.y * 1.32, 0.0, 1.0);
	vec3 paint = textureLod(alpine_sky, vec2(u, v), 0.0).rgb;
	if (u < 0.08) {
		vec3 seam = textureLod(alpine_sky, vec2(u + 0.92, v), 0.0).rgb;
		paint = mix(seam, paint, smoothstep(0.0, 0.08, u));
	}
	vec3 c = mix(rim_haze, paint * energy, smoothstep(-0.014, 0.058, d.y));
	// below the horizon: only the ambient light sees it
	c = mix(c, ground, smoothstep(0.0, -0.3, d.y));
	COLOR = c;
}
