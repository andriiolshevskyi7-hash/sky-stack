// The airfield's ground (Airfield.ground image, a texel a metre): the
// runway's asphalt and its markings, the apron's concrete slabs, the
// taxiways and their yellow lines, packed snow, wheel ruts and snow banks
// - painted with the palette like the terrain under it (the same snow and
// stone ramps, the light's hard step), a hair above the ground.
// The image: R the tone (snow: an offset on the snow ramp, stone: its
// place on the stone ramp), G the kind (0 snow, 0.5 stone, 1 the yellow
// paint), A where there is anything.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

uniform sampler2D ground : filter_nearest, repeat_disable;

uniform vec2 parking[5];
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// (kept above the terrain's coarser rings far off)
	float d = length(wpos - cam_pos);
	VERTEX.y += 0.25 + d * 0.0016;
	wpos.y += 0.25 + d * 0.0016;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float wash(vec2 p) {
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	vec2 i = floor(p);
	return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),
		mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y);
}

void fragment() {
	vec4 g = texture(ground, UV);
	if (g.a < 0.5) discard;
	vec2 px = floor(UV * vec2(textureSize(ground, 0)));
	float j = (h21(px) - 0.5) * 0.12;
	float b = steps3(max(light_dir().y, 0.0) * light_strength() + 0.08);
	vec3 col;
	if (g.g < 0.25) {
		float drift = wash(wpos.xz / vec2(25.,8.));
		float value = smoothstep(.08,.98,g.r + .18*(drift-.5));
		col = summer_lit(mix(vec3(.48,.62,.79),vec3(.99,.97,.90),value));
	} else if (g.g < 0.75) {
		// concrete and asphalt: the stone ramp's lightness in the snow's
		// shade hue (grey-violet as on the plan, not the rock's brown)
		vec3 rk = tone(P_ROCK, g.r * 3.0 + (b - 1.5) * 0.35 + j);
		vec3 sh = tone(P_SNOW, 0.6);
		float lr = dot(rk, vec3(0.3, 0.59, 0.11));
		float ls = max(dot(sh, vec3(0.3, 0.59, 0.11)), 0.01);
		col = mix(rk, sh * (lr / ls), 0.8);
	} else {
		vec3 st = palc(P_SNOW + 3) / vec3(0.86, 0.86, 0.96);
		col = vec3(0.86, 0.7, 0.32) * st * (b > 0.5 ? 1.0 : 0.75);
	}
	if (alpine_light > 0.0) {
		vec3 paint = vec3(0.88,0.64,0.23);
		if (g.g < 0.25) {
			paint = g.r > 0.81 ? vec3(0.99,0.93,0.77) : vec3(0.70,0.56,0.34) * (0.61 + g.r);
			if (g.r > 0.75 && g.r < 0.81) paint = vec3(0.46,0.56,0.22);
		} else if (g.g < 0.75) {
			paint = vec3(0.12,0.17,0.22) + vec3(0.80,0.72,0.56)*g.r;
		}
		// Project the parked tourers onto the apron. Soften away from the wheels.
		vec2 local = (UV-.5)*vec2(textureSize(ground,0));
		if (local.x > -300. && local.x < -36. && local.y > -46. && local.y < 52.) {
			float grain = wash(local*vec2(2.,5.));
			float stain = wash(local*.21)+.36*grain;
			vec2 slab = (local-4.5)/8.;
			vec2 edges = abs(fract(slab+.006*grain+.008*stain+.5)-.5);
			float joint = 1.-smoothstep(.003,.012+fwidth(slab.x),min(edges.x,edges.y));
			vec3 stone = mix(vec3(.57,.60,.59),vec3(.94,.83,.66),.25+.51*stain);
			stone += .061*(h21(floor(slab))-.5)+.043*(grain-.5);
			stone *= 1.-.39*joint;
			stone *= mix(vec3(.47,.58,.72),vec3(1.),smoothstep(-43.,-29.,local.y+stain));
			float border = min(min(local.y-28.,50.-local.y),min(-176.-local.x,abs(local.x+232.)-15.));
			border = max(border,-36.-local.y);
			float grass = smoothstep(-1.,1.,border+3.*(stain-.65));
			paint = mix(stone,mix(vec3(.13,.29,.19),vec3(.65,.72,.24),.73*stain),grass);
		}
		float shadow = 0.0;
		for (int i=0; i<5; i++) {
			vec2 q = local-parking[i];
			if (max(abs(q.x),abs(q.y))>31.) continue;
			vec2 r = q + vec2(5.,2.);
			float body = length((r+vec2(0.,2.))/vec2(3.1,19.));
			float wings = length((r+vec2(0.,5.))/vec2(22.,5.2));
			float tail = length((r-vec2(0.,14.))/vec2(8.,3.));
			float contact = length(vec2(abs(q.x)-4.3,q.y+8.));
			shadow = max(shadow,1.-smoothstep(.76,1.22,min(body,min(wings,tail))));
			shadow = max(shadow,1.-smoothstep(.4,2.4,contact));
		}
		paint *= mix(vec3(1.),vec3(.44,.55,.72),shadow);
		col = mix(col,summer_lit(paint+j*0.18),alpine_light);
	}
	ALBEDO = fogged(col, wpos);
}
