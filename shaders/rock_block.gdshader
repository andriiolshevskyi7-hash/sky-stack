// The rock blocks of the Valdmark cliffs (RockBlocks): one six-sided prism
// shaped anew per block from its seed (INSTANCE_CUSTOM.x) - its corners
// pulled in and out, the break half way up and the top tilted - flat shaded
// (one normal a face, the light on each face in its own step, as the
// terrain's broken rock), the user's pixel-art cliff texture on the faces
// (1.25 m a texel, on the face's own upright plane), snow on the top with
// a ragged lip hanging 1..3 texture pixels down the faces. Shaded by the
// relief's shadows (marched over the detail patch), hazed like the ground.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D tex_cliff : filter_nearest_mipmap, repeat_enable;
uniform sampler2D tex_snow : filter_nearest_mipmap, repeat_enable;
const float CLIFF_TILE = 128.0 * 1.25;
const float SNOW_TILE = 128.0 * 2.5;

varying vec3 wpos;
varying float vtop;
varying float seed;

float hs(float s, float k) {
	return fract(sin(s * 12.9898 + k * 78.233) * 43758.5453);
}

// a corner of the block (local), from its corner k and ring (0, 0.5, 1)
vec3 corner(float s, float k, float ring) {
	float a = 6.2831853 * k / 6.0 + (hs(s, k) - 0.5) * 0.7;
	float r = 0.5 * (0.7 + 0.55 * hs(s, k + 7.0));
	float y;
	if (ring < 0.25) {
		y = -0.4;
		r *= 1.05;
	} else if (ring < 0.75) {
		y = 0.3 + 0.4 * hs(s, 21.0) + (hs(s, k + 31.0) - 0.5) * 0.15;
		r *= 0.95 + 0.25 * hs(s, k + 13.0);
	} else {
		r *= 0.5 + 0.4 * hs(s, k + 17.0) * hs(s, 71.0) + 0.1;
		vec2 tl = (vec2(hs(s, 41.0), hs(s, 43.0)) - 0.5) * 0.9;
		y = 1.0 + dot(tl, vec2(cos(a), sin(a)) * r) + (hs(s, k + 51.0) - 0.5) * 0.08;
	}
	return vec3(cos(a) * r, y, sin(a) * r);
}

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	float k = round(COLOR.r * 8.0);
	vec3 p;
	if (COLOR.b > 0.5) {
		vec2 tl = (vec2(hs(seed, 41.0), hs(seed, 43.0)) - 0.5) * 0.5;
		p = vec3(0.0, 1.0 + 0.04 * hs(seed, 61.0), 0.0);
	} else {
		p = corner(seed, k, COLOR.g);
	}
	VERTEX = p;
	wpos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	// the top edge above this corner (world height): for the snow's lip
	vec3 pt = COLOR.b > 0.5 ? p : corner(seed, k, 1.0);
	vtop = (MODEL_MATRIX * vec4(pt, 1.0)).y;
}

float HP(vec2 xz) {
	return textureLod(patch_tex, patch_uv(xz), 0.0).r;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	vec3 vd = normalize(cam_pos - wpos);
	if (dot(n, vd) < 0.0) n = -n;
	vec3 col;
	bool rock = true;
	if (n.y > 0.62) {
		col = texture(tex_snow, wpos.xz / SNOW_TILE).rgb;
		rock = false;
	} else {
		vec2 fh = normalize(n.xz + 1e-4);
		float fa = round(atan(fh.y, fh.x) / (PI * 0.25)) * (PI * 0.25);
		vec2 tw = vec2(dot(wpos.xz, vec2(-sin(fa), cos(fa))), -wpos.y) / CLIFF_TILE;
		col = texture(tex_cliff, tw).rgb;
		col = mix(vec3(dot(col, vec3(0.3, 0.5, 0.2))), col, 0.5) * vec3(1.06, 1.0, 0.98);
		// the snow cap's lip, ragged by texture pixel columns
		float tp = CLIFF_TILE / 128.0;
		float colm = floor(tw.x * 128.0);
		float lip = (1.0 + floor(3.0 * hs(colm, seed))) * tp;
		if (vtop - floor(wpos.y / tp) * tp < lip) {
			col = texture(tex_snow, wpos.xz / SNOW_TILE).rgb;
			rock = false;
		}
	}
	// the relief's shadow on the block
	vec3 sd = light_dir();
	float sh = 1.0;
	if (in_patch(patch_uv(wpos.xz))) {
		vec3 p = wpos + n * 3.0 + vec3(0.0, 2.0, 0.0);
		float t = 12.0;
		for (int i = 0; i < 18; i++) {
			vec3 q = p + sd * t;
			if (q.y > 3200.0) break;
			if (q.y < HP(q.xz)) {
				sh = 0.0;
				break;
			}
			t *= 1.3;
		}
	}
	vec3 lt = light_tint();
	float b = steps3(max(dot(n, sd), 0.0) * sh * light_strength());
	vec3 lm = b > 1.5 ? vec3(0.95, 0.935, 0.92) * mix(vec3(1.0), lt, 0.35) : (b > 0.5 ? vec3(0.8, 0.81, 0.9) * mix(vec3(1.0), lt, 0.4) : vec3(0.58, 0.6, 0.8));
	if (rock) lm = mix(lm, vec3(dot(lm, vec3(0.33))), 0.3);
	col = min(col * lm, vec3(1.0));
	// the edge turned away from the eye a little darker (as the ground)
	col *= mix(0.8, 1.0, smoothstep(0.03, 0.12, dot(n, vd)));
	col = day_tint(col);
	col = mist(col, wpos);
	ALBEDO = fogged_q(col, wpos, FOG_STEPS);
}
