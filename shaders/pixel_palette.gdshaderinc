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
const vec3 RK_M = vec3(0.31, 0.30, 0.41);
const vec3 RK_L = vec3(0.50, 0.45, 0.53);
const vec3 RK_J = vec3(0.11, 0.11, 0.18); // joints between the stones, trunks
const vec3 FR_S = vec3(0.10, 0.13, 0.21);
const vec3 FR_M = vec3(0.15, 0.21, 0.28);
const vec3 FR_L = vec3(0.24, 0.32, 0.36);

// the haze in hard steps (fogged_q); 0: smooth (steps drew rings of
// distance on the ground)
const float FOG_STEPS = 0.0;

// light in three hard steps: 0 shade, 1 half, 2 lit
float steps3(float l) {
	return step(0.16, l) + step(0.5, l);
}

vec3 ramp(float b, vec3 s, vec3 m, vec3 l, vec3 sun_t) {
	return b > 1.5 ? l * sun_t : (b > 0.5 ? m * mix(vec3(1.0), sun_t, 0.4) : s);
}

// how strong the sun is (none at night, little under a grey sky)
float sun_strength() {
	return (1.0 - night) * (1.0 - 0.85 * overcast);
}

// the sun's colour on the lit step
vec3 sun_tint() {
	return mix(vec3(1.0), sun_col, 0.4);
}

// the time of day over everything (dusk warm, night blue)
vec3 day_tint(vec3 c) {
	return c * mix(vec3(1.0), ambient, 0.85);
}
