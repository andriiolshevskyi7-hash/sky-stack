// The same painted sky on the dome and in the water. Crossfade the edges
// of each turn; suppress the polar pinch and fade to the far haze below.
uniform sampler2D alpine_sky : filter_linear, repeat_disable;

vec3 horizon_paint(vec3 d) {
	float bearing = atan(d.x, -d.z + 0.00001);
	float u = 0.92 * fract(0.39 - bearing / PI + cloud_offset.x * 0.000004);
	float v = clamp(1.0 - d.y * 1.32, 0.0, 1.0);
	vec3 paint = textureLod(alpine_sky, vec2(u,v), 0.0).rgb;
	if (u < 0.08) {
		vec3 seam = textureLod(alpine_sky, vec2(u+0.92,v), 0.0).rgb;
		paint = mix(seam, paint, smoothstep(0.0,0.08,u));
	}
	paint = mix(vec3(0.07,0.35,0.50), paint, smoothstep(0.0,0.10,v));
	vec3 rim_haze = mix(vec3(.72,.80,.91),vec3(.54,.77,.84),alpine_light);
	return mix(rim_haze, paint, smoothstep(-.014,.058,d.y));
}
