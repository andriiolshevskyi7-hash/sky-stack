// The rock blocks of the Valdmark cliffs (RockBlocks): one six-sided prism
// shaped anew per block from its seed (INSTANCE_CUSTOM.x) - its corners
// pulled in and out, the break half way up and the top tilted - flat shaded
// (one normal a face, the light on each face in its own step, as the
// terrain's broken rock), the user's pixel-art cliff texture on the faces
// (1.25 m a texel, on the face's own upright plane), snow on the top with
// a ragged lip hanging 1..3 texture pixels down the faces. Shaded by the
// relief's shadows (marched over the heights), hazed like the ground.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D tex_cliff : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_snow : filter_linear_mipmap, repeat_enable;
const float CLIFF_TILE = 128.0 * 1.25;
const float SNOW_TILE = 128.0 * 2.5;

varying vec3 wpos;
varying float vtop;
varying float seed;

float hs(float s, float k) {
	return fract(sin(s * 12.9898 + k * 78.233) * 43758.5453);
}

// a corner of the block (local), from its corner k and ring (0 base, 0.5
// middle, 0.75 bevel, 1 top): every ring's corners turned and pulled a
// little differently, so the faces twist and break at uneven angles
vec3 corner(float s, float k, float ring) {
	float a = 6.2831853 * k / 6.0 + (hs(s, k) - 0.5) * 0.7 + (hs(s, k + ring * 10.0 + 3.0) - 0.5) * 0.35;
	float r = 0.5 * (0.7 + 0.55 * hs(s, k + 7.0));
	vec2 tl = (vec2(hs(s, 41.0), hs(s, 43.0)) - 0.5) * 0.9;
	float ytop = 1.0 + dot(tl, vec2(cos(a), sin(a)) * r) + (hs(s, k + 51.0) - 0.5) * 0.12;
	float y;
	if (ring < 0.25) {
		y = -0.4;
		r *= 1.05;
	} else if (ring < 0.6) {
		y = 0.3 + 0.35 * hs(s, 21.0) + (hs(s, k + 31.0) - 0.5) * 0.3;
		r *= 0.95 + 0.3 * hs(s, k + 13.0);
	} else if (ring < 0.9) {
		// the bevel: a little under the top, the corner cut back
		y = ytop - 0.1 - 0.15 * hs(s, k + 61.0);
		r *= 0.85 + 0.2 * hs(s, k + 67.0);
	} else {
		y = ytop;
		r *= 0.45 + 0.35 * hs(s, k + 17.0);
	}
	return vec3(cos(a) * r, y, sin(a) * r);
}

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	float k = round(COLOR.r * 8.0);
	vec3 p;
	if (COLOR.b > 0.5) {
		// the cap's centre off the middle and raised: the top a low
		// ridge of facets, not a flat slab
		p = vec3((hs(seed, 81.0) - 0.5) * 0.25, 1.05 + 0.1 * hs(seed, 61.0), (hs(seed, 83.0) - 0.5) * 0.25);
	} else {
		p = corner(seed, k, COLOR.g);
	}
	VERTEX = p;
	wpos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	// the top edge above this corner (world height): for the snow's lip
	vec3 pt = COLOR.b > 0.5 ? p : corner(seed, k, 1.0);
	vtop = (MODEL_MATRIX * vec4(pt, 1.0)).y;
}

// the relief's height (the coarse map and the detail, as the terrain's)
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float size = 80000.0;

float HP(vec2 xz) {
	return textureLod(hmap, xz / size + 0.5, 0.0).r + det_res(xz);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	vec3 vd = normalize(cam_pos - wpos);
	if (dot(n, vd) < 0.0) n = -n;
	vec3 col;
	bool rock = true;
	// (far away more of its faces snowy: no dark speckle from high up)
	float far_k = smoothstep(1000.0, 3000.0, length(wpos - cam_pos));
	if (n.y > mix(0.62, 0.35, far_k)) {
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
	if (has_det) {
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
	float b = steps3(max(dot(n, sd), 0.0) * sh * light_strength());
	// the palette's tone by the light step (as the ground)
	col = paint(col, b);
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
