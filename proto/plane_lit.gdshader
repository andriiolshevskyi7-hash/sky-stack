// PROTOTYPE: lit voxel plane. Sun in soft bands (painterly), sky fill from
// above, warm bounce from below, voxel AO, rim light when the sun is behind
// the plane (the glowing edges of a sunset), glossy canopy reflecting the
// sky, a sun glint; hazed with distance.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"

uniform vec3 pal[12];
uniform float rim_k = 1.0;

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
	float ao = COLOR.a;
	vec3 n = normalize(mix(normalize(wn), fnrm, 0.22));
	vec3 v = normalize(cam_pos - wpos);
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	float ndl = dot(n, sd);
	// painterly bands: shadow / half-tone / lit / highlight
	float d = smoothstep(0.03, 0.16, ndl) * 0.5 + smoothstep(0.35, 0.47, ndl) * 0.3 + smoothstep(0.72, 0.8, ndl) * 0.2;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	vec3 bounce = vec3(0.55, 0.45, 0.35) * fog_low;
	vec3 amb = mix(bounce, sky, smoothstep(-0.6, 0.6, n.y)) * 0.62;
	vec3 col = alb * (amb + sun_col * d * 1.15 * day) * ao;
	// sun glint on the paint
	vec3 h = normalize(sd + v);
	col += sun_col * pow(max(dot(n, h), 0.0), 60.0) * 0.35 * step(0.0, ndl) * day;
	// rim: edges glow when the sun is behind the plane
	float fres = pow(1.0 - max(dot(n, v), 0.0), 3.0);
	float back = pow(max(dot(sd, -v), 0.0), 2.0);
	// only edges and sides catch it, not the broad flat tops
	col += sun_col * fres * (0.12 + 1.5 * back) * rim_k * day * ao * (1.0 - n.y * n.y * 0.9);
	if (m == 4) {
		// canopy glass: dark tint + sky reflection + a hard sun glint
		vec3 r = reflect(-v, n);
		float f = 0.15 + 0.85 * pow(1.0 - max(dot(n, v), 0.0), 3.0);
		col = mix(vec3(0.05, 0.09, 0.1), sky_refl(r), f) + sun_col * pow(max(dot(r, sd), 0.0), 200.0) * 3.0 * day;
	}
	ALBEDO = fogged(col, wpos);
}
