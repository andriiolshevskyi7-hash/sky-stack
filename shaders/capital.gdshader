shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

varying vec3 pos;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(pos),dFdy(pos)));
	if (dot(n,cam_pos-pos)<0.0) n = -n;
	float m = COLOR.a;
	float light = steps3(max(dot(n,normalize(vec3(-0.65,0.82,0.52))),0.0)+0.06);
	float sun = (1.0-night)*(1.0-0.55*overcast);
	vec3 tint = mix(vec3(0.52,0.57,0.79),vec3(1.0,0.94,0.87),light*0.5);
	vec3 c = COLOR.rgb*tint*vec3(0.90,0.93,1.0);
	float dusk = 1.0-smoothstep(0.08,0.38,sun_dir.y);
	if (abs(m-0.80)<0.012) {
		// Blue-white broken snow, with a warm rim on the lit pitches.
		float fleck = hash12(floor(pos.xz/2.5));
		c = mix(vec3(0.48,0.56,0.77),vec3(0.95,0.94,1.0),0.14+0.30*light);
		c += (floor(fleck*3.0)-1.0)*0.041;
	} else if (abs(m-0.84)<0.012) {
		c = mix(vec3(0.43,0.46,0.58),vec3(0.72,0.76,0.87),smoothstep(0.44,1.0,UV.x));
		c -= 0.11*(1.0-smoothstep(0.07,0.17,abs(UV.x-0.31)));
	} else if (abs(m-0.91)<0.012) {
		// Broken vertical seams and snow caught on shallow ledges.
		float face = abs(n.x)>abs(n.z) ? pos.z : pos.x;
		vec2 cell = floor(vec2(face+0.24*pos.y,pos.y)/vec2(4.0,6.0));
		float grain = hash12(cell);
		float seam = hash12(vec2(cell.x,floor(cell.y/4.0)));
		c = mix(vec3(0.18,0.20,0.32),vec3(0.43,0.47,0.62),0.36*light+0.42*seam+0.22*grain);
		if (grain+0.32*n.y>1.01) c = vec3(0.59,0.65,0.82);
	} else if (abs(m-0.94)<0.012) {
		float face = abs(n.x)>abs(n.z) ? pos.z : pos.x;
		float row = floor(pos.y/5.0);
		vec2 stone = vec2(face/11.0+mod(row,2.0)*0.5,pos.y/5.0);
		float seam = float(fract(stone.x)<0.07 || fract(stone.y)<0.15);
		c *= 0.86+0.27*hash12(floor(stone))-0.3*seam;
	} else if (abs(m-0.88)<0.012) {
		c = mix(vec3(0.19,0.35,0.52),vec3(0.71,0.81,0.91),smoothstep(0.67,1.0,abs(UV.x)));
		c += 0.06*step(0.82,hash12(floor(pos.xz/vec2(11.0,3.0))));
	}
	c *= mix(vec3(0.28,0.34,0.57),vec3(1.0),0.42*(1.0-night)+sun*0.58);
	if (abs(m-0.60)<0.012 || abs(m-0.50)<0.012) {
		float lit = m<0.55 ? 1.0 : 0.59+0.41*dusk;
		c = mix(vec3(0.14,0.16,0.26),vec3(1.0,0.75,0.40),lit);
	}
	ALBEDO = fogged(c,pos);
}
