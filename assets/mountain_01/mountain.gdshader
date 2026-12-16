shader_type spatial;
// Світло вже намальоване в текстурах, тому unshaded.
render_mode unshaded, cull_disabled;

uniform sampler2D tex_main : source_color, filter_linear_mipmap_anisotropic, repeat_disable; // front або back
uniform sampler2D tex_side : source_color, filter_linear_mipmap_anisotropic, repeat_disable; // right або left
uniform vec3 tint : source_color = vec3(1.0); // день = білий, ніч = темно-синій

void fragment() {
	vec3 a = texture(tex_main, UV).rgb;
	vec3 b = texture(tex_side, UV2).rgb;
	ALBEDO = mix(a, b, COLOR.r) * tint;
}
