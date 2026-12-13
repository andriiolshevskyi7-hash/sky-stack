// The firs (FirForest), as on zone_01 / zone_06: ragged tiers wearing the
// user's pixel-art needles texture (tex_fir_needles, 64 px grid), flat
// shaded (one normal a face) with the light in hard steps like the ground,
// snow lying on the upper part of each tier with a scalloped edge, the
// trunk dark, the tiers' undersides in shade; hazed like the ground.
// INSTANCE_CUSTOM: x, y random per tree, z its scale.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/autumn.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

uniform sampler2D tex_needles : filter_nearest_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 lpos;
varying vec2 rnd;
varying float tier_v;
varying float trunk;
varying flat vec2 autumn_tree;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	rnd = INSTANCE_CUSTOM.xy;
	tier_v = COLOR.g;
	trunk = COLOR.r;
	// Root position keeps the colour consistent across the whole crown.
	vec3 root = MODEL_MATRIX[3].xyz;
	float season = autumn_weight(root);
	float gold = season > 0.0 ? step(0.52, larch(root.xz) + rnd.y - 0.5) : 0.0;
	autumn_tree = vec2(season, gold);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	vec3 vd = normalize(cam_pos - wpos);
	// (a tier's outer face always looks up; seen from its other side the
	// eye is under the tier)
	if (trunk > 0.5 ? dot(n, vd) < 0.0 : n.y < 0.0) n = -n;
	vec3 sd = light_dir();
	float under = trunk < 0.5 && dot(n, vd) < 0.0 ? 1.0 : 0.0;
	float b = steps3(max(dot(n, sd), 0.0) * light_strength() * (1.0 - under) + 0.12);
	vec3 col;
	if (trunk > 0.5) {
		col = palc(P_JOINT);
	} else {
		// the needles in the palette's fir tones (dark blue-green as on the
		// concepts), the texture's detail a little up and down the ramp
		float nl = dot(texture(tex_needles, UV + rnd).rgb, vec3(0.3, 0.59, 0.11));
		col = tone(P_FIR, 1.0 + b + clamp((nl - 0.3) * 2.2, -0.8, 0.8));
		// snow on the upper part of each tier, its edge scalloped round
		// the tree, more on some trees than others (not underneath)
		float ang = atan(lpos.z, lpos.x);
		float edge = 0.38 + 0.12 * sin(ang * 9.0 + rnd.x * 6.28) + (rnd.y - 0.5) * 0.25;
		// (farther off the tiers' snow thins: the forest reads as a dark
		// mass, as on the concepts, not a white speckle)
		edge -= 0.3 * smoothstep(350.0, 800.0, length(cam_pos - wpos));
		// Near the harbour, powder collects on the exposed branch tips
		// below the overlapping crown, with the needles breaking the lip.
		vec2 port = wpos.xz - vec2(-10240.0, 5120.0);
		float coastal = (1.0 - smoothstep(1220.0, 2200.0, length(port))) * (1.0 - smoothstep(450.0, 1150.0, length(cam_pos - wpos)));
		edge += coastal * (0.32 + clamp((nl - 0.3) * 0.9, -0.22, 0.23));
		// The lower boughs protrude from under the tier above them.
		// Break up their snow with the painted needles at branch scale.
		float crust = texture(tex_needles, UV * 2.8 + rnd).g;
		float scallop = 0.12 * sin(ang * 16.0 + lpos.y * 0.75) + 0.35 * (crust - 0.32);
		float bough = 1.0 - smoothstep(310.0, 530.0, length(cam_pos - wpos));
		edge += coastal * bough * (0.15 + scallop);
		if (tier_v < edge && under < 0.5) col = tone(P_SNOW, 1.0 + b);
		// (zone_01: a cap of snow on the crown; only close up - farther
		// off the caps would speckle the dark forest white)
		if (lpos.y > 34.0 * (0.8 + 0.06 * rnd.x) && under < 0.5 && length(cam_pos - wpos) < 450.0) col = tone(P_SNOW, 1.4 + b);
		float season = autumn_tree.x;
		if (season > 0.0) {
			float gold = autumn_tree.y;
			vec3 needles = autumn_wood(gold, b) * (0.81 + 0.36 * tier_v + 0.35 * (nl - 0.3));
			col = mix(col, needles, season);
		}
		col = mix(col, tone(P_FIR, 0.0), under * 0.6);
	}
	float bay = 1.0 - smoothstep(2050.0, 3650.0, distance(wpos.xz, vec2(-10240.0,5120.0)));
	float snow = smoothstep(0.37,0.54,col.g);
	col *= mix(vec3(1.0), mix(vec3(0.63,0.68,0.76),vec3(0.75,0.79,0.92),snow), bay*(1.0-night));
	col = day_tint(col);
	col = mist(col, wpos);
	ALBEDO = fogged_q(col, wpos, FOG_STEPS);
}
