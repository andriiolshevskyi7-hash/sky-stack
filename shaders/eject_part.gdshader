// The ejection's small parts (EjectParts): one flat paint colour each, lit
// in soft bands by the sun, in the world's haze.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform vec3 paint = vec3(0.5);
uniform float alpha = 1.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(world), dFdy(world)));
	if (dot(n, cam_pos - world) < 0.0) n = -n;
	float light = dot(n, normalize(sun_dir));
	vec3 shade = mix(vec3(0.49, 0.54, 0.71), vec3(1.02, 0.98, 0.93), smoothstep(-0.2, 0.4, light));
	vec3 col = paint * COLOR.rgb * shade;
	ALBEDO = fogged(summer_lit(col), world);
	if (alpha < 0.999) ALPHA = alpha;
}
