// PROTOTYPE: spinning propeller disc - a faint dark blur with a few
// stroboscopic blade arcs and yellow tips, lit by the sun.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/common.gdshaderinc"

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	if (r > 1.0 || r < 0.12) discard;
	float a = atan(d.y, d.x);
	// three blades smeared into arcs that crawl round (strobe)
	float arc = pow(abs(sin(1.5 * (a - TIME * 2.3) + r * 1.4)), 10.0);
	float al = 0.22 + 0.4 * arc;
	al *= smoothstep(1.0, 0.94, r);
	vec3 col = mix(vec3(0.05, 0.05, 0.06), vec3(0.2, 0.2, 0.22), arc) * max(ambient, vec3(0.4)) + sun_col * 0.05 * arc;
	if (r > 0.9) {
		col = vec3(0.85, 0.7, 0.15) * max(ambient, vec3(0.5));
		al = 0.18 + 0.3 * arc;
	}
	ALBEDO = fogged(col, wpos);
	ALPHA = al;
}
