// Dark outline around the voxel planes (inverted hull: the mesh pushed out
// along its normals by ~1 screen pixel, only back faces drawn).
shader_type spatial;
render_mode unshaded, cull_front;

#include "res://shaders/common.gdshaderinc"

global uniform float px_angle; // size of one screen pixel at distance 1
uniform float model_scale = 1.0;
uniform vec3 col = vec3(0.03, 0.035, 0.05);

varying vec3 wpos;

void vertex() {
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * px_angle * dist * 1.15 / model_scale;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = fogged(col, wpos);
}
