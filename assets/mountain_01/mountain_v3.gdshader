shader_type spatial;
// Світло намальоване в текстурах, тому unshaded. source_color не ставимо: гра рахує кольори в екранному просторі.
render_mode unshaded, cull_back;

uniform sampler2D tex_main : filter_linear_mipmap, repeat_disable;    // front або back
uniform sampler2D tex_side : filter_linear_mipmap, repeat_disable;    // right або left
uniform sampler2D tex_detail : filter_linear_mipmap, repeat_enable;   // rock_detail, сіра, 0.5 = без змін
uniform sampler2D tex_grass : filter_linear_mipmap, repeat_enable;    // трава, як на землі гри
uniform float detail_scale = 1.6;   // повторів на одиницю моделі
uniform float detail_power : hint_range(0.0, 1.0) = 0.45;
uniform float grass_scale = 0.8;
uniform vec3 grass_tint = vec3(1.0);
uniform vec3 tint = vec3(1.0);      // день = білий, ніч = темно-синій

varying vec3 mpos;
varying vec3 mnrm;
varying flat float side_view; // 0 = камера спереду або ззаду, 1 = збоку

void vertex() {
	mpos = VERTEX;
	mnrm = NORMAL;
	// Напрям камери в координатах гори. Перед моделі дивиться на +Z.
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float s2 = cam.x * cam.x / max(cam.x * cam.x + cam.z * cam.z, 0.0001);
	side_view = smoothstep(0.5, 0.9, s2);
}

vec3 overlay(vec3 a, float b) {
	return mix(2.0 * a * b, 1.0 - 2.0 * (1.0 - a) * (1.0 - b), step(0.5, a));
}

void fragment() {
	// COLOR.r = схильність до бокового малюнка, COLOR.g = розтяг основного,
	// COLOR.b = трава біля землі, COLOR.a = 1 - розтяг бокового
	float k = smoothstep(0.38, 0.62, COLOR.r + side_view * 1.3 - 0.65);
	float stretched = mix(COLOR.g, 1.0 - COLOR.a, k);
	vec3 paint = mix(texture(tex_main, UV).rgb, texture(tex_side, UV2).rgb, k);
	vec3 soft = mix(textureLod(tex_main, UV, 5.0).rgb, textureLod(tex_side, UV2, 5.0).rgb, k);
	vec2 w = abs(mnrm.xz) + 0.001;
	w /= w.x + w.y;
	float d = texture(tex_detail, mpos.zy * detail_scale).r * w.x + texture(tex_detail, mpos.xy * detail_scale).r * w.y;
	vec3 c = mix(paint, overlay(soft, d), stretched);
	c = mix(c, overlay(c, d), detail_power);
	c = mix(c, texture(tex_grass, mpos.xz * grass_scale).rgb * grass_tint, COLOR.b);
	ALBEDO = c * tint;
}
