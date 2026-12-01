// Baked planes (BakedPlane, tools/bake): the painted texture atlas lit like
// the rest of the painted world - sun in soft bands, sky fill from above, a
// warm bounce from below, a semi-gloss glint on the paint, a rim of light
// when the sun is behind the plane; hit flash; hazed with distance.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/common.gdshaderinc"

uniform sampler2D paint : filter_linear_mipmap, repeat_disable;
uniform float flash = 0.0;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 alb = texture(paint, UV).rgb;
	vec3 n = normalize(wn);
	vec3 v = normalize(cam_pos - wpos);
	vec3 sd = normalize(sun_dir);
	float day = 1.0 - night;
	float ndl = dot(n, sd);
	float d = smoothstep(0.0, 0.14, ndl) * 0.5 + smoothstep(0.32, 0.46, ndl) * 0.3 + smoothstep(0.7, 0.8, ndl) * 0.2;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y) * vec3(0.88, 0.94, 1.08);
	vec3 bounce = vec3(0.62, 0.62, 0.66) * fog_low;   // snow below
	vec3 amb = mix(bounce, sky, smoothstep(-0.6, 0.6, n.y)) * mix(0.48, 0.4, night) + ambient * 0.05;
	vec3 col = alb * (amb + sun_col * vec3(1.06, 0.97, 0.84) * d * 1.0 * day);
	vec3 h = normalize(sd + v);
	col += sun_col * pow(max(dot(n, h), 0.0), 40.0) * 0.22 * step(0.0, ndl) * day;
	float fres = pow(1.0 - max(dot(n, v), 0.0), 3.0);
	float back = pow(max(dot(sd, -v), 0.0), 2.0);
	col += sun_col * fres * (0.08 + 1.4 * back) * day * (1.0 - n.y * n.y * 0.9);
	col = mix(col, vec3(1.0, 0.95, 0.85), clamp(flash, 0.0, 1.0));
	ALBEDO = fogged(col, wpos);
}
