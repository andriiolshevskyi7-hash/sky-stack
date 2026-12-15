// The west crossing's stone viaduct (tools/sculta/stone_viaduct.sculta):
// painted ashlar as in the style bible - warm sandstone in the sun, soft
// blue-lilac shade (never black), offset courses with crisp joints, each
// block its own tone, moss on the ledges and damp dark stone down at the
// water.
shader_type spatial;
render_mode unshaded;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/style_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

// the river's level under the bridge (world y)
uniform float water_y = 12.0;

varying vec3 pos;
varying vec3 opos;
varying vec3 onrm;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	opos = VERTEX;
	onrm = NORMAL;
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(pos), dFdy(pos)));
	if (dot(n, cam_pos - pos) < 0.0) n = -n;
	float px = length(fwidth(pos));
	// soft cel light: two tones, a narrow blended edge
	float lit = smoothstep(0.12, 0.3, dot(n, light_dir()) * light_strength());
	// the face's own plane: courses along the bridge on the long faces,
	// across it on the ends and under the arches' soffits
	vec3 an = abs(onrm);
	vec2 uv = an.z > max(an.x, an.y) ? opos.xy : (an.x > an.y ? opos.zy : opos.xz);
	if (an.y > 0.75) uv = opos.xz; // (decks, ledges: a plan of slabs)
	float row = floor(uv.y / 1.35);
	float u = uv.x / 2.7 + 0.5 * mod(row, 2.0) + 0.23 * hash12(vec2(row, 3.0));
	vec2 cell = vec2(floor(u), row);
	float tone = hash12(cell);
	vec2 f = vec2(fract(u), fract(uv.y / 1.35));
	float joint = float(f.x < 0.045 || f.y < 0.09) * (1.0 - smoothstep(0.4, 1.6, px));
	vec3 sun_c = mix(vec3(0.80, 0.72, 0.57), vec3(0.90, 0.83, 0.66), tone);
	vec3 shade_c = mix(vec3(0.40, 0.43, 0.54), vec3(0.47, 0.50, 0.60), tone);
	vec3 col = mix(shade_c, sun_c, lit);
	// a brush wash across the masonry, broad and soft
	float wash = vn(uv / vec2(9.0, 5.0)) * 0.6 + vn(uv / 2.3) * 0.4;
	col *= 0.92 + 0.14 * wash;
	col *= 1.0 - 0.22 * joint;
	// moss and grass on the ledges, the cornice and the cutwaters' tops,
	// green streaks running down from them
	float up = smoothstep(0.55, 0.85, n.y);
	float streak = smoothstep(0.62, 0.8, vn(vec2(uv.x / 1.6, uv.y / 14.0)) + 0.25 * wash) * smoothstep(-0.2, 0.3, n.y + 0.3);
	float moss = max(up * smoothstep(0.35, 0.6, wash), streak * 0.45);
	vec3 moss_c = mix(vec3(0.17, 0.36, 0.28), vec3(0.50, 0.64, 0.27), lit);
	col = mix(col, moss_c, moss * 0.75);
	// damp, darker stone down at the water, a pale tide line above it
	float damp = 1.0 - smoothstep(water_y + 1.0, water_y + 7.0 + 2.0 * wash, pos.y);
	col = mix(col, mix(vec3(0.19, 0.25, 0.29), vec3(0.36, 0.40, 0.39), lit), damp * 0.8);
	ALBEDO = fogged_q(mist(day_tint(summer_lit(col)), pos), pos, FOG_STEPS);
}
