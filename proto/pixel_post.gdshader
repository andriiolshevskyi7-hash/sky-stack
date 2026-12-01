// PROTOTYPE: the "painted pixel art" pass. The world is rendered small
// (~270-300 px high) and shown with crisp square pixels; colours get a
// gentle S-curve, warm highlights / cool shadows, more saturation, then are
// snapped to a limited number of tones per channel with a 4x4 ordered
// dither - the stippled gradients of hand-made pixel art.
shader_type canvas_item;

uniform sampler2D src : filter_nearest;
uniform vec2 low = vec2(480.0, 270.0);
uniform float levels = 15.0;
uniform float dither = 0.6;
uniform float sat = 1.15;
uniform float contrast = 0.3;

float bayer2(vec2 a) {
	a = floor(a);
	return fract(dot(a, vec2(0.5, a.y * 0.75)));
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}

vec3 vp_col(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
#endif
}

void fragment() {
	vec2 px = floor(UV * low);
	vec3 c = vp_col(texture(src, (px + 0.5) / low).rgb);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	c = mix(c, c * c * (3.0 - 2.0 * c), contrast);
	// split toning: cool shadows, warm highlights
	c += mix(vec3(-0.015, 0.0, 0.03), vec3(0.03, 0.015, -0.02), smoothstep(0.2, 0.8, l));
	c = clamp(c, 0.0, 1.0);
	float b = (bayer4(px) - 0.5) * dither;
	c = floor(c * (levels - 1.0) + 0.5 + b) / (levels - 1.0);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
