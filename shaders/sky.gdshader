// Physical sky: single-scattering atmosphere (Rayleigh + Mie, Nishita style)
// around a small "game" planet, so the horizon visibly dips and curves at
// 3-5 km. Blue by day, orange-violet at dawn / dusk (the sun light itself
// reddens through the long path), a glowing sun with a Mie halo; below the
// horizon the far sea / land seen through the haze. At night: moon, still
// stars and the Milky Way. The same model runs on the CPU (DayNight) for the
// fog colours, so the world haze matches the sky.
shader_type sky;

uniform float night = 0.0;
uniform float sun_amount = 1.0;
uniform vec3 sun_dir = vec3(-0.5, 0.5, -0.7);
uniform vec3 moon_dir = vec3(0.45, 0.45, -0.75);
uniform float exposure = 3.0;
uniform float haze = 1.0; // Mie amount (weather)
uniform vec3 ground_albedo = vec3(0.05, 0.16, 0.3); // far sea / land below the horizon
uniform float overcast = 0.0; // weather: greys the sky
uniform vec3 sun_ground = vec3(1.0); // sunlight colour at the surface (CPU, Atmo)
// The painted sky (Valdmark): the glare round a low
// sun held down to a warm glow instead of burning to white, a crisp sun disc.
uniform bool painted_style = false;

// the painted sky's palette (StylePalette via DayNight; slots as in
// style_palette.gdshaderinc) and the clouds' drift
global uniform sampler2D style_pal : filter_nearest, repeat_disable;
global uniform vec2 cloud_offset;

const float RE = 600000.0;      // planet radius (game scale)
const float RA = RE + 60000.0;  // top of the atmosphere
const float HR = 7994.0;        // Rayleigh scale height
const float HM = 1200.0;        // Mie scale height
const vec3 BR = vec3(5.8e-6, 13.5e-6, 33.1e-6);
const vec3 BO = vec3(0.65e-6, 1.88e-6, 0.085e-6) * 4.5; // ozone: blue horizon, violet twilight
const float BM = 4.5e-6;
const float G = 0.82;

vec2 sphere(vec3 ro, vec3 rd, float r) {
	float b = dot(ro, rd);
	float c = dot(ro, ro) - r * r;
	float d = b * b - c;
	if (d < 0.0) return vec2(1e9, -1e9);
	d = sqrt(d);
	return vec2(-b - d, -b + d);
}

// Inscattered light along rd from ro; .rgb colour, `trans` = transmittance.
vec3 atmosphere(vec3 ro, vec3 rd, vec3 sd, out vec3 trans, out bool ground) {
	vec2 ta = sphere(ro, rd, RA);
	vec2 te = sphere(ro, rd, RE);
	float t1 = ta.y;
	ground = te.x > 0.0 && te.x < 1e8;
	if (ground) t1 = te.x;
	float ds = t1 / 10.0;
	float mu = dot(rd, sd);
	float pr = 3.0 / (16.0 * 3.14159) * (1.0 + mu * mu);
	float pm = 3.0 / (8.0 * 3.14159) * ((1.0 - G * G) * (1.0 + mu * mu)) / ((2.0 + G * G) * pow(max(1.0 + G * G - 2.0 * G * mu, 1e-4), 1.5));
	vec3 sr = vec3(0.0);
	vec3 sm = vec3(0.0);
	float odr = 0.0;
	float odm = 0.0;
	for (int i = 0; i < 10; i++) {
		vec3 p = ro + rd * (ds * (float(i) + 0.5));
		float h = length(p) - RE;
		float hr = exp(-h / HR) * ds;
		float hm = exp(-h / HM) * ds;
		odr += hr;
		odm += hm;
		// light path to the sun
		vec2 tl = sphere(p, sd, RA);
		vec2 tg = sphere(p, sd, RE);
		if (tg.x > 0.0 && tg.x < 1e8) continue; // in the planet's shadow
		float dl = tl.y / 3.0;
		float lr = 0.0;
		float lm = 0.0;
		for (int j = 0; j < 3; j++) {
			vec3 q = p + sd * (dl * (float(j) + 0.5));
			float hq = max(length(q) - RE, 0.0);
			lr += exp(-hq / HR) * dl;
			lm += exp(-hq / HM) * dl;
		}
		vec3 att = exp(-((BR + BO) * (odr + lr) + BM * haze * 1.1 * (odm + lm)));
		sr += att * hr;
		sm += att * hm;
	}
	trans = exp(-((BR + BO) * odr + BM * haze * 1.1 * odm));
	return sr * BR * pr + sm * BM * haze * pm;
}

float h3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 palc(int i) {
	return texelFetch(style_pal, ivec2(i, 0), 0).rgb;
}

float h2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float n2(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

float fbm2(vec2 p) {
	return n2(p) * 0.5 + n2(p * 2.03 + 7.1) * 0.27 + n2(p * 4.1 + 3.7) * 0.15 + n2(p * 8.3 + 1.3) * 0.08;
}

// The painted sky (PROMPT_PALETTE_MOUNTAINS, as the concepts): a smooth
// gradient through the palette's eight sky tones from the top down to the
// horizon (the last, warm ones only towards the sun at dawn and dusk);
// below the dipped horizon the far land's haze; big pixel cloud masses in
// three hard tones (shade under, mid, lit along the far edge and towards
// the sun), more under a grey sky; a pale sun without glare.
vec3 sky8(float p) {
	p = clamp(p, 0.0, 7.0);
	int i = min(int(p), 6);
	return mix(palc(32 + i), palc(33 + i), p - float(i));
}

vec3 painted(vec3 d, vec3 sd, float alt) {
	float yh = -sqrt(max(1.0 - pow(RE / (RE + alt), 2.0), 0.0));
	float e = (d.y - yh) / (1.0 - yh);
	vec2 df = normalize(d.xz + vec2(1e-5));
	vec2 sf = normalize(sd.xz + vec2(1e-5));
	float toward = max(dot(df, sf), 0.0);
	// (the horizon's tone: its lightest, warm, under the sun; two tones
	// darker away from it)
	float cap = mix(5.0, 7.0, pow(toward, 4.0));
	float p = cap * (1.0 - pow(smoothstep(0.0, 0.8, e), 0.55));
	vec3 c = sky8(p);
	vec3 hz = sky8(cap);
	float sunset = (1.0 - smoothstep(0.13, 0.37, sd.y)) * sun_amount * (1.0 - overcast);
	float afterglow = sunset * (0.18 + 0.82 * pow(toward, 4.0));
	float band_light = 1.0 - smoothstep(0.06, 0.46, e);
	vec3 evening = mix(vec3(0.35,0.31,0.56), vec3(1.0,0.59,0.42), band_light);
	c = mix(c, evening, afterglow * 0.48);
	// the clouds: big masses on a plane above, seen nearly to the horizon;
	// hard pixel edges and three hard tones as painted, each lit along its
	// far edge (and towards the sun), shaded along its base
	if (e > 0.03) {
		vec2 uv = d.xz / (e + 0.06) * 0.36 + cloud_offset / 9000.0;
		float cover = mix(0.6, 0.38, overcast);
		// Smaller broken edges and a soft violet underside on the banks.
		uv += 0.13 * vec2(n2(uv*5.0), n2(uv*5.0 + 8.3));
		float fringe = n2(uv * 31.0) - 0.5;
		float n = fbm2(uv) + 0.09 * fringe;
		// (thinned towards the zenith: the masses stand along the horizon)
		float thin = smoothstep(0.3, 0.75, e) * (1.0 - overcast * 0.7);
		if (n > cover + thin * 0.25) {
			vec2 far_d = df * 0.07 + sf * 0.03;
			float top = n - fbm2(uv + far_d);
			float base = n - fbm2(uv - far_d);
			int t = 1;
			if (top > 0.012) t = 2;
			else if (base > 0.02) t = 0;
			// (the far masses a tone darker into the horizon's: no smear)
			if (e < 0.09 && t == 2) t = 1;
			float depth = smoothstep(0.0, 0.17, n - cover);
			c = mix(c, palc(24 + t), 0.58 + depth * 0.39);
			c = mix(c, palc(24), 0.21 * depth);
			// A thin peach rim on broken edges, violet inside the cloud.
			float rim = (1.0 - depth) * smoothstep(-0.02, 0.075, top + fringe * 0.08);
			vec3 bank = mix(vec3(0.28,0.25,0.46), vec3(0.71,0.42,0.56), 1.0-depth);
			bank = mix(bank, vec3(1.0,0.68,0.43), rim * band_light);
			c = mix(c, bank, sunset * (0.32 + 0.56 * toward));
		}
	}
	// Cold Harbour's rolling cloud fronts. Quantize the density, retaining
	// the broken silver lining and the darker underside of each bank.
	float coastal = 1.0 - smoothstep(1450.0, 4100.0, distance(POSITION.xz, vec2(-10240.0, 5120.0)));
	if (coastal > 0.0 && e > 0.0 && overcast > 0.0) {
		vec2 uv = vec2(d.x - d.z * 0.42, e * 2.9) * 3.2 + cloud_offset / 6500.0;
		uv.y += 0.25 * n2(uv * 2.3) - 0.18 * uv.x;
		float grain = n2(uv * 37.0) - 0.5;
		float billow = fbm2(uv) + 0.12 * (n2(uv * 15.0) - 0.5) + 0.075 * grain;
		float light = fbm2(uv + vec2(0.055, 0.13)) - billow;
		float step_lit = floor(clamp(0.45 + 1.8 * (0.5 - billow) + light * 0.84, 0.0, 1.0) * 7.0) / 7.0;
		vec3 cloud = mix(vec3(0.22,0.27,0.43), vec3(0.72,0.76,0.92), step_lit);
		cloud = mix(vec3(0.57,0.63,0.81), cloud, smoothstep(0.0,0.16,e));
		c = mix(c, cloud, 0.86 * coastal * overcast * (1.0 - night));
	}
	// the sun: a pale disc
	float sdot = dot(d, sd);
	c = mix(c, palc(27), 0.36 * smoothstep(0.955, 1.0, sdot) * (1.0 - overcast));
	c = mix(c, palc(27), step(0.99955, sdot) * sun_amount * (1.0 - overcast));
	if (e < 0.0) c = mix(palc(22), hz, smoothstep(-0.012, 0.0, e));
	return c;
}

// screenshots: the sky (and what lies on it) in pure magenta, a mask for
// the palette check (--skymask)

#include "res://shaders/painted_horizon.gdshaderinc"
uniform bool mask_sky = false;

// The far ranges past the battle area's south edge (Valdmark): a painted
// strip of distant mountains standing on the horizon over the south half,
// in the horizon's own haze (assets/style/far_range.png, tools/
// make_far_range.py: one strip FAR_TILE deg across, folded into two rows
// of the texture, FAR_UP deg up from the horizon, as painted; seen from
// anywhere at the same bearings, being that far).
uniform sampler2D far_range : filter_linear_mipmap, repeat_disable; // (as painted, like alpine_sky)
uniform bool far_range_on = false;
uniform float far_haze = 0.3; // the horizon's tone over the paint (more at the foot)
uniform float far_lod = 1.0; // (the strip's ~71 px a degree to a phone's ~35)
const float FAR_TILE = 114.81;
const float FAR_UP = 4.96;
const float FAR_ROW = 354.0 / 724.0; // a row's height in the texture, the gap after it
const float FAR_GAP = 16.0 / 724.0;
const float FAR_K = 1.2; // (a little over the painted size: the peaks ~6 deg up, as real ranges 30-40 km off)

vec3 far_ranges(vec3 c, vec3 d, vec3 sd, float alt) {
	float a = degrees(atan(d.x, d.z)); // 0 = south, + towards the east
	// (all round but the sea: no mountains over the open sea, the west)
	float dw = abs(mod(a + 90.0 + 180.0, 360.0) - 180.0);
	float sector = smoothstep(45.0, 75.0, dw);
	if (sector <= 0.0) return c;
	float yh = -sqrt(max(1.0 - pow(RE / (RE + alt), 2.0), 0.0));
	// (from the dipped horizon: both angles in degrees)
	float el = (degrees(asin(clamp(d.y, -1.0, 1.0))) - degrees(asin(yh))) / FAR_K;
	if (el > FAR_UP || el < -0.6) return c;
	float t = fract(a / 360.0 + 0.37) * 2.0; // (the strip once round, ~FAR_TILE * FAR_K: no seam)
	float row = floor(t);
	float v = (row * (FAR_ROW + FAR_GAP) + clamp(1.0 - el / FAR_UP, 0.02, 0.99) * FAR_ROW);
	vec4 m = textureLod(far_range, vec2(clamp(fract(t), 0.0005, 0.9995), v), far_lod);
	// (the foot sunk in the haze along the horizon)
	m.a *= smoothstep(-0.5 / FAR_K, 0.6 / FAR_K, el) * sector * (1.0 - 0.6 * overcast);
	// (high up the band stood over the haze as cut-outs, the real chains
	// in sight by then: gone by 2.6 km)
	m.a *= 1.0 - smoothstep(2600.0, 3600.0, alt);
	vec2 df = normalize(d.xz + vec2(1e-5));
	vec2 sf = normalize(sd.xz + vec2(1e-5));
	vec3 hz = sky8(mix(5.0, 7.0, pow(max(dot(df, sf), 0.0), 4.0)));
	// (by day the painted horizon's own haze, horizon_paint's rim)
	hz = mix(hz, vec3(.54,.77,.84), smoothstep(.10,.36,sd.y) * (1.0 - overcast));
	float k = far_haze + (1.0 - far_haze) * 0.55 * (1.0 - smoothstep(0.0, 2.2, el));
	vec3 col = mix(m.rgb * mix(vec3(1.0), sun_ground, 0.35), hz, k);
	col *= 1.0 - 0.7 * night;
	return mix(c, col, m.a);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 sd = normalize(sun_dir);
	vec3 ro = vec3(0.0, RE + max(POSITION.y, 2.0), 0.0);
	vec3 trans;
	bool ground;
	if (painted_style) {
		vec3 c = painted(d, sd, max(POSITION.y, 2.0));
		float dark = night * (1.0 - overcast);
		if (dark > 0.01 && d.y > -0.05) {
			vec3 q = floor(d * 220.0);
			float hs = h3(q);
			vec3 gal_n = normalize(vec3(0.35, 0.55, 0.76));
			float band = exp(-pow(dot(d, gal_n) / 0.16, 2.0));
			if (hs > 0.9975 - band * 0.004) {
				c += vec3(0.75, 0.82, 1.0) * (0.6 + 0.25 * fract(hs * 131.0)) * dark * smoothstep(-0.02, 0.15, d.y);
			}
			float m = dot(d, normalize(moon_dir));
			if (m > 0.9988) c = mix(c, vec3(0.9, 0.92, 1.0), dark);
		}
		float day = smoothstep(.10,.36,sd.y);
		if (night < 1.) {
			vec3 towers = horizon_paint(d);
			// Carry the painted cloud silhouettes into the evening. Warm
			// highlights face the moving sun, with violet in the shadows.
			float glow = pow(max(dot(d,sd),0.),4.);
			float rim = smoothstep(.5,.96,towers.r);
			vec3 dusk = mix(vec3(.26,.26,.45),vec3(.87,.41,.32),towers.r);
			dusk += rim*vec3(.30,.29,.12)+glow*vec3(.36,.21,.08);
			vec3 bank = mix(dusk,towers,day);
			float gleam = max(0.,dot(d,sd));
			bank += vec3(.33,.25,.13)*pow(gleam,42.)*day;
			bank = mix(bank,vec3(1.,1.,.93),day*smoothstep(.99951,.99978,gleam));
			float silver = dot(towers,vec3(.30,.55,.15));
			bank = mix(bank,vec3(.47,.54,.67)*silver+.14,overcast);
			float strength = mix(.62,1.,day)*(1.-night)*(1.-.52*overcast);
			c = mix(c,bank,strength*(1.-smoothstep(.998,.9998,dot(d,sd))*(1.-day)));
		}
		if (far_range_on) c = far_ranges(c, d, sd, max(POSITION.y, 2.0));
		COLOR = mask_sky ? vec3(1.0, 0.0, 1.0) : c;
	} else {
	vec3 sun_i = vec3(1.0) * sun_amount;
	vec3 c = atmosphere(ro, d, sd, trans, ground) * 20.0 * sun_amount;
	if (ground && painted_style) {
		// (the painted sky: below the dipped horizon the haze at the horizon
		// itself, as the far terrain's fog; no band of the far ground's own
		// colour between the world's edge and the horizon)
		float yh = -sqrt(max(1.0 - pow(RE / length(ro), 2.0), 0.0)) + 0.004;
		vec2 hz = normalize(d.xz + vec2(1e-5));
		vec3 dh = vec3(hz.x * sqrt(1.0 - yh * yh), yh, hz.y * sqrt(1.0 - yh * yh));
		bool g2;
		c = atmosphere(ro, dh, sd, trans, g2) * 20.0 * sun_amount;
	} else if (ground) {
		// the far sea / land below the horizon, lit by the sun through the air
		vec3 gp = ro + d * sphere(ro, d, RE).x;
		vec3 n = normalize(gp);
		float lit = max(dot(n, sd), 0.0) * 0.8 + 0.2;
		c += ground_albedo * trans * sun_ground * lit * 1.6 * sun_amount;
	} else {
		// sun disc (reddened by the air it shines through) + glow
		float sdot = dot(d, sd);
		if (painted_style) {
			// a crisp disc, no halo blown out round it
			c = min(c, vec3(0.35) + c * 0.25);
			c += trans * vec3(1.0, 0.9, 0.75) * step(0.99965, sdot) * 6.0 * sun_amount;
		} else {
			c += trans * vec3(1.0, 0.92, 0.8) * smoothstep(0.99955, 0.9998, sdot) * 40.0 * sun_amount;
		}
	}
	// exposure tone map, mostly hue-preserving (a sunset stays orange
	// instead of burning to white)
	vec3 tc = vec3(1.0) - exp(-c * exposure);
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 hc = min(c * ((1.0 - exp(-lum * exposure)) / max(lum, 1e-6)), vec3(1.0));
	c = mix(tc, hc, 0.85);
	if (painted_style) {
		// keep the colour (no white glare); the gradient stays smooth (the
		// post pass steps it finely, as the concepts' skies)
		float mx = max(c.r, max(c.g, c.b));
		c = c / max(mx, 1e-4) * min(mx, 0.86);
		// a calmer day sky (zone_06): less saturated, a touch of lavender
		float sl = dot(c, vec3(0.3, 0.55, 0.15));
		c = mix(c, mix(vec3(sl), vec3(sl) * vec3(0.95, 0.96, 1.08), 0.6), 0.38 * sun_amount);
	}
	// night sky floor: deep blue, lighter towards the horizon
	c = max(c, mix(vec3(0.07, 0.08, 0.16), vec3(0.016, 0.02, 0.05), clamp(d.y * 1.6, 0.0, 1.0)) * night);
	// overcast weather: grey, flat
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, vec3(l) * vec3(0.92, 0.95, 1.0), overcast);
	// ---- night: Milky Way, stars, moon (fade in as the sky darkens)
	float dark = night * (1.0 - overcast);
	if (dark > 0.01 && d.y > -0.05) {
		vec3 c0 = c;
		// Milky Way: a band across the sky with dark dust lanes
		vec3 gal_n = normalize(vec3(0.35, 0.55, 0.76));
		float band = exp(-pow(dot(d, gal_n) / 0.16, 2.0));
		float dust = n3(d * 9.0) * 0.6 + n3(d * 23.0) * 0.4;
		float glow = band * (0.55 + 0.6 * dust) * smoothstep(0.38, 0.62, dust + band * 0.3);
		c += vec3(0.32, 0.34, 0.45) * glow * 0.32 * dark;
		// stars: still and even (the render turned twinkling and a
		// second layer finer than its pixels into flicker), more of them in
		// the band, tinted
		vec3 q = floor(d * 220.0);
		float hs = h3(q);
		if (hs > 0.9975 - band * 0.004) {
			vec3 tint = mix(vec3(0.75, 0.82, 1.0), vec3(1.0, 0.86, 0.7), fract(hs * 57.0));
			c += tint * (0.75 + 0.25 * fract(hs * 131.0)) * dark * smoothstep(-0.02, 0.15, d.y);
		}
		// moon with a soft halo
		float m = dot(d, normalize(moon_dir));
		c += vec3(0.55, 0.65, 0.9) * pow(max(m, 0.0), 200.0) * dark * 0.8;
		if (m > 0.9988) {
			float md = (m - 0.9988) / 0.0012;
			c = mix(c, vec3(0.94, 0.95, 1.0) * (0.85 + 0.15 * n3(d * 900.0)), dark * smoothstep(0.0, 0.25, md));
		}
		c = max(c, c0);
	}
	COLOR = c;
}
}
