shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(pos), dFdy(pos)));
	if (dot(n, cam_pos-pos) < 0.0) n = -n;
	float b = steps3(max(dot(n, light_dir()), 0.0)*light_strength()+0.1);
	vec3 col = COLOR.rgb * (0.54 + 0.19*b) * vec3(0.91,0.94,1.08);
	if (COLOR.a > 0.45 && COLOR.a < 0.65) {
		col = mix(vec3(.13,.33,.41),vec3(1.,.75,.41),1.-smoothstep(.05,.35,sun_dir.y));
	} else if (COLOR.r > 0.82 || COLOR.a > 0.77 && COLOR.a < 0.85) {
		col = summer_lit(mix(vec3(.37,.40,.47),vec3(.95,.83,.62),.19+.35*b));
	} else if (COLOR.a > 0.70 && COLOR.a < 0.76) {
		// Dark road and runway, lighter packed snow alongside the tyre marks.
		float x = pos.x + 6400.0;
		float ice = abs(x) > 65.0 ? 0.14 : 0.0;
		if (abs(x) > 10000.0) ice = 0.05;
		col = mix(tone(P_ROCK,1.05),tone(P_SNOW,1.6),ice);
		if (abs(x) < 140.0) {
			float pools = max(0.0,1.0-length(vec2(abs(x)-68.0,mod(pos.z+24344.0,48.0)-24.0))/16.0);
			col += vec3(0.49,0.22,0.08)*pools*pools;
		}
	} else if (abs(n.y) < 0.42) {
		// Offset courses, deep joints and a broken band of snow at the parapet.
		float row = floor(UV.y/6.0);
		float u = UV.x/13.0 + 0.5*mod(row,2.0);
		float px = length(fwidth(UV));
		float seam = float(fract(u)<0.065 || fract(UV.y/6.0)<0.12);
		col *= 1.0 - 0.29*seam*(1.0-smoothstep(1.0,6.0,px));
		col *= 0.9 + 0.18*fract(dot(vec2(floor(u),row),vec2(0.37,0.73)));
	}
	if (COLOR.a < .45) col = summer_lit(col*vec3(1.29,1.15,.96));
	ALBEDO = fogged_q(mist(day_tint(col),pos),pos,FOG_STEPS);
}
