// The airfield's buildings (AirfieldKit): the sheet's colours, light in
// the world's three hard steps (the lit face warm, the shaded cold), every
// colour carried into the state's palette (dawn .. night) by the snow's lit
// tone; snow on the roofs and the tops of things in a ragged pixel pattern;
// windows and lamps dark by day, warm at dusk and night (`lights`), the
// mast's lights red. COLOR.a the material (AirfieldKit.PLAIN .. BAG), UV
// its pattern's coordinate.
// The buildings drawn on the sheet carry its drawings (AirfieldKit.TEX,
// AirfieldKit.material): the front view projected on the faces turned
// to the front and back, the side view on those turned to the sides (an
// arch shed's whole curved shell), the front view's roof rows laid over a
// flat roof; nearest, the sheet's pixels. The drawing's alpha: 1 itself,
// 0.5 a lit window or lamp (dark by day, as drawn at dusk and night), 0
// not drawn there (the plain colours instead).
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

// 0 dark windows .. 1 lit (Airfield: dusk and night, off for a blackout)
uniform float lights = 0.0;
uniform bool port_lights = false;
uniform sampler2D port_cliff : filter_linear_mipmap, repeat_enable;
uniform sampler2D facade : filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_f : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_s : source_color, filter_linear_mipmap, repeat_disable;
// the drawings' left edge, top (model units), width, height; the side's
// left edge on +z
uniform vec4 f_map = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 s_map = vec4(0.0, 0.0, 1.0, 1.0);
// an arch shed's side view: the span its shell is drawn whole over
uniform vec2 s_clip = vec2(0.0, 1.0);
// 0 no drawings, 1 a block, 2 an arch shed
uniform int mode = 0;
// a flat roof: its front and back z, the front view's rows (0..1) there
uniform vec4 roof = vec4(0.0);
// or the sheet's flat roof seen from above (AirfieldKit: the garage's),
// laid once over the roof (this size, centred on the origin)
uniform sampler2D tex_r : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 r_tile = vec2(0.0);
// an arch shed: its half width, wall, height (its shell's crown takes the
// side view's top rows by the arch's angle, not its height)
uniform vec3 arch = vec3(0.0);
// the props atlas (crates, barrels, the windsock: AirfieldKit.ATLAS), at
// the faces' UV, for AirfieldKit.TEXP and TEXN
uniform sampler2D tex_p : source_color, filter_linear_mipmap, repeat_disable;

varying vec3 wpos;
varying vec3 lp;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX;
}

// the sheet's drawing on this face, or alpha 0
vec4 drawing(vec3 an, float m, vec2 buv) {
	if (mode == 3) {
		// sandbags: one bag of the sheet's on each bag's faces (UV.x along
		// it, UV.y up; f_map.zw the bag's length and height)
		// (UV.x -0.5..0.5 along the bag, UV.y 0..1 up + 8 x its variant:
		// the atlas's six bags side by side)
		if (m > 0.15 || m < 0.075 || an.y > 0.75) return vec4(0.0);
		float vr = floor(buv.y / 8.0);
		float bu = (clamp(buv.x + 0.5, 0.01, 0.99) + vr) / 6.0;
		return texture(tex_f, vec2(bu, clamp(1.0 - (buv.y - vr * 8.0), 0.03, 0.97)));
	}
	if (mode == 4) {
		// a vehicle: the side view on its sides, the top view from above
		// (f_map: the top view's), its front and back plain
		vec2 q;
		if (an.y > 0.6) {
			q = vec2((f_map.x - lp.z) / f_map.z, (lp.x - f_map.y) / f_map.w);
			if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return vec4(0.0);
			return texture(tex_f, q);
		}
		if (an.x < an.z) return vec4(0.0);
		q = vec2((s_map.x - lp.z) / s_map.z, (s_map.y - lp.y) / s_map.w);
		if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return vec4(0.0);
		return texture(tex_s, q);
	}
	if (mode == 0 || m < 0.075 || (m > 0.15 && m < 0.25) || (m > 0.35 && m < 0.45) || (m > 0.65 && m < 0.75)) return vec4(0.0);
	vec2 uv;
	bool front;
	if (an.y > 0.75 && mode == 1) {
		if (r_tile.x > 0.0) {
			return texture(tex_r, clamp(lp.xz / r_tile + 0.5, 0.0, 1.0));
		}
		if (roof.x == roof.y) return vec4(0.0);
		uv = vec2((lp.x - f_map.x) / f_map.z, mix(roof.z, roof.w, clamp((roof.x - lp.z) / (roof.x - roof.y), 0.0, 1.0)));
		return texture(tex_f, uv);
	}
	front = mode == 2 ? an.z > 0.7 : an.z >= an.x;
	vec4 t;
	if (front) {
		uv = vec2(((lp.z >= 0.0 ? lp.x : -lp.x) - f_map.x) / f_map.z, (f_map.y - lp.y) / f_map.w);
		t = texture(tex_f, uv);
	} else {
		float yy = lp.y;
		if (mode == 2 && arch.x > 0.0) {
			// the crown: the rows by the angle round the arch (else its top
			// rows stretched over the whole crown)
			float sa = clamp((lp.y - arch.y) / (arch.z - arch.y), 0.0, 1.0);
			if (sa > 0.7) {
				float a = atan(sa, abs(lp.x) / arch.x);
				float a0 = asin(0.7);
				yy = arch.y + (arch.z - arch.y) * mix(0.7, 1.0, clamp((a - a0) / (PI * 0.5 - a0), 0.0, 1.0));
			}
		}
		uv = vec2((s_map.x - (lp.x >= 0.0 ? lp.z : -lp.z)) / s_map.z, (s_map.y - yy) / s_map.w);
		// (an arch's crown: not the drawing's dark outline over its top)
		// (nor its rounded ends' transparent corners)
		if (mode == 2) {
			uv.y = max(uv.y, 6.0 / float(textureSize(tex_s, 0).y));
			uv.x = clamp(uv.x, s_clip.x, s_clip.y);
		} else if (uv.x > s_clip.y || uv.x < s_clip.x) {
			// (a porch or step past the wall: the wall's corner reflected,
			// not a blank face)
			uv.x = uv.x > s_clip.y ? max(2.0 * s_clip.y - uv.x, s_clip.x) : min(2.0 * s_clip.x - uv.x, s_clip.y);
			uv.y = clamp(uv.y, 0.0, 1.0);
		}
		t = texture(tex_s, uv);
	}
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
	return t;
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
	float illumination = port_lights ? max(night, 1.0 - smoothstep(0.1, 0.32, sun_dir.y)) : lights;
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (dot(n, cam_pos - wpos) < 0.0) n = -n;
	float m = COLOR.a;
	vec3 base = COLOR.rgb;
	vec2 uv = UV;
	// the patterns
	if (m > 0.85 && m < 0.95) {
		// corrugation: a dark rib every 2.6
		if (fract(uv.x / 2.6) < 0.2) base *= 0.82;
	} else if ((m > 0.25 && m < 0.35) || (m > 0.65 && m < 0.75)) {
		if (fract(uv.x / 1.6) < 0.16) base *= 0.78;
	} else if (m > 0.15 && m < 0.25) {
		// chain-link: two sets of wires
		float a = fract((uv.x + uv.y) / 1.8);
		float b2 = fract((uv.x - uv.y) / 1.8);
		if (min(a, b2) > 0.12 && uv.y > 0.3 && uv.y < 11.6) discard;
		base *= 0.7;
	} else if (m < 0.15 && m > 0.075) {
		// sandbags: a darker seam along the bottom and the ends
		if (uv.y < 0.22 || abs(uv.x) > 0.0 && fract(uv.x * 0.5 + 0.5) < 0.04) base *= 0.82;
	}
	vec3 ld = light_dir();
	float b = 2.*smoothstep(-.24,.91,dot(n,ld)*light_strength());
	// the state's palette: its snow's lit tone over the day palette's
	vec3 st = palc(P_SNOW + 3) / vec3(0.86, 0.86, 0.96);
	vec3 col = b > 1.5 ? base * 1.06 * light_tint() : (b > 0.5 ? base * 0.86 : base * 0.62 * vec3(0.84, 0.9, 1.12));
	col *= st;
	// snow: on what faces up, in ragged pixels (0.7 m), more on the flat
	// roofs than on the arches' flanks
	// (the props atlas: snow on the crates' tops, not on the windsock)
	bool snowed = false;
	bool can_snow = m > 0.75 || (m < 0.15 && m > 0.04) || (m > 0.95 && n.y > 0.9);
	if (can_snow && n.y > 0.35) {
		vec2 q = floor(wpos.xz / 0.7 + vec2(wpos.y * 0.37, 0.0));
		float nz = 0.65 * vn(wpos.xz / 5.0 + wpos.y * 0.2) + 0.35 * h21(q);
		float need = m > 0.75 && m < 0.85 ? 0.22 : (n.y > 0.85 ? 0.38 : mix(0.78, 0.5, (n.y - 0.35) / 0.5));
		// (the sandbags: a little snow on their tops, as the sheet's)
		if (m < 0.15 && m > 0.075) need = 0.62;
		if (nz > need) {
			col = tone(P_SNOW, 0.85 + b * 0.8);
			snowed = true;
		}
	}
	// windows and lamps
	if (m > 0.55 && m < 0.65) {
		vec3 dark = vec3(0.2, 0.22, 0.32) * st * (b > 0.5 ? 1.15 : 0.9);
		col = mix(dark, palc(P_LAMP) * 1.05, illumination);
	} else if (m > 0.45 && m < 0.55) {
		col = mix(vec3(0.3, 0.3, 0.38) * st, palc(P_LAMP) * 1.25, illumination);
	} else if (m > 0.35 && m < 0.45) {
		col = mix(base * st, vec3(1.0, 0.25, 0.18), max(illumination, night));
	}
	// the sheet's drawing over it all, lit as the face
	vec3 ln = cross(dFdx(lp), dFdy(lp));
	vec3 an = abs(normalize(ln));
	vec4 dr = m < 0.075 ? texture(tex_p, UV) : drawing(an, m, UV);
	if (m < 0.075 && dr.a < 0.25) discard;
	if (dr.a > 0.25 && !(snowed && m < 0.075)) {
		float k = .74 + .13*b;
		// (no warm light on what faces up: the roofs the sheet's own white)
		vec3 warm = an.y > 0.75 ? vec3(1.0) : light_tint();
		vec3 tc = dr.rgb * k * (b > 1.5 ? warm : (b > 0.5 ? vec3(1.0) : vec3(0.9, 0.94, 1.08))) * st;
		if (dr.a < 0.75) {
			// a window or a lamp: dark glass by day (the drawing's frame
			// lines kept), lit as drawn at dusk and night
			vec3 dark = (dr.rgb * 0.22 + vec3(0.07, 0.08, 0.13)) * st;
			tc = mix(dark, dr.rgb * 1.08, illumination);
		}
		col = tc;
	}
	if (port_lights && m > 0.45 && m < 0.65 && dr.a < 0.25) {
		col = mix(col, vec3(1.0, 0.73, 0.38), 0.65 * illumination);
	}
	// Salt-stained steel and timber. Keep the hand-painted kit art intact.
	if (port_lights && m > 0.95 && dr.a < 0.25 && !snowed) {
		float face = abs(n.x) > abs(n.z) ? wpos.z : wpos.x;
		vec2 cell = floor(vec2(face, wpos.y) * 1.6);
		float wear = h21(vec2(floor(cell.x * 0.42), floor(cell.y / 17.0)));
		float fleck = h21(cell);
		float plate = step(0.94, fract((cell.x + 7.0 * floor(cell.y / 9.0)) / 22.0));
		float seam = step(0.89, fract(cell.y / 9.0));
		col *= 0.95 + 0.12 * fleck - 0.19 * plate - 0.15 * seam;
		col = mix(col, vec3(0.24, 0.25, 0.34) * st, 0.23 + 0.19 * wear);
		col *= 0.62 + 0.38 * smoothstep(59.0, 68.0, wpos.y + wear * 2.0);
	}
	if (port_lights && wpos.y < 78.0 && n.y > 0.7) {
		vec2 quay = wpos.xz - vec2(-10240.0, 5120.0);
		float lamp_z = min(abs(quay.y + 360.0), min(abs(quay.y + 30.0), abs(quay.y - 172.0)));
		float pool = 1.0 - smoothstep(4.0, 41.0, length(vec2(quay.x - 513.0, lamp_z)));
		float row = abs(mod(quay.y + 493.0, 60.0) - 30.0);
		pool += 0.55 * (1.0 - smoothstep(0.0, 20.0, length(vec2(quay.x - 450.0, row))));
		col += illumination * pool * vec3(0.39, 0.25, 0.1);
	}
	if (port_lights && abs(m - 0.94) < 0.008) {
		float along = abs(n.x) > abs(n.z) ? wpos.z : wpos.x;
		vec2 uv_rock = vec2(along + 0.17 * wpos.y, -wpos.y) / vec2(49.0, 40.0);
		vec3 rock = texture(port_cliff, uv_rock).rgb;
		col = mix(base * 0.63, rock, 0.72) * st * (0.78 + 0.19 * b);
		col *= 0.7 + 0.3 * smoothstep(60.0, 65.0, wpos.y);
	}
	// Preserve the painted pixel art, separating shadowed masonry from
	// the cool highlights on pitched roofs and the warm lantern glass.
	if (port_lights && night < 1.0) {
		float lightness = dot(col,vec3(0.3,0.58,0.12));
		float lit = float((m > 0.45 && m < 0.65) || (dr.a > 0.25 && dr.a < 0.75)) * illumination;
		float roofs = smoothstep(0.38,0.84,n.y) * smoothstep(0.36,0.66,lightness);
		vec3 slate = mix(col, vec3(lightness) * vec3(0.91,0.94,1.17), 0.51);
		slate = max(vec3(0.065,0.078,0.13), slate * 1.05 - vec3(0.092,0.082,0.075));
		float mottling = floor(4.0 * vn(floor(wpos.xz) / 6.0)) / 4.0;
		vec3 snow = mix(vec3(0.49,0.55,0.77),vec3(0.88,0.89,0.99),clamp(lightness + mottling*0.42 - 0.2,0.0,1.0));
		vec3 cold = mix(slate, snow, roofs);
		cold = mix(cold, mix(col, vec3(1.0,0.85,0.59),0.46),lit);
		col = mix(col, cold, (0.56 + 0.44 * overcast) * (1.0-night));
	}
	// Two compressed wheel tracks through the ploughed village loop.
	if (port_lights && abs(m - 0.84) < 0.008) {
		float grit = floor(vn(floor(wpos.xz) / 4.0) * 5.0) / 5.0;
		float track = 1.0 - smoothstep(0.06, 0.18, abs(UV.x - 0.3));
		float bank = smoothstep(0.58, 1.0, UV.x + grit * 0.15);
		col = vec3(0.52,0.56,0.69) * (0.82 + grit * 0.24 - track * 0.29 + bank * 0.52);
		col *= 1.0 - 0.76 * night;
	}
	if (port_lights && alpine_light > 0.0) {
		vec3 paint = base * vec3(1.32,1.19,1.02);
		if (n.y > 0.45 && wpos.y > 84.0 && m < 0.95) paint = vec3(0.91,0.27,0.13);
		if (m > 0.45 && m < 0.65) paint = vec3(0.10,0.42,0.61);
		if (abs(m-0.84) < 0.008) paint = vec3(0.62,0.55,0.43);
		// Timber pier decks, limestone quays, and the beacon's red cap.
		if (n.y > 0.8 && wpos.y < 77.0 && abs(m-0.8) < 0.01)
			paint = wpos.x < -9795.0 ? vec3(0.69,0.46,0.29) : vec3(0.72,0.67,0.57);
		float beacon_dist = distance(wpos.xz, vec2(-10116.0,4695.0));
		if (beacon_dist < 85.0 && wpos.y < 81.0 && n.y > 0.4)
			paint = mix(vec3(0.73,0.64,0.50),vec3(0.34,0.57,0.16),step(0.56,vn(wpos.xz/7.0)));
		if (beacon_dist < 16.0) {
			if (wpos.y >= 130.0 || (wpos.y > 101.0 && wpos.y < 109.0)) paint = vec3(0.98,0.14,0.065);
		}
		if (m < 0.075 && dr.a > 0.75) paint *= dr.rgb;
		vec3 cel = paint * mix(vec3(0.46,0.63,0.80),vec3(1.1,1.06,0.95),b*0.5);
		col = mix(col, summer_lit(cel), alpine_light * 0.92 * (1.-illumination*float(m>.45 && m<.65)));
	}
	if (!port_lights && alpine_light > 0.0) {
		vec3 plaster = base * vec3(1.34,1.28,1.13);
		if (m > 0.75 && m < 0.94) plaster = vec3(0.26,0.42,0.45);
		if (m > 0.45 && m < 0.65) plaster = vec3(0.13,0.31,0.37);
		vec3 cel = plaster * mix(vec3(0.45,0.65,0.82),vec3(1.18,1.07,0.87),b*0.5);
		if (m > 0.75 && m < 0.94) {
			vec3 tiles = mode == 2 ? vec3(.97,.39,.105) : vec3(.72,.39,.22);
			cel = mix(vec3(.27,.30,.35),tiles,clamp(n.y+.16,.0,1.)) * (.73+.18*b);
			cel *= 0.92+0.08*step(0.09,fract(uv.x/2.6));
		}
		if (mode == 2 && arch.x > 29.0 && an.z > 0.9 && m > 0.25 && m < 0.35) {
			vec2 front = vec2(0.5 + lp.x/(2.0*arch.x), 1.0-lp.y/arch.z);
			cel = texture(facade,front).rgb * (0.78+0.22*smoothstep(0.0,4.0,lp.y));
			col = mix(col,summer_lit(cel),alpine_light);
		} else {
			col = mix(col,summer_lit(cel),alpine_light * (can_snow ? 0.95 : 0.36));
		}
	}
	ALBEDO = fogged(wash_surface(col,lp,float(abs(m-.8)<.015),distance(cam_pos,wpos)), wpos);
}
