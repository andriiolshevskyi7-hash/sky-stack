// Mountain casting on exact data (swissALTI3D, (c) swisstopo): the near
// mountain. Grey, light and haze as in stage 2A.
// The mesh is adaptively simplified from the 4 m grid and carries per-corner
// normals (edges sharper than 30 degrees stay hard). The baked map (from the
// full 2 m data) only adds what the mesh is too coarse for: its detail is the
// map minus a blurred copy of itself (~32 m), added on the mesh normal.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D nao : filter_linear_mipmap_anisotropic, repeat_disable;  // RGB: normal x, z, AO
uniform float near_size_m = 10000.0;
uniform float detail_gain = 1.0;
uniform float detail_lod = 3.0;
uniform vec3 grey_col : source_color = vec3(0.62, 0.62, 0.62);
uniform vec3 haze_near : source_color = vec3(0.56, 0.68, 0.86);
uniform vec3 haze_far : source_color = vec3(0.80, 0.86, 0.95);
uniform float haze_density = 0.00005;
uniform float fog_edge_m = 20000.0;  // the far square's half size: melts into the sky there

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
	vec3 nmesh = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 n = normalize(nmesh + (unpack_n(m.rg) - unpack_n(mb.rg)) * detail_gain);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = grey_col;
	ROUGHNESS = 1.0;
	AO = m.b;
	AO_LIGHT_AFFECT = 0.25;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float t = 1.0 - exp(-dist * haze_density);
	FOG = vec4(mix(haze_near, haze_far, smoothstep(2000.0, 18000.0, dist)), t);
}
