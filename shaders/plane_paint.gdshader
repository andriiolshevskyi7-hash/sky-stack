// The Sculta-made planes (PlaneMeshes), painted like the red touring plane
// (shaders/summer_glider.gdshader): enamel colour, soft two-step light from
// the painted sun, a warm glint and a cool rim. UV.x is the part (0 body,
// 1 spinner, 2 glass, 3 propeller), COLOR its base colour. `team` picks the
// livery: 0 Valdmark (sea green, ivory bands, gold), 1 Korven (sand and
// rust). Model frame: metres, nose -z, up +y, span x.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"

instance uniform int team = 0;
varying vec3 world;
varying vec3 p;
varying vec3 base;

void vertex() {
	p = VERTEX;
	base = COLOR.rgb;
	world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(world), dFdy(world)));
	vec3 eye = normalize(cam_pos - world);
	if (dot(n, eye) < 0.0) n = -n;
	float light = dot(n, normalize(vec3(0.52, 0.82, 0.22)));
	bool korven = team == 1;
	vec3 body = korven ? vec3(0.80, 0.63, 0.40) : vec3(0.26, 0.52, 0.50);
	vec3 belly = korven ? vec3(0.86, 0.80, 0.66) : vec3(0.70, 0.82, 0.80);
	vec3 accent = korven ? vec3(0.62, 0.22, 0.14) : vec3(1.0, 0.93, 0.74);
	vec3 gold = korven ? vec3(0.62, 0.22, 0.14) : vec3(1.0, 0.64, 0.15);
	vec3 ink = vec3(0.105, 0.155, 0.20);
	int part = int(UV.x + 0.5);
	float x = abs(p.x);
	vec3 paint = body;
	if (part == 0) {
		// a lighter belly, soft-edged like a painted cel line
		paint = mix(belly, body, smoothstep(-0.32, -0.12, p.y + 0.02 * x));
		bool fuselage = x < 0.8;
		if (fuselage) {
			if (abs(p.z - 2.35) < 0.16) paint = accent;           // band before the tail
			if (p.z < -3.75) paint = gold;                          // nose ring
			if (abs(p.z + 0.2) < 0.04 && p.y > -0.2) paint *= 0.6;  // panel line
			if (p.z > 3.0 && p.y > 0.95) paint = accent;            // fin tip
		} else {
			if (x > 4.45) paint = accent;                           // wing tips
			float badge = length(vec2(x - 3.2, p.z + 0.85));
			if (badge < 0.5 && p.y > -0.75) {
				paint = accent;
				if (badge < 0.36) paint = korven ? ink : gold;
				if (badge < 0.18) paint = accent;
			}
		}
	} else if (part == 1) {
		paint = gold;
	} else if (part == 2) {
		paint = mix(vec3(0.045, 0.15, 0.24), vec3(0.34, 0.79, 0.90), smoothstep(0.72, 1.3, p.y));
		if (abs(p.z + 0.55) < 0.035 || abs(p.z + 0.05) < 0.035 || x < 0.025) paint = ink;
	} else {
		paint = vec3(0.12, 0.12, 0.13);
		if (length(p.xy - vec2(0.0, 0.0)) > 1.25) paint = gold;    // blade tips
	}
	vec3 shade = mix(vec3(0.49, 0.54, 0.71), vec3(0.86, 0.81, 0.77), smoothstep(-0.24, 0.23, light));
	shade = mix(shade, vec3(1.09, 1.04, 0.98), smoothstep(0.36, 0.78, light));
	if (gfx_quality > 0.5) paint = enamel(paint, p);
	vec3 col = paint * shade + vec3(0.035, 0.045, 0.075) * (1.0 - max(light, 0.0));
	float glint = dot(n, normalize(eye + normalize(vec3(0.52, 0.82, 0.22))));
	col += vec3(0.46, 0.41, 0.29) * smoothstep(0.978, 0.991, glint);
	col += vec3(0.14, 0.16, 0.17) * (1.0 - smoothstep(0.0, 0.32, dot(n, eye)));
	ALBEDO = fogged(summer_lit(col), world);
}
