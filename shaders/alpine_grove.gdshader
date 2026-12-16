shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"
uniform sampler2D crowns : filter_linear_mipmap, repeat_disable;
uniform float forest_height = 0.0;
varying vec3 world;
varying vec2 variety;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0001, INV_VIEW_MATRIX[0].z));
	float size = INSTANCE_CUSTOM.x;
	if (forest_height > 0.0) size = forest_height * INSTANCE_CUSTOM.z;
	float above = smoothstep(0.35,0.9,normalize(cam_pos-base).y);
	vec3 up = mix(vec3(0.0,1.0,0.0), INV_VIEW_MATRIX[1].xyz, above);
	// Individual faces within a stand alternate silhouette and width
	// without another material or varying mesh size on the CPU.
	float form = hash12(floor(base.xz*.5));
	float width = mix(.81,1.12,form);
	// (the crowns are painted lit from the left: mirror a tree whose sun
	// is on the eye's right, so every crown's bright side faces the sun)
	if (dot(light_dir().xz, right.xz) > 0.0) right = -right;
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
	vec3 hue = mix(vec3(.79,.95,1.08),vec3(1.12,1.04,.86),variety.y);
	vec3 canopy = leaves.rgb * hue;
	canopy *= mix(1.04,.70,smoothstep(.48,.98,uv.y));
	canopy *= 0.79+0.36*variety.y;
	// graded to the meadow's palette: the painting's light kept, its
	// colours the ground's - deep blue-green shade, warm yellow-green sun
	float l = dot(canopy, vec3(0.3,0.59,0.11));
	vec3 pal = mix(vec3(0.05,0.19,0.22), vec3(0.15,0.35,0.24), smoothstep(0.08,0.3,l));
	pal = mix(pal, vec3(0.50,0.63,0.27), smoothstep(0.3,0.6,l));
	canopy = mix(canopy, pal, 0.4);
	vec3 col = summer_lit(canopy);
	ALBEDO = fogged(aerial(mist(col, world), world), world);
}
