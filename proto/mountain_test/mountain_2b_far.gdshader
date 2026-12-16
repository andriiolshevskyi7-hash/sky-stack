// Mountain test, stage 2B: the far mountains (GLO-30, 25 m) painted the same
// way, a little under the near mesh inside its square; the outer edge melts
// into the painted sky's horizon haze.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "res://proto/mountain_test/mountain_paint.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D nao : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float height_m = 4000.0;
uniform float size_m = 40000.0;
uniform float near_size_m = 10000.0;
uniform float sink_m = 60.0;
uniform vec3 haze_near = vec3(0.30, 0.45, 0.66);
uniform vec3 haze_far = vec3(0.32, 0.69, 0.84);
uniform float haze_density = 0.00005;
uniform float valley_haze = 2.5;
uniform float valley_top = 900.0;

varying vec3 wpos;

void vertex() {
	float h = texture(hmap, UV).r * height_m;
	vec2 p = (UV - 0.5) * size_m;
	float inside = 1.0 - smoothstep(near_size_m * 0.5 - 150.0, near_size_m * 0.5 - 20.0, max(abs(p.x), abs(p.y)));
	VERTEX.y += h - sink_m * inside;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz / size_m + 0.5;
	vec3 m = texture(nao, uv).rgb;
	vec2 xz = m.rg * 2.0 - 1.0;
	vec3 n = vec3(xz.x, sqrt(max(1.0 - dot(xz, xz), 0.02)), xz.y);
	// normal averaged over ~100 m: a coarser mip of the same map
	vec2 zxz = textureLod(nao, uv, 2.0).rg * 2.0 - 1.0;
	vec3 zn = vec3(zxz.x, sqrt(max(1.0 - dot(zxz, zxz), 0.02)), zxz.y);
	float bump;
	vec3 col = mountain_paint(wpos, n, zn, 0.0, bump);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	AO = m.b;
	AO_LIGHT_AFFECT = 0.2;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float low = valley_haze * (1.0 - smoothstep(0.0, valley_top, wpos.y));
	float t = 1.0 - exp(-dist * haze_density * (1.0 + low));
	float edge = smoothstep(0.38, 0.49, max(abs(uv.x - 0.5), abs(uv.y - 0.5)));
	FOG = vec4(mix(mix(haze_near, haze_far, smoothstep(1500.0, 16000.0, dist)), haze_far, edge), max(t, edge));
}
