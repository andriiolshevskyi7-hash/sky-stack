// Dark outline around the voxel planes (inverted hull: the mesh pushed out
// along its normals by ~1 screen pixel, only back faces drawn).
shader_type spatial;
render_mode unshaded, cull_front;

#include "res://shaders/common.gdshaderinc"

global uniform float px_angle; // size of one screen pixel at distance 1
uniform float model_scale = 1.0;
uniform vec3 col = vec3(0.03, 0.035, 0.05);
// 0 = the dark outline, 1 = a light one (config [plane_look] outline_light)
global uniform float plane_outline;
// the hull is pushed back from the camera, so it shows only around the
// silhouette, never as black notches on the voxel steps inside it
uniform float depth_push = 0.6;

varying vec3 wpos;

void vertex() {
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vec3 p = VERTEX + NORMAL * px_angle * dist * 1.15 / model_scale;
	vec4 vp = MODELVIEW_MATRIX * vec4(p, 1.0);
	vp.xyz += normalize(vp.xyz) * depth_push;
	POSITION = PROJECTION_MATRIX * vp;
	wpos = (INV_VIEW_MATRIX * vp).xyz;
}

void fragment() {
	ALBEDO = fogged(mix(col, vec3(0.5, 0.56, 0.66), plane_outline), wpos);
}
