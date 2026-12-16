// Mountain casting, stage 1: shape only. Plain grey, no textures.
// Heights come from a real DEM (assets/mountain_test/*.r16) as a float
// texture 0..1; the plane is displaced here, the normal is taken per pixel
// from the full-resolution heights so the light reads every ridge.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float height_m = 4000.0;
uniform float size_m = 20000.0;
uniform vec3 albedo = vec3(0.5);

vec3 hnormal(vec2 uv) {
	vec2 px = 1.0 / vec2(textureSize(hmap, 0));
	float s = size_m * px.x;
	float l = texture(hmap, uv - vec2(px.x, 0.0)).r;
	float r = texture(hmap, uv + vec2(px.x, 0.0)).r;
	float u = texture(hmap, uv - vec2(0.0, px.y)).r;
	float d = texture(hmap, uv + vec2(0.0, px.y)).r;
	return normalize(vec3((l - r) * height_m, 2.0 * s, (u - d) * height_m));
}

void vertex() {
	VERTEX.y += texture(hmap, UV).r * height_m;
	NORMAL = hnormal(UV);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(hnormal(UV), 0.0)).xyz);
	ALBEDO = albedo;
	ROUGHNESS = 1.0;
}
