// Post-process INSIDE the low-res view: bloom of bright pixels, cloud fog,
// hit flash, then snapping to the shared 32-colour palette with ordered dither.
shader_type canvas_item;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D src : filter_nearest;
uniform sampler2D src_lin : filter_linear;
uniform sampler2D palette : filter_nearest;
uniform int palette_size = 32;
uniform float palette_mix = 1.0;
uniform float bloom = 0.9;
uniform float res_k = 1.0; // render height / 336: effects keep their screen size
// god rays: screen position of the sun (UV, may be off screen), strength,
// colour (the sun's, reddish at dusk)
uniform vec2 sun_uv = vec2(0.5, -1.0);
uniform float rays = 0.0;
uniform vec3 ray_col = vec3(1.0, 0.95, 0.85);
// heat haze behind nozzles: xy = screen UV, z = radius (UV of the height),
// w = strength
uniform vec4 haze[4];
uniform float threshold = 0.8;
uniform float fog = 0.0;
uniform float flash = 0.0;
uniform float dither_amount = 0.02;
uniform float contrast = 0.15;
uniform float vignette = 0.3;
uniform float grain = 0.25;
uniform float gblack = 0.0; // G-LOC: vision tunnels and greys out
uniform float gred = 0.0; // negative G: red-out
// painted pixel-art tone pass (map style): tones per channel (0 = off),
// ordered dither strength, saturation, S-curve
uniform float tone_levels = 0.0;
uniform float tone_dither = 0.6;
uniform float tone_sat = 1.12;
uniform float tone_contrast = 0.25;
// the concepts' grading (PROMPT_ART_DIRECTION 2.3): a 16^3 colour table
// (tools/make_grade_lut.py, slices of blue side by side: 256 x 16) built so
// the frame's tones and hues come near the zone concepts', `grade` its
// strength; then the style's own trims (free camera sliders): brightness,
// saturation, contrast, warmth
uniform sampler2D grade_lut : filter_linear, repeat_disable;
uniform float grade = 0.0;
uniform float st_bright = 0.0;
uniform float st_sat = 1.0;
uniform float st_contrast = 0.0;
uniform float st_warm = 0.0;
// the tone pass's cool shadows / warm highlights (off on the concept
// palette: no warm light)
uniform float tone_tint = 1.0;
uniform sampler2D cockpit_tex : filter_nearest; // 3D cockpit (premultiplied alpha)
uniform float cockpit_alpha = 0.0;

// Our colours are authored as display (sRGB) values. The Compatibility
// renderer writes them out as they are; the Vulkan renderers treat them as
// linear and sRGB-encode the 3D viewport, so undo that here.
vec3 vp_col(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
#endif
}

vec3 lut16(vec3 c) {
	c = clamp(c, 0.0, 1.0) * 15.0;
	float bz = floor(c.b);
	float fz = c.b - bz;
	vec2 uv = (vec2(c.r, c.g) + 0.5) / vec2(256.0, 16.0);
	vec3 a = texture(grade_lut, uv + vec2(bz / 16.0, 0.0)).rgb;
	vec3 b = texture(grade_lut, uv + vec2(min(bz + 1.0, 15.0) / 16.0, 0.0)).rgb;
	return mix(a, b, fz);
}

vec3 bright(vec2 uv) {
	vec3 c = vp_col(texture(src_lin, uv).rgb);
	float l = max(c.r, max(c.g, c.b));
	// warm saturated pixels (fire, engines, explosions) bloom a bit earlier
	float warm = clamp((c.r - c.b) * 1.6, 0.0, 1.0) * step(0.55, c.g);
	return c * max(smoothstep(threshold, 1.0, l), smoothstep(threshold - 0.1, 1.0, l) * warm);
}

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(src, 0));
	vec2 suv = UV;
	float aspect = px.y / px.x;
	for (int i = 0; i < 4; i++) {
		vec4 h = haze[i];
		if (h.w <= 0.0 || h.z <= 0.0) continue;
		vec2 d = (UV - h.xy) * vec2(aspect, 1.0);
		float r = length(d) / h.z;
		if (r < 1.0) {
			float w = sin(UV.y * 260.0 + TIME * 31.0 + float(i) * 1.7) * sin(UV.x * 190.0 * aspect - TIME * 24.0);
			suv += vec2(w, w * 0.6) * h.w * (1.0 - r) * (1.0 - r) * 0.0035;
		}
	}
	vec3 c = vp_col(texture(src, suv).rgb);
	vec3 b = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		b += bright(UV + d * 1.5 * res_k * px) * 0.10;
		b += bright(UV + d.yx * vec2(1.0, -1.0) * 3.5 * res_k * px) * 0.06;
		b += bright(UV + d * 6.0 * res_k * px) * 0.035;
	}
	c += b * bloom;
	if (rays > 0.001) {
		// light shafts: bright sky seen along the way to the sun, cut by
		// clouds, terrain and planes, smeared radially
		vec2 dv = (sun_uv - UV) / 14.0;
		vec2 uv = UV;
		float illum = 0.0;
		float wt = 1.0;
		float j = bayer4(FRAGCOORD.xy);
		uv += dv * j;
		for (int i = 0; i < 14; i++) {
			uv += dv;
			vec3 s = vp_col(texture(src_lin, clamp(uv, vec2(0.001), vec2(0.999))).rgb);
			float l = max(s.r, max(s.g, s.b));
			illum += smoothstep(0.82, 0.98, l) * wt;
			wt *= 0.93;
		}
		float fall = 1.0 - smoothstep(0.0, 0.9, distance(UV * vec2(1.6, 1.0), sun_uv * vec2(1.6, 1.0)));
		c += ray_col * illum / 14.0 * rays * fall;
	}
	float bay = bayer4(FRAGCOORD.xy);
	if (fog > 0.0) {
		c = mix(c, vec3(0.95, 0.97, 1.0) * max(ambient, vec3(0.35)), clamp(fog, 0.0, 1.0));
	}
	if (cockpit_alpha > 0.0) {
		vec4 k = texture(cockpit_tex, UV);
		k.rgb = vp_col(k.rgb / max(k.a, 0.001)) * k.a;
		c = c * (1.0 - k.a * cockpit_alpha) + k.rgb * cockpit_alpha;
	}
	if (flash > 0.0) {
		vec2 q = UV * 2.0 - 1.0;
		float vig = clamp(dot(q, q) * 0.7, 0.0, 1.0);
		c = mix(c, vec3(0.85, 0.12, 0.1), flash * vig);
	}
	// colour depth / contrast, darkened corners, film grain
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, 1.0 + contrast);
	c = (c - 0.5) * (1.0 + contrast * 0.8) + 0.5;
	vec2 vq = UV * 2.0 - 1.0;
	c *= 1.0 - vignette * 0.55 * smoothstep(0.35, 1.6, dot(vq, vq));
	c += (hash12(FRAGCOORD.xy + fract(TIME * 7.13) * vec2(91.7, 53.3)) - 0.5) * grain * 0.1;
	if (gblack > 0.0) {
		// grey-out first, then the tunnel closes in
		float r2 = dot(vq, vq);
		c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))), clamp(gblack * 1.6, 0.0, 1.0));
		c *= 1.0 - smoothstep(1.6 - gblack * 1.9, 2.0 - gblack * 1.9, r2) * clamp(gblack * 1.2, 0.0, 1.0);
		c *= 1.0 - gblack * gblack * 0.85;
	}
	if (gred > 0.0) {
		c = mix(c, vec3(0.55, 0.04, 0.03) * (0.4 + dot(c, vec3(0.33))), clamp(gred * 0.9, 0.0, 0.9));
	}
	if (palette_mix > 0.0) {
		vec3 cq = c + (bay - 0.5) * dither_amount;
		vec3 best = vec3(0.0);
		float bd = 1e9;
		for (int i = 0; i < palette_size; i++) {
			vec3 p = texelFetch(palette, ivec2(i, 0), 0).rgb;
			vec3 d = (cq - p) * vec3(0.30, 0.59, 0.11);
			float dd = dot(d, d) + dot(cq - p, cq - p) * 0.15;
			if (dd < bd) {
				bd = dd;
				best = p;
			}
		}
		c = mix(c, best, palette_mix);
	}
	if (grade > 0.0) c = mix(c, lut16(c), grade);
	c += st_bright;
	c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, st_sat);
	c = (c - 0.45) * (1.0 + st_contrast) + 0.45;
	c += vec3(0.06, 0.01, -0.06) * st_warm;
	if (tone_levels > 0.5 && max(harbour_summer, alpine_light) < 0.5) {
		float tl = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(tl), c, tone_sat);
		c = clamp(c, 0.0, 1.0);
		c = mix(c, c * c * (3.0 - 2.0 * c), tone_contrast);
		// cool shadows, warm highlights
		c += mix(vec3(-0.015, 0.0, 0.03), vec3(0.03, 0.015, -0.02), smoothstep(0.2, 0.8, tl)) * tone_tint;
		float tb = (bay - 0.5) * tone_dither;
		c = floor(clamp(c, 0.0, 1.0) * (tone_levels - 1.0) + 0.5 + tb) / (tone_levels - 1.0);
	}
	COLOR = vec4(c, 1.0);
}
