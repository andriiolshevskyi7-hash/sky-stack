shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

varying vec3 point;
void vertex() {
	point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	float fall = COLOR.r;
	float edge = abs(UV.x);
	vec2 flow = vec2(.021*UV.y-TIME*(.14+.41*fall),UV.x);
	vec2 ripple = texture(water_nrm,flow*vec2(.7,1.6)).rg;
	float wave = texture(water_nrm,flow*vec2(.37,3.7)+ripple*.17).b;
	if (COLOR.g > .5 && wave+.5*ripple.r < .38+.008*UV.y+.22*edge) discard;
	float crest = smoothstep(.64,.78,.33*ripple.r+.67*wave+.20*fall+.12*edge);
	vec3 seam = mix(vec3(.04,.42,.58),vec3(.16,.82,.70),smoothstep(.1,.95,edge+.18*ripple.g));
	vec3 water = mix(seam,vec3(.92,.98,1.),min(1.,.13*fall+.43*step(.85,fall)+.67*crest));
	water = mix(vec3(.67,.79,.91),water,alpine_light);
	ALBEDO = fogged(summer_lit(water),point);
}
