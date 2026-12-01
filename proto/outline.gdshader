// PROTOTYPE: dark one-pixel-ish outline around the voxel planes (inverted
// hull: the mesh pushed out along its normals, only back faces drawn).
shader_type spatial;
render_mode unshaded, cull_front;

#include "res://shaders/common.gdshaderinc"

uniform float width = 0.07;
uniform vec3 col = vec3(0.03, 0.035, 0.05);

varying vec3 wpos;

void vertex() {
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * width * clamp(dist / 14.0, 1.0, 40.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = fogged(col, wpos);
}
