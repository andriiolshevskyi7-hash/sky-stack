shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
#include "res://shaders/brush.gdshaderinc"
#include "res://shaders/pixel_palette.gdshaderinc"

varying vec3 pos;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(pos),dFdy(pos)));
	if (dot(n,cam_pos-pos)<0.0) n = -n;
	float m = COLOR.a;
	float light = 2.*smoothstep(-.38,.88,dot(n,light_dir()));
	float sun = (1.0-night)*(1.0-0.55*overcast);
	vec3 tint = mix(vec3(0.52,0.57,0.79),vec3(1.0,0.94,0.87),light*0.5);
	vec3 c = COLOR.rgb*tint*vec3(1.15,1.10,1.02);
	float dusk = 1.0-smoothstep(0.08,0.38,sun_dir.y);
	if (abs(m-0.80)<0.012) {
		c = COLOR.rgb*tint;
		c *= .93+.09*hash12(floor(pos.xz/vec2(3.2,1.4)));
	} else if (abs(m-0.84)<0.012) {
		c = mix(vec3(.46,.43,.38),vec3(.83,.74,.56),smoothstep(0.44,1.0,UV.x));
		c -= 0.11*(1.0-smoothstep(0.07,0.17,abs(UV.x-0.31)));
	} else if (abs(m-0.91)<0.012) {
		// Broken vertical seams and snow caught on shallow ledges.
		float face = abs(n.x)>abs(n.z) ? pos.z : pos.x;
		vec2 cell = floor(vec2(face+0.24*pos.y,pos.y)/vec2(4.0,6.0));
		float grain = hash12(cell);
		float seam = hash12(vec2(cell.x,floor(cell.y/4.0)));
		c = mix(vec3(0.18,0.20,0.32),vec3(0.43,0.47,0.62),0.36*light+0.42*seam+0.22*grain);
		if (grain+0.32*n.y>1.01) c = vec3(.36,.48,.22);
	} else if (abs(m-0.94)<0.012) {
		float face = abs(n.x)>abs(n.z) ? pos.z : pos.x;
		float row = floor(pos.y/5.0);
		vec2 stone = vec2(face/11.0+mod(row,2.0)*0.5,pos.y/5.0);
		float seam = float(fract(stone.x)<0.07 || fract(stone.y)<0.15);
		c *= 0.86+0.27*hash12(floor(stone))-0.3*seam;
	} else if (abs(m-0.88)<0.012) {
		c = mix(vec3(.08,.51,.61),vec3(.36,.74,.63),smoothstep(0.67,1.0,abs(UV.x)));
		c += 0.06*step(0.82,hash12(floor(pos.xz/vec2(11.0,3.0))));
	}
	c *= mix(vec3(0.28,0.34,0.57),vec3(1.0),0.42*(1.0-night)+sun*0.58);
	if (abs(m-0.60)<0.012 || abs(m-0.50)<0.012) {
		float lit = m<0.55 ? 1.0 : 0.59+0.41*dusk;
		c = mix(vec3(.11,.29,.36),vec3(1.,.75,.40),lit*dusk);
	}
	if (abs(m-.71)<.015 || abs(m-.74)<.015) {
		// Window, hinged shutters, muntins and a flower box in one quad.
		vec2 q = abs(UV);
		c = mix(vec3(.08,.22,.29),vec3(.36,.57,.60),smoothstep(-4.,4.,UV.y));
		c = mix(c,vec3(1.,.72,.34),dusk*step(.73,m));
		if (q.x > 2.45 || q.y > 3.9 || q.x < .18 || q.y < .18) c = vec3(.88,.77,.55)*tint;
		if (q.x > 2.8) c = mix(vec3(.09,.26,.24),vec3(.17,.39,.33),smoothstep(.10,.33,fract(UV.y*1.35)))*tint;
		if (m > .73 && UV.y < -2.4 && q.x < 3.25) {
			float bloom = pigment(UV*1.62);
			c = UV.y < -3.55 ? vec3(.58,.27,.15) : mix(vec3(.22,.41,.13),vec3(.99,.31,.32),smoothstep(.42,.63,bloom));
		}
		c = summer_lit(c);
	} else if (m > .76) {
		float roof = float(abs(m-.80)<.012);
		c = wash_surface(c,pos,roof,distance(cam_pos,pos));
		if (roof > .5) c = mix(c,summer_lit(vec3(.78,.85,.93)),(1.-alpine_light)*smoothstep(.3,.8,n.y));
	}
	ALBEDO = fogged(c,pos);
}
