shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"

varying vec3 world;
varying vec3 local_coord;
void vertex() {
	local_coord = VERTEX;
	if (COLOR.a < .3) VERTEX.y += .55;
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	float dist = distance(world,cam_pos);
	if (COLOR.a < .3 && dist > 1500.) discard;
	vec3 n = normalize(cross(dFdx(world),dFdy(world)));
	if (dot(n,cam_pos-world)<0.) n = -n;
	float light = dot(n,sun_dir);
	float band = .35*smoothstep(-.12,.08,light) + .65*smoothstep(.26,.42,light);
	float roof = float(abs(COLOR.a-.8)<.02);
	vec3 c = mix(COLOR.rgb,vec3(.92,.95,1.),roof*(1.-alpine_light));
	c *= mix(vec3(.46,.62,.81),vec3(1.09,1.03,.91),band);
	c += roof * max(0.,n.y) * vec3(.086,.080,.065) * alpine_light;
	if (abs(COLOR.a-.94)<.012) {
		float row = world.y/4.8;
		float face = abs(n.x)>abs(n.z) ? world.z : world.x;
		vec2 stone = vec2(face/11.0+mod(floor(row),2.0)*.5,row);
		float joint = float(fract(stone.y)<.08 || fract(stone.x)<.045);
		c *= 1.+(.29*(hash12(floor(stone))-.5)-.21*joint)*(1.-smoothstep(600.,2200.,dist));
	}
	if (abs(COLOR.a-.69)<.012) {
		c *= .92+.11*pigment(world.xz/vec2(25.,6.))+.07*pigment(world.xz/vec2(12.,1.8));
		c = mix(vec3(.79,.86,.95),c,alpine_light);
	}
	c = summer_lit(wash_surface(c,local_coord,roof,dist));
	if (abs(COLOR.a-.6)<.02) c = mix(c,vec3(1.,.73,.33),smoothstep(.02,.68,night));
	ALBEDO = fogged(c,world);
}
