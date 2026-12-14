// The artist's rock kit (RockKit, rock_kit_01.png): faceted columns, flat
// lit per face in the palette's steps (the lit face the warm tone, the
// shaded ones the cold), the user's cliff texture on each face's own
// upright plane (1.25 m a texel, never stretched), snow on the tops and
// shelves with a ragged lip hanging 1..3 texture pixels down the faces,
// the dark core behind the columns in the deepest shade. Shaded by the
// relief's shadows, hazed like the ground.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D tex_cliff : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_snow : filter_linear_mipmap, repeat_enable;
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float size = 80000.0;
uniform bool relief_shadow = true;
// the cliff texture's detail in the palette (as the trial's ground stone)
uniform float tex_k = 2.3;
// the snow's lip hanging from a top edge: 1..3 times this (model metres;
// ~1.5% of the model's height, as on the sheet)
uniform float lip_m = 1.2;
const float CLIFF_TILE = 128.0 * 1.25;
const float SNOW_TILE = 128.0 * 2.5;

varying vec3 wpos;
varying float ly;
varying float ltop;
varying float vcore;
varying float sy;

float hs(float s, float k) {
	return fract(sin(s * 12.9898 + k * 78.233) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hs(i.x, i.y), hs(i.x + 1.0, i.y), f.x), mix(hs(i.x, i.y + 1.0), hs(i.x + 1.0, i.y + 1.0), f.x), f.y);
}

float HP(vec2 xz) {
	return textureLod(hmap, xz / size + 0.5, 0.0).r + det_res(xz);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ly = VERTEX.y;
	ltop = UV.x;
	vcore = UV.y;
	sy = length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	vec3 vd = normalize(cam_pos - wpos);
	if (dot(n, vd) < 0.0) n = -n;
	vec3 col;
	if (vcore > 0.5) {
		// the gaps between the columns: the deepest shade
		col = tone(P_ROCK, 0.2);
	} else {
		// (snow on the flat tops; on the sloping faces in patches, on the
		// texture's pixel grid)
		vec2 sq = floor(wpos.xz / 1.25);
		bool snow = n.y > 0.93 || (n.y > 0.72 && vn(sq / 4.0) > mix(0.75, 0.3, smoothstep(0.72, 0.93, n.y)));
		vec2 fh = normalize(n.xz + 1e-4);
		float fa = round(atan(fh.y, fh.x) / (PI * 0.25)) * (PI * 0.25);
		vec2 tw = vec2(dot(wpos.xz, vec2(-sin(fa), cos(fa))), -wpos.y) / CLIFF_TILE;
		if (!snow) {
			// the lip: 1..3 texture pixels under the face's top edge,
			// ragged by the texture's pixel columns
			float colm = floor(tw.x * 128.0);
			float lip = (1.0 + floor(3.0 * hs(colm, floor(ltop)))) * lip_m;
			if (ltop - ly < lip) snow = true;
		}
		col = snow ? texture(tex_snow, wpos.xz / SNOW_TILE).rgb : texture(tex_cliff, tw).rgb;
		// (the texture's snowy texels not as speckle on the stone)
		if (!snow) col = min(mix(vec3(dot(col, vec3(0.3, 0.5, 0.2))), col, 0.5) * vec3(1.06, 1.0, 0.98), vec3(0.58));
		vec3 sd = light_dir();
		float sh = 1.0;
		if (relief_shadow && has_det) {
			vec3 p = wpos + n * 3.0 + vec3(0.0, 2.0, 0.0);
			float t = 14.0;
			for (int i = 0; i < 12; i++) {
				vec3 q = p + sd * t;
				if (q.y > 3200.0) break;
				if (q.y < HP(q.xz)) {
					sh = 0.0;
					break;
				}
				t *= 1.4;
			}
		}
		float l = max(dot(n, sd), 0.0) * sh * light_strength();
		float b = steps3(l);
		// (the stone's lit warm tone only on the faces right at the light)
		if (!snow && b > 1.5 && l < 0.7) b = 1.0;
		col = snow ? paint(col, b) : paint_k(col, b, tex_k);
		if (!snow && b > 1.5 && l > 0.9) col = palc(P_ACCENT);
	}
	if (alpine_light > .5 && wpos.y < 1150.) {
		float moss = smoothstep(.57,.90,n.y);
		vec3 shale = mix(vec3(.19,.28,.36),vec3(.68,.61,.47),col.g);
		vec3 grass = mix(vec3(.12,.32,.19),vec3(.54,.65,.26),col.g);
		col = mix(summer_lit(mix(shale,grass,moss)),col,smoothstep(850.,1150.,wpos.y));
	}
	float dist_eye = distance(cam_pos,wpos);
	if (dist_eye < 520. && gfx_quality > .5) {
		vec2 uv_brush = vec2(wpos.x + .7*wpos.z + .45*wpos.y,wpos.y);
		float mark = pigment(uv_brush/vec2(.64,3.6));
		col *= 1. + .32*(mark-.5)*(1.-smoothstep(160.,520.,dist_eye));
	}
	col = day_tint(col);
	col = mist(col, wpos);
	ALBEDO = fogged(col, wpos);
}
