// Mountain test, stage 2B: Bietschhorn (swissALTI3D, (c) swisstopo) with the
// painted textures. Mesh normals keep the big facets and every edge over 30
// degrees; the baked map (2 m data, finest ripple taken out) adds detail
// only where the ground is not a wall: on walls a top-down map stretches into
// vertical stripes, so there the rock strokes give the relief instead.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

#include "res://proto/mountain_test/mountain_paint.gdshaderinc"

uniform sampler2D nao : filter_linear_mipmap_anisotropic, repeat_disable;   // normal x, z, AO (4 m)
uniform sampler2D zone : filter_linear, repeat_disable;                      // averaged normal x, z, concavity (8 m)
uniform float near_size_m = 10000.0;
uniform float detail_gain = 0.7;
uniform float detail_lod = 3.0;
uniform float stroke_bump_m = 3.0;
uniform vec3 haze_near = vec3(0.30, 0.45, 0.66);
uniform vec3 haze_far = vec3(0.32, 0.69, 0.84);
uniform float haze_density = 0.00005;
uniform float valley_haze = 2.5;     // extra haze low in the valleys
uniform float valley_top = 900.0;

varying vec3 wpos;

vec3 unpack_n(vec2 c) {
	vec2 xz = c * 2.0 - 1.0;
	return vec3(xz.x, sqrt(max(1.0 - dot(xz, xz), 0.02)), xz.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz / near_size_m + 0.5;
	vec3 m = texture(nao, uv).rgb;
	vec3 mb = textureLod(nao, uv, detail_lod).rgb;
	vec3 z = texture(zone, uv).rgb;
	vec3 zn = unpack_n(z.rg);
	float conc = (z.b * 2.0 - 1.0) * 20.0;
	vec3 nmesh = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float not_wall = smoothstep(0.35, 0.6, nmesh.y);
	vec3 n = normalize(nmesh + (unpack_n(m.rg) - unpack_n(mb.rg)) * detail_gain * not_wall);
	float bump;
	vec3 col = mountain_paint(wpos, n, zn, conc, bump);
	// stroke relief (screen-space bump from the rock strokes' brightness)
	vec3 dpdx = dFdx(wpos);
	vec3 dpdy = dFdy(wpos);
	float bx = dFdx(bump) * stroke_bump_m;
	float by = dFdy(bump) * stroke_bump_m;
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	if (abs(det) > 1e-6) {
		vec3 grad = sign(det) * (bx * r1 + by * r2);
		n = normalize(abs(det) * n - grad);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	AO = m.b;
	AO_LIGHT_AFFECT = 0.2;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float low = valley_haze * (1.0 - smoothstep(0.0, valley_top, wpos.y));
	float t = 1.0 - exp(-dist * haze_density * (1.0 + low));
	FOG = vec4(mix(haze_near, haze_far, smoothstep(1500.0, 16000.0, dist)), t);
}
