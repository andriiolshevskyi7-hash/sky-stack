// Mountain casting: the far mountains around the near one (Copernicus
// GLO-30, 25 m, 40 x 40 km), grey, with the same light and haze. Inside the
// near square it sinks a little under the detailed mesh (whose skirt hides
// the step); its outer edge melts into the sky.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D nao : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float height_m = 4000.0;
uniform float size_m = 40000.0;
uniform float near_size_m = 10000.0;
uniform float sink_m = 60.0;
uniform vec3 grey_col : source_color = vec3(0.62, 0.62, 0.62);
uniform vec3 haze_near : source_color = vec3(0.56, 0.68, 0.86);
uniform vec3 haze_far : source_color = vec3(0.80, 0.86, 0.95);
uniform float haze_density = 0.00005;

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
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = grey_col;
	ROUGHNESS = 1.0;
	AO = m.b;
	AO_LIGHT_AFFECT = 0.25;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float t = 1.0 - exp(-dist * haze_density);
	float edge = smoothstep(0.38, 0.49, max(abs(uv.x - 0.5), abs(uv.y - 0.5)));
	FOG = vec4(mix(mix(haze_near, haze_far, smoothstep(2000.0, 18000.0, dist)), haze_far, edge), max(t, edge));
}
