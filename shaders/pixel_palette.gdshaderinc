// The pixel-art palette of the Valdmark map (PROMPT_MAP_STYLE): ramps of
// shade / half / lit, display values, picked from the zone concepts
// (docs/concepts/zones): lavender snow, violet-grey granite, blue-green
// firs. Light falls in three hard steps; the lit step takes the sun's colour
// (warm at dawn and dusk), the whole picture the ambient light's (blue at
// night). Used by the terrain and the firs (FirForest).
const vec3 SN_S = vec3(0.50, 0.54, 0.80);
const vec3 SN_M = vec3(0.68, 0.69, 0.89);
const vec3 SN_L = vec3(0.86, 0.86, 0.96);
const vec3 RK_S = vec3(0.17, 0.18, 0.27);
const vec3 RK_M = vec3(0.30, 0.27, 0.37);
const vec3 RK_L = vec3(0.48, 0.41, 0.47);
const vec3 RK_J = vec3(0.11, 0.11, 0.18); // joints between the stones, trunks
const vec3 FR_S = vec3(0.10, 0.13, 0.21);
const vec3 FR_M = vec3(0.15, 0.21, 0.28);
const vec3 FR_L = vec3(0.24, 0.32, 0.36);

// the haze in hard steps (fogged_q); 0: smooth (steps drew rings of
// distance on the ground)
const float FOG_STEPS = 0.0;

// ---- The concept palette (PROMPT_PALETTE_MOUNTAINS): each material's
// tones from dark to light, taken with the eyedropper from the five state
// concepts, a set for dawn, day, dusk, overcast and night blended by
// DayNight into this 48 x 1 table (StylePalette).
// The light picks a tone (no sun colour, no sky colour, no glare).
global uniform sampler2D style_pal : filter_nearest, repeat_disable;
const int P_SNOW = 0;   // D S M L
const int P_ROCK = 4;
const int P_FIR = 8;
const int P_ICE = 12;
const int P_WATER = 16; // deep, body, light
const int P_SKY = 19;   // top, mid, horizon
const int P_FOG = 22;   // the far land's haze
const int P_MIST = 23;
const int P_CLOUD = 24; // shade, mid, lit
const int P_SUN = 27;
const int P_LINE = 28;  // the dark contour
const int P_JOINT = 29; // joints between stones, trunks
const int P_ACCENT = 30; // the warm touch on faces turned right at the sun
const int P_LAMP = 31;   // warm lights
const int P_SKY8 = 32;   // the sky's gradient, 8 tones top to horizon
const int P_PLANE = 40;  // aircraft: shade, mid, lit, rim
const int P_BUILD = 44;  // walls: shade, mid, lit; roof snow

vec3 palc(int i) {
	return texelFetch(style_pal, ivec2(i, 0), 0).rgb;
}

// a material's ramp at t: 0 deep shade, 1 shade, 2 half, 3 lit (between
// the tones blended)
vec3 tone(int base, float t) {
	t = clamp(t, 0.0, 3.0);
	int i = min(int(t), 2);
	return mix(palc(base + i), palc(base + i + 1), t - float(i));
}

// A texture's pixel painted with the palette: its own tone tells snow from
// stone (the snow textures are near white, the stone dark) and gives the
// detail (a darker texel a little down the ramp), the light step `b`
// (0 shade, 1 half, 2 lit) the tone.
vec3 paint(vec3 tex, float b) {
	float tl = dot(tex, vec3(0.3, 0.59, 0.11));
	// (lit snow mostly between the half and the lightest tone, the
	// lightest only on its brightest texels: the concepts' share)
	if (tl > 0.62) return tone(P_SNOW, 0.85 + b * 0.8 + clamp((tl - 0.95) * 9.0, -0.7, 0.45));
	// (the rock's lit tone is the warm one: only the lit step reaches it,
	// the shade and the half stay in the cold grey-lilac tones - zone_07)
	float d = clamp((tl - 0.32) * 3.0, -0.8, 0.7);
	return tone(P_ROCK, b > 1.5 ? 2.55 + 0.45 * clamp(d + 0.5, 0.0, 1.0) : (b > 0.5 ? 1.7 + 0.3 * d : 0.8 + 0.4 * d));
}

// the same, the stone's texture detail `kd` times as strong (k 1: paint)
vec3 paint_k(vec3 tex, float b, float kd) {
	float tl = dot(tex, vec3(0.3, 0.59, 0.11));
	if (tl > 0.62) return tone(P_SNOW, 0.85 + b * 0.8 + clamp((tl - 0.95) * 9.0, -0.7, 0.45));
	float d = clamp((tl - 0.32) * 3.0, -0.8, 0.7);
	return tone(P_ROCK, b > 1.5 ? 2.55 + 0.45 * kd * clamp(d + 0.5, -0.6, 1.0) : (b > 0.5 ? 1.7 + 0.3 * kd * d : 0.8 + 0.4 * kd * d));
}

// the artist's cliff wall (tex_cliff_wall): its snow shelves as snow, the
// stone over ~2.5 tones of the palette's ramp round the light step, so the
// columns keep their lit edge and dark side (not pressed into one tone)
vec3 paint_wall(vec3 tex, float b) {
	float tl = dot(tex, vec3(0.3, 0.59, 0.11));
	if (tl > 0.74) return tone(P_SNOW, 0.85 + b * 0.8);
	// (the artist's own colours, darker by the light step, a third of the
	// palette's tone for the time of day)
	vec3 c = tex * (b > 1.5 ? 1.08 : (b > 0.5 ? 0.9 : 0.72));
	float base = b > 1.5 ? 2.15 : (b > 0.5 ? 1.45 : 0.8);
	return mix(c, tone(P_ROCK, base + clamp((tl - 0.47) * 6.0, -1.2, 1.0)), 0.35);
}

// light in three hard steps: 0 shade, 1 half, 2 lit
float steps3(float l) {
	return step(0.16, l) + step(0.5, l);
}

vec3 ramp(float b, vec3 s, vec3 m, vec3 l, vec3 sun_t) {
	return b > 1.5 ? l * sun_t : (b > 0.5 ? m * mix(vec3(1.0), sun_t, 0.4) : s);
}

// The light: the sun by day, the moon at night (zone_05: a blue night in
// which the relief and everything on it still reads). MOON_DIR is the sky
// shader's moon.
const vec3 MOON_DIR = vec3(0.45, 0.45, -0.75);
// the whole picture at night (instead of the dark ambient light)
const vec3 NIGHT_TINT = vec3(0.50, 0.56, 0.86);

vec3 light_dir() {
	return normalize(mix(normalize(sun_dir), normalize(MOON_DIR), smoothstep(0.3, 0.7, night)));
}

// how strong the light is (little under a grey sky)
// (the concept palette: a grey sky still leaves the light and shade of the
// relief, zone_06; its darker palette does the rest)
float light_strength() {
	return (1.0 - night) * (1.0 - 0.3 * overcast) + night * 0.6 * (1.0 - 0.4 * overcast);
}

// the light's colour on the lit step: the sun's (warm at dawn and dusk),
// the moon's cold
vec3 light_tint() {
	return mix(mix(vec3(1.0), sun_col, 0.4), vec3(0.9, 0.95, 1.08), night);
}

// the time of day over everything (dusk warm, night blue)
// (the palette already holds the time of day: nothing more over it)
vec3 day_tint(vec3 c) {
	return c;
}
