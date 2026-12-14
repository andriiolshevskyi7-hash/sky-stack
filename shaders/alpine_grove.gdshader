shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D crowns : filter_linear_mipmap, repeat_disable;
uniform float forest_height = 0.0;
varying vec3 world;
varying vec2 variety;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0001, INV_VIEW_MATRIX[0].z));
	float size = INSTANCE_CUSTOM.x * alpine_light;
	if (forest_height > 0.0) size = forest_height * INSTANCE_CUSTOM.z;
	float above = smoothstep(0.35,0.9,normalize(cam_pos-base).y);
	vec3 up = mix(vec3(0.0,1.0,0.0), INV_VIEW_MATRIX[1].xyz, above);
	// Individual faces within a stand alternate silhouette and width
	// without another material or varying mesh size on the CPU.
	float form = hash12(floor(base.xz*.5));
	float width = mix(.81,1.12,form);
	if (form<.5) right = -right;
	world = base + (right * VERTEX.x*width + up*VERTEX.y + vec3(0.0,0.46,0.0))*size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world,1.0);
	variety = INSTANCE_CUSTOM.yz;
	if (forest_height > 0.0) variety = vec2(mix(0.8,0.2,step(0.69,INSTANCE_CUSTOM.x)*(1.-smoothstep(350.,720.,base.y))),INSTANCE_CUSTOM.x);
}

void fragment() {
	vec2 uv = UV;
	uv.x = variety.x < 0.5 ? uv.x*0.53 : 0.56 + uv.x*0.43;
	vec4 leaves = texture(crowns,uv);
	if (leaves.a < 0.58) discard;
	// Suppress the light matte in partially covered mip texels.
	leaves.rgb *= mix(.70,1.,smoothstep(.58,.94,leaves.a));
	float frost = smoothstep(.25,.68,leaves.g + .22*(1.-uv.y));
	leaves.rgb = mix(leaves.rgb,vec3(.71,.81,.90),frost*(1.-alpine_light));
	vec3 hue = mix(vec3(.79,.95,1.08),vec3(1.12,1.04,.86),variety.y);
	vec3 canopy = leaves.rgb * mix(vec3(1.),hue,alpine_light);
	canopy *= mix(1.04,.70,smoothstep(.48,.98,uv.y));
	ALBEDO = fogged(summer_lit(canopy * (0.79+0.36*variety.y)),world);
}
