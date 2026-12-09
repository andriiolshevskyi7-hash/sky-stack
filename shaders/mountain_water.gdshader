// Rivers and lakes of the mountain map: the shared water shading (waves,
// sky / cloud reflections, sun path) plus a broad glittering path towards a
// low sun.
shader_type spatial;
render_mode unshaded;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float size = 36000.0;
uniform float water_y = 60.0;
// The Valdmark map's feature map: r = distance to the river's centre / 10 m,
// g = its half width / 4 m, b = open water (0 = frozen solid)
uniform bool has_feat = false;
uniform sampler2D feat : filter_linear, repeat_disable;
// The Valdmark river's ice: the user's pixel-art texture (1.5 m a texel),
// and the two landing fields (MAP_SPEC 14, 15: xz, xz), where it lies solid,
// level and calmer (its cracks and floes toned down)
uniform sampler2D tex_ice : filter_nearest_mipmap, repeat_enable;
uniform vec4 ice_fields = vec4(1e9);
const float ICE_TILE = 128.0 * 1.5;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Broken floes on the open water (zone_04): irregular cells (Voronoi,
// `cell` metres) with dark channels between them, `dens` of them holding
// a floe. x: inside a floe (0/1), y: the floe's own tone (0..1).
vec2 floes(vec2 p, float cell, float dens) {
	vec2 q = p / cell;
	vec2 i = floor(q);
	vec2 f = fract(q);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash12(i + g), hash12(i + g + 17.3)) * 0.8 + 0.1;
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = i + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float on = step(hash12(id + 5.1), dens) * step(0.07, d2 - d1);
	return vec2(on, hash12(id + 9.7));
}

void fragment() {
	// (the concept palette: the water's own tones, the painted sky in the
	// reflection, no sun glints or glare)
	vec3 body = palc(P_WATER + 1);
	vec3 dv = wpos - cam_pos;
	float dd = length(dv);
	vec3 vv = -dv / max(dd, 0.001);
	vec3 wn = water_normal(wpos.xz, dd, 0.5);
	float F = 0.02 + 0.98 * pow(1.0 - max(dot(wn, vv), 0.0), 5.0);
	vec3 rr = reflect(-vv, wn);
	rr.y = abs(rr.y) + 0.004;
	vec3 c = mix(body, mix(sky_refl(rr), palc(P_WATER + 2), 0.3), F * 0.8);
	float depth = water_y - texture(hmap, wpos.xz / size + 0.5).r;
	// open sea (deep water): steel blue-grey, a little lighter than the
	// river, with slow swell bands; the river stays dark
	float sea = smoothstep(60.0, 160.0, depth);
	c = mix(mix(c, palc(P_WATER), 0.45), mix(c, body, 0.3), sea);
	// shore ice: snowy shelves along the banks, broken floes drifting in
	// the open channel, cracks in the ice
	float px = length(fwidth(wpos.xz));
	// ice from the banks in towards an open channel down the middle
	vec2 AX = vec2(-0.5667, -0.8239);
	float va = dot(wpos.xz, AX);
	float dc = abs(-wpos.x * AX.y + wpos.z * AX.x - (1500.0 * sin(va / 3400.0) + 600.0 * sin(va / 1150.0 + 1.0)));
	float rw = 150.0 + 80.0 * sin(va / 1700.0);
	float open_w = rw * (0.22 + 0.16 * sin(va / 530.0) + 0.1 * hash12(floor(wpos.xz / 40.0)));
	if (has_feat) {
		vec4 fm = texture(feat, wpos.xz / size + 0.5);
		dc = fm.r * 2550.0;
		rw = max(fm.g * 1020.0, 1.0);
		// open water: a channel down the middle, as wide as `b` says
		open_w = rw * fm.b * (0.55 + 0.25 * sin(dot(wpos.xz, vec2(0.7, 0.7)) / 530.0) + 0.1 * hash12(floor(wpos.xz / 40.0)));
	}
	float ice = step(open_w, dc) * step(dc, rw * 1.7) * (1.0 - smoothstep(22.0, 40.0, depth)); // river ice only (shallow bed, not the sea)
	ice = max(ice, 1.0 - smoothstep(4.0, 7.0, depth)); // a rim of shore ice
	float in_river = step(dc, rw * 2.2);
	// (no square floes on the open water: they read as light squares by
	// the bridges)
	vec3 ice_col = mix(vec3(0.62, 0.7, 0.8), vec3(0.85, 0.89, 0.95), step(0.5, hash12(floor(wpos.xz / 7.0))));
	if (has_feat) {
		float calm = 1.0 - smoothstep(900.0, 1500.0, min(distance(wpos.xz, ice_fields.xy), distance(wpos.xz, ice_fields.zw)));
		// (the texture's average: its lowest mip)
		vec3 t = texture(tex_ice, wpos.xz / ICE_TILE).rgb;
		vec3 tm = textureLod(tex_ice, vec2(0.5), 7.0).rgb;
		ice_col = mix(t, mix(tm, t, 0.3), calm) * vec3(0.9, 0.93, 0.97); // greyer than the snow, so it reads from far off
		ice = mix(ice, step(dc, rw * 1.7), calm); // solid, no open channel or floes
	} else {
		float crack = step(abs(fract((wpos.x + wpos.z * 0.6) / 31.0) - 0.5), 0.03) * step(0.6, hash12(floor(wpos.xz / 31.0)));
		ice_col *= 1.0 - crack * 0.25 * step(px, 6.0);
	}
	// the ice in the palette's tones (flat: the half-lit to lit step), the
	// texture's detail up and down the ramp
	// broken floes in the open channel, denser towards the ice edge, the
	// channels between them dark; once a floe gets under ~2 pixels, the
	// water's average with them
	if (has_feat && ice < 0.5 && dc < rw * 1.7 && depth < 70.0) {
		float edge_k = clamp(dc / max(open_w, 1.0), 0.0, 1.0);
		// (zone_04: mostly light floes, the dark water only in narrow
		// channels between them, a few wider leads in the middle)
		float dens = 0.72 + 0.26 * edge_k;
		// (big enough to read from the air: zone_04's floes, 70..120 m)
		float cell = 70.0 + 50.0 * hash12(floor(wpos.xz / 900.0));
		vec2 fl = floes(wpos.xz + 60.0 * vec2(sin(wpos.z / 170.0), cos(wpos.x / 210.0)), cell, dens);
		float far_f = smoothstep(cell * 0.12, cell * 0.3, px);
		float on = mix(fl.x, dens * 0.85, far_f);
		ice = max(ice, on);
		ice_col = mix(ice_col, vec3(0.8 + 0.18 * mix(fl.y, 0.5, far_f)), on);
	}
	float il = dot(ice_col, vec3(0.3, 0.59, 0.11));
	vec3 lit_ice = tone(P_ICE, 2.2 + clamp((il - 0.62) * 5.0, -1.2, 0.8));
	c = mix(c, lit_ice, ice);
	ALBEDO = fogged(c, wpos);
}
