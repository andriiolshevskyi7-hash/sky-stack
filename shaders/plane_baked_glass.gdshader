// Canopy of the baked planes: the frames (opaque in the paint atlas alpha)
// lit like the airframe, the glass see-through, reflecting the sky more at
// grazing angles, a hard sun glint.
shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_opaque;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D paint : filter_linear_mipmap, repeat_disable;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(paint, UV);
	float frame = smoothstep(0.6, 0.9, t.a);
	vec3 n = normalize(wn);
	vec3 v = normalize(cam_pos - wpos);
	vec3 sd = normalize(sun_dir);
	vec3 r = reflect(-v, n);
	float f = 0.1 + 0.6 * pow(1.0 - max(dot(n, v), 0.0), 3.0);
	vec3 glass = mix(vec3(0.05, 0.08, 0.09), sky_refl(r) * 0.9, f);
	float glint = pow(max(dot(r, sd), 0.0), 200.0) * 3.0 * (1.0 - night);
	float ndl = max(dot(n, sd), 0.0);
	vec3 fr = t.rgb * (mix(fog_low, fog_color, 0.6) * 0.55 + sun_col * smoothstep(0.0, 0.2, ndl) * 0.9 * (1.0 - night));
	vec3 col = mix(glass + sun_col * glint, fr, frame);
	ALBEDO = fogged(col, wpos);
	ALPHA = clamp(mix(0.3 + f * 0.6 + glint, 1.0, frame), 0.0, 1.0);
}
