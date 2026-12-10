// The airfield's buildings (AirfieldKit): the sheet's colours, light in
// the world's three hard steps (the lit face warm, the shaded cold), every
// colour carried into the state's palette (dawn .. night) by the snow's lit
// tone; snow on the roofs and the tops of things in a ragged pixel pattern;
// windows and lamps dark by day, warm at dusk and night (`lights`), the
// mast's lights red. COLOR.a the material (AirfieldKit.PLAIN .. BAG), UV
// its pattern's coordinate.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

// 0 dark windows .. 1 lit (Airfield: dusk and night, off for a blackout)
uniform float lights = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (dot(n, cam_pos - wpos) < 0.0) n = -n;
	float m = COLOR.a;
	vec3 base = COLOR.rgb;
	vec2 uv = UV;
	// the patterns
	if (m > 0.85 && m < 0.95) {
		// corrugation: a dark rib every 2.6
		if (fract(uv.x / 2.6) < 0.2) base *= 0.82;
	} else if (m > 0.25 && m < 0.35) {
		if (fract(uv.x / 1.6) < 0.16) base *= 0.78;
	} else if (m > 0.15 && m < 0.25) {
		// chain-link: two sets of wires
		float a = fract((uv.x + uv.y) / 1.1);
		float b2 = fract((uv.x - uv.y) / 1.1);
		if (min(a, b2) > 0.14 && uv.y > 0.3 && uv.y < 4.7) discard;
		base *= 0.7;
	} else if (m < 0.15) {
		// sandbags: a darker seam along the bottom and the ends
		if (uv.y < 0.22 || abs(uv.x) > 0.0 && fract(uv.x * 0.5 + 0.5) < 0.04) base *= 0.82;
	}
	vec3 ld = light_dir();
	float b = steps3(max(dot(n, ld), 0.0) * light_strength() + 0.08);
	// the state's palette: its snow's lit tone over the day palette's
	vec3 st = palc(P_SNOW + 3) / vec3(0.86, 0.86, 0.96);
	vec3 col = b > 1.5 ? base * 1.06 * light_tint() : (b > 0.5 ? base * 0.86 : base * 0.62 * vec3(0.84, 0.9, 1.12));
	col *= st;
	// snow: on what faces up, in ragged pixels (0.7 m), more on the flat
	// roofs than on the arches' flanks
	bool can_snow = m > 0.75 || m < 0.15 || (m > 0.95 && n.y > 0.9);
	if (can_snow && n.y > 0.35) {
		vec2 q = floor(wpos.xz / 0.7 + vec2(wpos.y * 0.37, 0.0));
		float nz = 0.65 * vn(wpos.xz / 5.0 + wpos.y * 0.2) + 0.35 * h21(q);
		float need = m > 0.75 && m < 0.85 ? 0.22 : (n.y > 0.85 ? 0.38 : mix(0.78, 0.5, (n.y - 0.35) / 0.5));
		if (nz > need) col = tone(P_SNOW, 0.85 + b * 0.8);
	}
	// windows and lamps
	if (m > 0.55 && m < 0.65) {
		vec3 dark = vec3(0.2, 0.22, 0.32) * st * (b > 0.5 ? 1.15 : 0.9);
		col = mix(dark, palc(P_LAMP) * 1.05, lights);
	} else if (m > 0.45 && m < 0.55) {
		col = mix(vec3(0.3, 0.3, 0.38) * st, palc(P_LAMP) * 1.25, lights);
	} else if (m > 0.35 && m < 0.45) {
		col = mix(base * st, vec3(1.0, 0.25, 0.18), max(lights, night));
	}
	ALBEDO = fogged(col, wpos);
}
