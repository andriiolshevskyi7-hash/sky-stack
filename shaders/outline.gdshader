// The dark contour (PROMPT_ART_DIRECTION 2.8): as on the concepts, a thin
// line of the palette's contour colour along the silhouettes of rocks,
// firs and ridges, where the depth jumps away behind a pixel (the near side
// of the jump gets the line). A full-screen quad in the world's low-res
// view: one pixel wide at the pixel art's own scale. The jump is found on
// the inverse depth, which runs straight across any flat face, so ground
// seen edge-on draws no lines.
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

global uniform sampler2D style_pal : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float strength = 0.65;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float inv_z(vec2 uv, mat4 ip) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return max(-v.w / v.z, 0.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	mat4 ip = INV_PROJECTION_MATRIX;
	float c = inv_z(SCREEN_UV, ip);
	float l = inv_z(SCREEN_UV - vec2(px.x, 0.0), ip);
	float r = inv_z(SCREEN_UV + vec2(px.x, 0.0), ip);
	float u = inv_z(SCREEN_UV - vec2(0.0, px.y), ip);
	float dn = inv_z(SCREEN_UV + vec2(0.0, px.y), ip);
	// (a neighbour much farther than the face's own run predicts: this pixel
	// is the near edge of a silhouette)
	float lx = max((c - l) - (r - c), (c - r) - (l - c));
	float ly = max((c - u) - (dn - c), (c - dn) - (u - c));
	float k = max(lx, ly) / max(c, 1e-7);
	float edge = smoothstep(0.12, 0.3, k);
	// (fainter far away: the far ridges keep a softer line)
	float dist = 1.0 / max(c, 1e-6);
	edge *= mix(1.0, 0.45, smoothstep(3000.0, 15000.0, dist));
	ALBEDO = texelFetch(style_pal, ivec2(28, 0), 0).rgb;
	ALPHA = edge * strength;
}
