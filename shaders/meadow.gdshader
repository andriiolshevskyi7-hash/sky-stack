shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D flowers : filter_linear_mipmap, repeat_disable;
varying vec3 world;
varying vec2 tint;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float phase = dot(base.xz,vec2(.36,.14));
	float breeze = sin(phase+TIME*1.7)+.4*sin(phase*1.6+TIME*2.7);
	float tip = 1.-UV.y;
	float grow = alpine_light*(1.-smoothstep(185.,320.,distance(base,cam_pos)));
	VERTEX.y = (VERTEX.y+.42)*grow;
	VERTEX.x += .048*breeze*tip*tip;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	tint = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 uv = UV;
	if (tint.x<.5) uv.x=1.-uv.x;
	vec4 petal = texture(flowers,uv);
	if (petal.a<.43) discard;
	vec3 color = petal.rgb*(.78+.29*tint.y);
	color *= mix(vec3(1.09,1.04,.98),vec3(.46,.69,.78),smoothstep(.44,.95,UV.y));
	ALBEDO = fogged(summer_lit(color),world);
}
