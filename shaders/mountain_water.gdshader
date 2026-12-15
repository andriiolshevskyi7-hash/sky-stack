// Rivers and lakes of the mountain map: the shared water shading (waves,
// sky / cloud reflections, sun path) plus a broad glittering path towards a
// low sun.
shader_type spatial;
render_mode unshaded;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/painted_horizon.gdshaderinc"

uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float size = 36000.0;
// Valdmark (the harbour's bay and the sunset path)
uniform bool has_feat = false;
uniform vec4 berths[2];

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// smooth value noise
float vn2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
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
	float px = length(fwidth(wpos.xz));
	// The harbour's bay: darker water, foam round the reef and the hulls.
	vec2 port = wpos.xz - vec2(-10240.0, 5120.0);
	float bay = has_feat ? 1.0 - smoothstep(860.0, 1680.0, length(port)) : 0.0;
	float hull_shadow = 0.0;
	float reef_foam = 0.0;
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
	if (has_feat) {
		// Broken bands of reflected sunset on the water.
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
	}
	if (bay > 0.0) {
		float haze_band = smoothstep(380.0, 1510.0, dd);
		vec3 channel = mix(vec3(0.16,0.226,0.35), vec3(0.34,0.41,0.61),haze_band);
		c = mix(c, channel, bay * (1.0-night) * (0.4 + overcast * 0.24));
	}
	{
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
		c = mix(c,summer_lit(sea_col),.38+.62*clear_day());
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
	c += step(0.86, hash12(ci + lv * 0.37)) * 0.022;
	if (bay > 0.0) {
		vec2 bands = vec2(dot(port, vec2(0.86, 0.51)), dot(port, vec2(-0.51, 0.86)));
		// Short, broken wind streaks in two scales. Warp the rows to
		// avoid a regular grid when looking along the shore.
		vec2 wind = bands + vec2(TIME * 0.7, TIME * 0.21);
		wind.y += 4.5 * vn2(bands / vec2(24.0, 13.0));
		float ripple = vn2(wind / vec2(5.2, 1.55));
		float fleck = vn2(wind / vec2(1.7, 0.76) + 12.0);
		float crest = step(0.775, ripple * 0.72 + fleck * 0.28);
		float soft = (floor(5.0 * ripple) - 2.0) * 0.016;
		c += bay * (soft + crest * (0.103 + step(0.78, fleck)*0.12)) * vec3(0.76, 0.93, 1.0);
		c += clear_day() * crest * vec3(0.95,0.84,0.58) * smoothstep(0.63,0.92,fleck);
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
		c += bay * (vec3(1.0, 0.73, 0.42) * shine * dusk * step(0.48, fleck) * 0.82);
	}
	ALBEDO = c;
}
