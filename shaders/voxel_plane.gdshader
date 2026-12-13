// Voxel planes (VoxelPlane / VoxelModel): palette by material id, sun in soft
// painterly bands, sky fill from above, warm bounce from below, voxel AO,
// rim light when the sun is behind the plane (glowing edges at sunset), a
// sun glint on the paint, hit flash; hazed with distance.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

uniform vec3 pal[16];
uniform bool valdmark_paint = false;
uniform float flash = 0.0;
// readability (config/flight_tuning.cfg [plane_look]): sky fill, sun, rim
global uniform float plane_ambient;
global uniform float plane_sun;
global uniform float plane_rim;
// the painted world (PROMPT_PALETTE_MOUNTAINS): the aircraft lit in hard
// steps from their own lighter palette (StylePalette PLANE), never black
global uniform float plane_pixel;

varying vec3 wpos;
varying vec3 wn;
varying vec3 fnrm;
varying float mat_id;

const vec3 FACES[6] = vec3[6](vec3(1, 0, 0), vec3(-1, 0, 0), vec3(0, 1, 0), vec3(0, -1, 0), vec3(0, 0, 1), vec3(0, 0, -1));

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	fnrm = normalize((MODEL_MATRIX * vec4(FACES[int(UV.x + 0.5)], 0.0)).xyz);
	mat_id = UV.y;
}

void fragment() {
	int m = int(mat_id + 0.5);
	vec3 alb = pal[m] * COLOR.rgb;
	if (valdmark_paint && harbour_summer > 0.0 && (m == 0 || m == 1 || m == 15)) {
		vec3 paint = m == 0 ? vec3(0.44,0.48,0.18) : vec3(0.88,0.76,0.46);
		alb = mix(alb, paint * COLOR.rgb, harbour_summer);
	}
	if (valdmark_paint && alpine_light > 0.0 && (m == 0 || m == 1 || m == 15 || m == 7)) {
		vec3 enamel = m == 0 || m == 7 ? vec3(0.83,0.15,0.08) : vec3(0.95,0.92,0.81);
		alb = mix(alb,enamel*COLOR.rgb,alpine_light);
	}
	float ao = COLOR.a;
	vec3 n = normalize(mix(normalize(wn), fnrm, 0.1));
	vec3 v = normalize(cam_pos - wpos);
	if (plane_pixel > 0.5) {
		// the paint's own colour, its light picked in three steps; each
		// step tinted by the plane palette's tone (normalised: the hue and
		// a little of the time of day, not its darkness)
		vec3 ld = light_dir();
		float bq = steps3(max(dot(n, ld), 0.0) * light_strength() + 0.1);
		int bi = int(bq);
		vec3 pt = palc(P_PLANE + bi);
		float pl = max(dot(pt, vec3(0.3, 0.59, 0.11)), 0.05);
		vec3 tint = mix(vec3(1.0), pt / pl, 0.35);
		float kk = bi == 0 ? 0.68 : (bi == 1 ? 0.86 : 1.04);
		vec3 pc = alb * kk * tint * mix(1.0, ao, 0.5);
		// a light rim on the edges turned away (the concepts' outline glow)
		float rim = 1.0 - max(dot(n, v), 0.0);
		if (rim > 0.82) pc = mix(pc, palc(P_PLANE + 3), 0.45);
		if (m == 13 || m == 14) pc = mix(pc, alb * 1.6, clamp(night * 1.5, 0.0, 1.0));
		pc = mix(pc, vec3(1.0, 0.95, 0.85), clamp(flash, 0.0, 1.0));
		ALBEDO = fogged(pc, wpos);
	} else {
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	float ndl = dot(n, sd);
	float d = smoothstep(0.03, 0.16, ndl) * 0.5 + smoothstep(0.35, 0.47, ndl) * 0.3 + smoothstep(0.72, 0.8, ndl) * 0.2;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	vec3 bounce = vec3(0.55, 0.45, 0.35) * fog_low;
	vec3 amb = (mix(bounce, sky, smoothstep(-0.6, 0.6, n.y)) * mix(0.5, 0.42, night) + ambient * 0.06) * plane_ambient;
	vec3 col = alb * (amb + sun_col * vec3(0.98, 0.97, 0.95) * d * 0.88 * day * plane_sun) * mix(1.0, ao, 0.8);
	vec3 h = normalize(sd + v);
	col += sun_col * pow(max(dot(n, h), 0.0), 60.0) * 0.15 * step(0.0, ndl) * day;
	float fres = pow(1.0 - max(dot(n, v), 0.0), 3.0);
	float back = pow(max(dot(sd, -v), 0.0), 2.0);
	col += sun_col * fres * (0.08 + 0.8 * back) * day * ao * (1.0 - n.y * n.y * 0.9);
	// a soft light rim all round: the plane reads against the sky and snow
	float rim = pow(1.0 - max(dot(n, v), 0.0), 2.2);
	col += mix(fog_color, vec3(1.0), 0.55) * rim * plane_rim * mix(0.35, 1.0, day);
	// navigation lights glow at dusk / night
	if (m == 13 || m == 14) col = mix(col, alb * 1.6, clamp(night * 1.5, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.95, 0.85), clamp(flash, 0.0, 1.0));
	ALBEDO = fogged(col, wpos);
	}
}
