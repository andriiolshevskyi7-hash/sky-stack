// The cockpit's stick (Cockpit3D): vertex colour, two painted light bands
// like the panorama's paint, dimmed at night. In the transparent pass, after
// the panorama (render_priority 1), so it stands in front of the painting.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;

uniform vec3 sun_dir = vec3(0.3, 0.8, 0.3); // cockpit space, towards the sun
uniform float sun_k = 1.0;
uniform vec3 amb_col = vec3(0.6);
uniform float night = 0.0;
uniform float flash = 0.0;

varying vec3 ln;

void vertex() {
	ln = NORMAL;
}

void fragment() {
	vec3 n = normalize(ln);
	if (!FRONT_FACING) n = -n;
	float lam = dot(n, normalize(sun_dir));
	float band = 0.55 + 0.25 * smoothstep(-0.1, 0.1, lam) * sun_k + 0.2 * smoothstep(0.45, 0.6, lam) * sun_k;
	vec3 c = COLOR.rgb * band * mix(vec3(1.0), amb_col, 0.4);
	c *= mix(vec3(1.0), vec3(0.32, 0.36, 0.5), night);
	c += vec3(1.0, 0.7, 0.4) * flash * 0.25;
	ALBEDO = c;
	ALPHA = 1.0;
}
