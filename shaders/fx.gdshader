// Pixel particles / bullets: camera-facing squares from a MultiMesh.
// INSTANCE_CUSTOM.x = size in world units, .y = style: 0 square, 1 smoke
// ball (round, lit from the sun side, soft dithered edge), 2 fire ball (hot
// white-yellow core that blooms). Alpha-blended (smoke balls with lumpy
// soft edges); unsorted, which dark smoke and fire hide well.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

#include "res://shaders/common.gdshaderinc"

varying float style;
varying float seed;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= INSTANCE_CUSTOM.x;
	style = INSTANCE_CUSTOM.y;
	seed = fract(MODEL_MATRIX[3].x * 0.0137 + MODEL_MATRIX[3].z * 0.0091);
}

void fragment() {
	float a = COLOR.a;
	vec3 col = COLOR.rgb;
	if (style > 0.5) {
		vec2 d = UV * 2.0 - 1.0;
		float lump = texture(water_nrm, UV * 0.5 + seed).b;
		float r2 = dot(d, d) + (lump - 0.5) * 0.35;
		if (r2 > 1.0) discard;
		vec3 n = vec3(d.x, -d.y, sqrt(1.0 - r2));
		if (style < 1.5) {
			// smoke: lit from above / the sun side, darker underneath, soft rim
			float l = 0.62 + 0.45 * dot(n, normalize(vec3(-0.35, 0.75, 0.55)));
			col *= mix(vec3(0.75, 0.8, 0.95), vec3(1.08, 1.04, 0.98), clamp(l, 0.0, 1.0)) * l;
			a *= 1.0 - r2 * r2 * 0.8;
		} else {
			// fire: white-yellow core, orange edge
			col = mix(vec3(1.0, 0.97, 0.78), col, smoothstep(0.0, 0.7, r2));
			a *= 1.0 - r2 * 0.4;
		}
	}
	if (a < 0.02) discard;
	ALPHA = clamp(a, 0.0, 1.0);
	ALBEDO = col;
}
