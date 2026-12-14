// Voxel ground units (VoxelUnit / GroundForces, drawn as MultiMeshes): the
// voxel planes' painterly light with a palette per team, chosen per instance
// (INSTANCE_CUSTOM.x), a hit flash (.y) and burnt-out wrecks (.z).
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"

uniform vec3 pal[16];
uniform vec3 pal2[16];

varying vec3 wpos;
varying vec3 local_p;
varying vec3 wn;
varying vec3 fnrm;
varying float mat_id;
varying vec3 inst;

const vec3 FACES[6] = vec3[6](vec3(1, 0, 0), vec3(-1, 0, 0), vec3(0, 1, 0), vec3(0, -1, 0), vec3(0, 0, 1), vec3(0, 0, -1));

void vertex() {
	local_p = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	fnrm = normalize((MODEL_MATRIX * vec4(FACES[int(UV.x + 0.5)], 0.0)).xyz);
	mat_id = UV.y;
	inst = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	int m = int(mat_id + 0.5);
	vec3 alb = (inst.x > 0.5 ? pal2[m] : pal[m]) * COLOR.rgb;
	// wrecks: soot black, a little rust showing through
	alb = mix(alb, vec3(0.05, 0.045, 0.04) + alb * vec3(0.18, 0.1, 0.06), clamp(inst.z, 0.0, 1.0));
	if (gfx_quality > .5 && distance(cam_pos,wpos) < 280.) alb = enamel(alb,local_p);
	float ao = COLOR.a;
	vec3 n = normalize(mix(normalize(wn), fnrm, 0.2)); // smooth volume normal, a hint of the voxel faces
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	float ndl = dot(n, sd);
	float d = .76*smoothstep(-.18,.92,ndl) + .24*smoothstep(.34,.58,ndl);
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	vec3 bounce = vec3(0.6, 0.62, 0.66) * fog_low; // snow bounce
	vec3 amb = mix(bounce, sky, smoothstep(-0.6, 0.6, n.y)) * mix(0.55, 0.42, night) + ambient * 0.06;
	vec3 col = alb * (amb + sun_col * d * 0.85 * day) * ao;
	col = mix(col, vec3(1.0, 0.92, 0.75), clamp(inst.y, 0.0, 1.0) * 0.8);
	ALBEDO = fogged(col, wpos);
}
