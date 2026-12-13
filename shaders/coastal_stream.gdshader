shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/common.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.y is downstream distance in metres. Quantise the sampling grid
	// rather than the clock so the pixel streaks still flow smoothly.
	vec2 cell = floor(UV * vec2(30.0, 0.9)) / vec2(30.0, 0.9);
	float drop = COLOR.r;
	float spray = COLOR.g;
	vec2 flow = vec2(cell.x * 0.47, cell.y * 0.018 - TIME * 0.32);
	float n = texture(water_nrm, flow).b;
	float ripples = texture(water_nrm, flow * vec2(1.7, 0.21) - vec2(0.0, TIME * 0.03)).r;
	float edge = abs(UV.x * 2.0 - 1.0);
	float strand = texture(water_nrm, vec2(cell.x * 0.7, flow.y * 0.14)).r;
	if (drop > 0.4 && edge > 0.86 + 0.24 * strand) { discard; }
	float foam = smoothstep(0.58, 0.8, n * 0.48 + ripples * 0.39 + drop * (0.08 + 0.34 * strand) + spray * 0.35 + edge * 0.15);
	// Break up the outflow into foam flecks over the existing liman water.
	if (COLOR.b > 0.0 && COLOR.b + edge*0.24 > 0.18 + n*0.48 + ripples*0.31) {
		discard;
	}
	vec3 water = mix(vec3(0.12,0.28,0.39),vec3(0.37,0.55,0.69),drop + n * 0.24);
	vec3 col = mix(water, vec3(0.72,0.82,0.93), floor(foam*4.0)/4.0);
	col *= mix(vec3(0.72,0.79,0.93)+sun_col*0.22, vec3(0.19,0.27,0.42), night);
	ALBEDO = fogged(col,world_pos);
}
