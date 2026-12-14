// Rivers and lakes of the mountain map: the shared water shading (waves,
// sky / cloud reflections, sun path) plus a broad glittering path towards a
// low sun.
shader_type spatial;
render_mode unshaded;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/painted_horizon.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float size = 36000.0;
// The Valdmark map's feature map: r = distance to the river's centre / 10 m,
// g = its half width / 4 m, b = open water (0 = frozen solid)
uniform bool has_feat = false;
uniform vec4 berths[2];
uniform sampler2D feat : filter_linear, repeat_disable;
// The Valdmark river's ice: the user's pixel-art texture (1.5 m a texel),
// and the two landing fields (MAP_SPEC 14, 15: xz, xz), where it lies solid,
// level and calmer (its cracks and floes toned down)
uniform sampler2D tex_ice : filter_linear_mipmap, repeat_enable;
uniform vec4 ice_fields = vec4(1e9);
const float ICE_TILE = 128.0 * 1.5;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Broken floes on the open water (zone_04): Voronoi cells (`cell`
// metres), a floe in `dens` of them, rounded (the cell's polygon cut by a
// circle round its point) with ragged edges (the point warped by a small
// noise first), `gap` (cell units) of dark water between neighbours.
// x: inside a floe (0/1), y: the floe's own tone (0..1).
float vn2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 floes(vec2 p, float cell, float dens, float gap) {
	vec2 q = p / cell;
	q += 0.12 * vec2(vn2(q * 3.1) - 0.5, vn2(q * 3.1 + 7.7) - 0.5) + 0.05 * vec2(vn2(q * 9.0) - 0.5, vn2(q * 9.0 + 3.3) - 0.5);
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
	float r = 0.42 + 0.2 * hash12(id + 2.3);
	float on = step(hash12(id + 5.1), dens) * step(gap, d2 - d1) * step(d1, r);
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
	float depth = wpos.y - texture(hmap, wpos.xz / size + 0.5).r;
	// open sea (deep water): steel blue-grey, a little lighter than the
	// river, with slow swell bands; the river stays dark
	float sea = smoothstep(60.0, 160.0, depth);
	c = mix(mix(c, palc(P_WATER), 0.45), mix(c, body, 0.3), sea);
	// shore ice: snowy shelves along the banks, broken floes drifting in
	// the open channel, cracks in the ice
	float px = length(fwidth(wpos.xz));
	float ice = 0.;
	vec3 ice_col = vec3(0.);
	if (alpine_light < .5) {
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
		ice = step(open_w, dc) * step(dc, rw * 1.7) * (1.0 - smoothstep(22.0, 40.0, depth)); // river ice only (shallow bed, not the sea)
		// (the feature map: how far from the open lead to the solid ice, 0..1,
		// its edge wandering - no oval)
		float fl_t = 1.0;
		if (has_feat) {
			float ow = max(open_w, rw * 0.32) * (0.55 + 0.9 * vn2(wpos.xz / 650.0));
			fl_t = smoothstep(0.1, 2.6, dc / max(ow, 1.0));
			// more open patches along the whole river (not one oval), and the
			// solid ice breaking up into packed floes at its edge
			float pol = smoothstep(0.58, 0.82, vn2(wpos.xz / 760.0 + 11.0)) * step(dc, rw * 1.3);
			fl_t = min(fl_t, 1.0 - 0.9 * pol);
			fl_t = min(fl_t, 0.97 + step(0.45, vn2(wpos.xz / 260.0 + 3.0)));
			ice = step(0.999, fl_t) * step(dc, rw * 1.7) * (1.0 - smoothstep(22.0, 40.0, depth));
		}
		ice = max(ice, 1.0 - smoothstep(4.0, 7.0, depth)); // a rim of shore ice
		float in_river = step(dc, rw * 2.2);
		// (no square floes on the open water: they read as light squares by
		// the bridges)
		ice_col = mix(vec3(0.62, 0.7, 0.8), vec3(0.85, 0.89, 0.95), smoothstep(.24,.76,vn2(wpos.xz / vec2(15.,7.))));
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
		// broken floes (zone_04): from the solid ice at the banks to the open
		// water, the floes ever smaller and fewer, the dark leads between them
		// ever wider - not one oval of floes; big and small floes mixed; once
		// a floe gets under ~2 pixels, the water's average with them
		if (has_feat && ice < 0.5 && dc < rw * 1.7 && depth < 70.0 && fl_t < 1.0) {
			float k = fl_t; // 0 open water .. 1 solid ice
			// Fixed world-space cells keep floes compact far from the origin.
			float cb = 78.0;
			float cs = 26.0;
			vec2 wp = wpos.xz + 23.0 * vec2(sin(wpos.z / 170.0), cos(wpos.x / 210.0));
			wp += 3.0 * (vn2(floor(wpos.xz / 2.0) / 5.0) - 0.5);
			vec2 fb = floes(wp, cb, mix(0.59, 0.98, k), mix(0.11, 0.02, k));
			vec2 fs = floes(wp + 37.0, cs, mix(0.5, 0.85, k), mix(0.22, 0.06, k));
			// (each size faded to its own average once under ~2 pixels: the
			// big floes still read from high up)
			float far_b = smoothstep(cb * 0.12, cb * 0.38, px);
			float far_s = smoothstep(cs * 0.12, cs * 0.3, px);
			float on_b = mix(fb.x, mix(0.3, 0.8, k), far_b);
			float on_s = mix(fs.x, mix(0.2, 0.6, k), far_s);
			float on = max(on_b, on_s * (1.0 - on_b));
			vec2 fl = on_b > 0.5 ? fb : fs;
			float far_f = fb.x > 0.5 ? far_b : far_s;
			ice = max(ice, on);
			ice_col = mix(ice_col, vec3(0.8 + 0.18 * mix(fl.y, 0.5, far_f)), on);
		}
	}
	// Broken ice at the edges of the liman. Leave the berths clear.
	vec2 port = wpos.xz - vec2(-10240.0, 5120.0);
	float bay = has_feat ? 1.0 - smoothstep(860.0, 1680.0, length(port)) : 0.0;
	float hull_shadow = 0.0;
	float reef_foam = 0.0;
	float frost = 0.0;
	if (bay > 0.0) {
		// Broken contact shadows and foam around the two stationary hulls.
		float nearest = 1e4;
		for (int i = 0; i < 2; i++) {
			vec4 berth = berths[i];
			vec2 local = (port - berth.xy) / berth.z;
			vec2 axis = vec2(sin(berth.w), cos(berth.w));
			float z = dot(local, axis);
			float x = abs(dot(local, vec2(axis.y, -axis.x)));
			float width = 16.0 - max(0.0, -z - 66.0) * 0.29 - max(0.0, z - 58.0) * 0.34;
			nearest = min(nearest, max(x - width, abs(z) - 100.0));
		}
		if (alpine_light < .5) {
			float margin = max(smoothstep(205.0, 446.0, port.y), 1.0 - smoothstep(-282.0, -105.0, port.x));
			margin *= smoothstep(8.0, 54.0, nearest);
			vec2 broken = port + vec2(3.0, 4.0) * vn2(floor(port) / 8.0);
			vec2 pack = floes(broken, 42.0, margin * 0.96, 0.09);
			float chips = floes(broken + 7.0, 13.0, margin * 0.56, 0.15).x;
			pack.x = max(pack.x, chips * (1.0 - smoothstep(2.0, 6.0, px)));
			frost = pack.x * bay * smoothstep(0.13, 0.56, margin) * (1.0 - smoothstep(7.0, 23.0, px));
			ice = max(ice, frost);
		}
		c = mix(c, vec3(0.16, 0.22, 0.34), 0.54 * bay * (1.0 - night));
		float chop = vn2(port / vec2(2.4, 1.0) + vec2(TIME * 0.45, 0.0));
		float reef = length(port - vec2(124.0, -425.0));
		float wash = 1.0 - smoothstep(0.0, 9.0, abs(reef - 63.0 - 8.0 * chop));
		c += vec3(0.5, 0.57, 0.68) * wash * step(0.43, chop) * (1.0 - night);
		float shadow = 1.0 - smoothstep(0.0, 21.0, nearest + chop * 6.0);
		hull_shadow = shadow;
		reef_foam = wash * step(0.43, chop);
		c *= 1.0 - 0.52 * shadow;
		c += vec3(0.47, 0.56, 0.68) * step(0.54, chop) * (1.0 - smoothstep(0.8, 4.8, abs(nearest))) * (1.0 - night);
	}
	float il = dot(ice_col, vec3(0.3, 0.59, 0.11));
	vec3 lit_ice = tone(P_ICE, 2.2 + clamp((il - 0.62) * 5.0, -1.2, 0.8));
	if (has_feat) {
		// Broken bands of reflected sunset, with a bright lip on the ice.
		float low = smoothstep(0.0, 0.055, sun_dir.y) * (1.0 - smoothstep(0.15, 0.38, sun_dir.y));
		float glint = dot(normalize(dv.xz + vec2(0.001)), normalize(sun_dir.xz));
		float trail = smoothstep(0.945, 1.0, glint + 0.019 * (hash12(floor(wpos.xz / vec2(3.0, 12.0))) - 0.5));
		// Elongate each moving highlight across the sun path. Keep the
		// waves in world space and fade unresolved glints into their mean.
		float sheen = low * trail * (1.0 - overcast);
		if (sheen > 0.0) {
			vec2 axis = normalize(sun_dir.xz);
			vec2 strip = vec2(dot(wpos.xz, vec2(axis.y,-axis.x)), dot(wpos.xz,axis));
			vec2 scale = vec2(12.0, 3.2);
			float wave = vn2(strip / scale + vec2(0.0, TIME * 0.48));
			float crest = mix(smoothstep(0.45,0.73,wave), 0.34, smoothstep(2.0, 9.0, px));
			float flash = crest * smoothstep(0.96,1.0,glint);
			vec3 copper = mix(vec3(0.89,0.40,0.35), vec3(1.0,0.88,0.63), flash);
			c = mix(c, copper, sheen * (0.29 + 0.70 * flash));
		}
		lit_ice *= 0.79 + 0.24 * texture(tex_ice, wpos.xz / ICE_TILE).r;
		lit_ice = mix(lit_ice, vec3(1.0, 0.77, 0.68), 0.42 * low * trail * (1.0 - overcast));
		lit_ice += vec3(0.15, 0.14, 0.15) * min(1.0, fwidth(ice));
	}
	if (bay > 0.0) {
		// Blue-grey undersides, lavender top planes and white chipped lips.
		float fissure = texture(tex_ice, port / 97.0).r;
		float chip = vn2(port / 3.125);
		float value = clamp((fissure - 0.5) * 1.25 + chip * 0.53, 0.0, 1.0);
		vec3 sheet = mix(vec3(0.48,0.54,0.76),vec3(0.86,0.88,1.0),value);
		sheet += vec3(0.16,0.15,0.12) * min(1.0, fwidth(frost));
		lit_ice = mix(lit_ice, sheet, bay * (1.0 - night) * 0.86);
		float haze_band = smoothstep(380.0, 1510.0, dd);
		vec3 channel = mix(vec3(0.16,0.226,0.35), vec3(0.34,0.41,0.61),haze_band);
		c = mix(c, channel, bay * (1.0-night) * (0.4 + overcast * 0.24));
	}
	c = mix(c, lit_ice, ice*(1.-alpine_light));
	if (alpine_light > 0.0) {
		float shoal = 1.0 - smoothstep(1.0, 32.0, depth);
		shoal *= 0.28 + 0.72 * vn2(port / 120.0);
		float surf = vn2(port / vec2(12.0, 3.2) + TIME*vec2(0.13,0.25));
		vec3 blue = mix(vec3(0.015,0.47,0.68), vec3(0.02,0.35,0.71), smoothstep(200.0,1550.0,dd));
		vec3 sea_col = mix(blue, vec3(0.04,0.87,0.71), shoal);
		sea_col += (floor(surf * 5.0) - 2.0) * vec3(0.01,0.028,0.032);
		float foam = 1.0 - smoothstep(0.5, 2.5, depth - 3.0*surf);
		sea_col = mix(sea_col, vec3(0.85,1.0,0.97), foam);
		sea_col *= 1.0 - 0.55 * hull_shadow;
		sea_col += vec3(0.56,0.68,0.69) * reef_foam;
		// The Siver is greener and more sheltered than the open sea.
		float inland = (1.-smoothstep(2600.,4300.,abs(wpos.z)))*smoothstep(-5300.,-2200.,wpos.x);
		vec3 river = mix(vec3(.09,.36,.49),vec3(.20,.67,.57),shoal);
		river += (floor(surf*5.)-2.)*vec3(.014,.025,.02);
		river = mix(river,vec3(.70,.84,.68),foam*.39);
		sea_col = mix(sea_col,river,inland);
		// Broken bands of cloud reflected across the surf. Let shallow
		// water keep its turquoise hue and preserve the painted whitecaps.
		if (gfx_quality >= .5 && sun_dir.y > .10) {
			vec3 sky = horizon_paint(rr);
			float fresnel = .14 + .56 * pow(clamp(1.-vv.y,.0,1.),3.);
			float surface = (1.-foam)*(1.-.55*shoal)*(1.-.36*inland)*(1.-hull_shadow);
			sea_col = mix(sea_col,sky,surface*fresnel*clear_day());
			float flash = smoothstep(.989,.9998,dot(rr,sun_dir));
			sea_col += vec3(1.,.91,.6)*flash*surface*clear_day()*smoothstep(.36,.65,surf);
		}
		c = mix(c,summer_lit(sea_col),alpine_light*(.38+.62*clear_day()));
		ice *= 1.0 - alpine_light;
	}
	// the haze by the depth along the view (its steps in straight bands
	// across the water, as a painted sea: the screen's tone steps, post
	// `tone_levels`, drew the ray-length haze as rings round the camera),
	// and now and then a faint short stroke a tone lighter along them
	vec3 fwd = -normalize(INV_VIEW_MATRIX[2].xyz);
	c = fogged_qd(c, wpos, 0.0, max(dot(wpos - cam_pos, fwd), 1.0));
	float lv = exp2(ceil(log2(max(px * 1.2, 1.5))));
	vec2 cs = vec2(lv * 10.0, lv);
	// (along whichever world axis lies across the view)
	vec2 sp = abs(fwd.z) > abs(fwd.x) ? wpos.xz : wpos.zx;
	float row = floor(sp.y / cs.y);
	vec2 ci = vec2(floor(sp.x / cs.x + hash12(vec2(row, lv))), row);
	c += step(0.86, hash12(ci + lv * 0.37)) * 0.022 * (1.0 - ice);
	if (bay > 0.0) {
		vec2 bands = vec2(dot(port, vec2(0.86, 0.51)), dot(port, vec2(-0.51, 0.86)));
		// Short, broken wind streaks in two scales. Warp the rows to
		// avoid a regular grid when looking along the shore.
		vec2 wind = bands + vec2(TIME * 0.7, TIME * 0.21);
		wind.y += 4.5 * vn2(bands / vec2(24.0, 13.0));
		float ripple = vn2(wind / vec2(5.2, 1.55));
		float fleck = vn2(wind / vec2(1.7, 0.76) + 12.0);
		float crest = step(0.71 + alpine_light * 0.065, ripple * 0.72 + fleck * 0.28);
		float soft = (floor(5.0 * ripple) - 2.0) * 0.016;
		c += bay * (1.0 - ice) * (soft + crest * (0.103 + step(0.78, fleck)*0.12)) * vec3(0.76, 0.93, 1.0);
		c += alpine_light * clear_day() * crest * vec3(0.95,0.84,0.58) * smoothstep(0.63,0.92,fleck);
		float dusk = max(night, 1.0 - smoothstep(0.1, 0.32, sun_dir.y));
		// Glints stretch along the sightline to the beacon and quay lamps.
		vec2 ray = normalize(dv.xz + vec2(0.001));
		float shine = 0.0;
		for (int i = 0; i < 5; i++) {
			vec2 lamp = i == 0 ? vec2(124.0, -425.0) : vec2(450.0, -403.0 + 180.0 * float(i-1));
			vec2 delta = lamp - port;
			float along = dot(delta, ray);
			float cross_ray = abs(dot(delta, vec2(ray.y, -ray.x)));
			shine += step(0.0, along) * (1.0 - smoothstep(0.0, 20.0, cross_ray)) * (1.0 - smoothstep(0.0, i == 0 ? 420.0 : 215.0, along));
		}
		c += bay * (1.0 - ice) * (vec3(1.0, 0.73, 0.42) * shine * dusk * step(0.48, fleck) * 0.82);
	}
	ALBEDO = c;
}
