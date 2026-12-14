shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"
varying vec3 world;
varying vec3 p;

void vertex() {
	p = VERTEX;
	world = (MODEL_MATRIX * vec4(p,1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(world),dFdy(world)));
	vec3 eye = normalize(cam_pos-world);
	if (dot(n,eye)<0.0) n = -n;
	float light = dot(n,normalize(vec3(0.52,0.82,0.22)));
	vec3 red = vec3(0.91,0.155,0.075);
	vec3 ivory = vec3(1.,0.93,0.74);
	vec3 ink = vec3(.105,.155,.20);
	vec3 gold = vec3(1.,.64,.15);
	vec3 paint = red;
	int part = int(UV.x+.5);
	float x = abs(p.x);
	if (part == 0) {
		float stripe = abs(p.y-.13-.069*p.z);
		if (stripe < .129 && p.z > -3.32) paint = gold;
		if (stripe < .087 && p.z > -3.32) paint = ivory;
		if (abs(p.z+3.38)<.055) paint = ink;
		if (p.z < -3.91) paint = gold;
		if (p.z > 2.25 && p.z < 2.54) paint = ivory;
	} else if (part == 1) {
		paint = p.z < -4.4 ? gold : ink;
	} else if (part == 2) {
		paint = mix(vec3(.045,.15,.24),vec3(.34,.79,.90),smoothstep(.76,1.25,p.y));
		if (abs(p.z+1.6)<.04 || abs(p.z+.5)<.036 || p.y<.72 || x<.028) paint = ink;
		else if (abs(p.z+.45*p.y+.45)<.08) paint = ivory;
	} else if (part == 3) {
		if (x > 3.8 && x < 4.37) paint = ivory;
		if (abs(x-3.63)<.05) paint = gold;
		float badge = length(vec2(x-2.67,p.z+1.09));
		if (badge<.62) paint = ivory;
		if (badge<.46) paint = ink;
		if (badge<.26) paint = gold;
		if (abs(p.z+.38+.063*x)<.014 && x>1.3 && x<4.64) paint *= .53;
	} else if (part == 4) {
		if (x>.95 && x<1.3) paint = ivory;
	} else if (p.y>1.39 && p.y<1.61) paint = ivory;
	vec3 shade = mix(vec3(.49,.54,.71),vec3(.86,.81,.77),smoothstep(-.24,.23,light));
	shade = mix(shade,vec3(1.09,1.04,.98),smoothstep(.36,.78,light));
	if (gfx_quality > .5) paint = enamel(paint,p);
	vec3 col = paint*shade + vec3(.035,.045,.075)*(1.-max(light,0.));
	float glint = dot(n,normalize(eye+normalize(vec3(.52,.82,.22))));
	col += vec3(.46,.41,.29)*smoothstep(.978,.991,glint);
	col += vec3(.14,.16,.17)*(1.-smoothstep(.0,.32,dot(n,eye)));
	ALBEDO = fogged(summer_lit(col),world);
}
