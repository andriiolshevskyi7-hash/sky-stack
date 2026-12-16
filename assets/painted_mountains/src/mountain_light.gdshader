shader_type spatial;
// Легка версія: рівно 2 звернення до текстури на піксель, один матеріал на гору.
// Світло намальоване, тому unshaded. source_color не ставимо: гра рахує кольори в екранному просторі.
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable; // m01_atlas або m02_atlas
uniform vec3 ground_color = vec3(0.36, 0.51, 0.23);              // колір землі гри біля підніжжя
uniform vec3 tint = vec3(1.0);                                  // день = білий, ніч = темно-синій

varying float pick;
varying float ground;

void vertex() {
	// Напрям камери в координатах гори. Перед моделі дивиться на +Z.
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float s2 = cam.x * cam.x / max(cam.x * cam.x + cam.z * cam.z, 0.0001);
	pick = COLOR.r + smoothstep(0.5, 0.9, s2) * 1.3 - 0.65; // який малюнок: основний чи боковий
	ground = COLOR.b;                                       // перехід у колір землі
}

void fragment() {
	vec3 c = mix(texture(atlas, UV).rgb, texture(atlas, UV2).rgb, smoothstep(0.38, 0.62, pick));
	ALBEDO = mix(c, ground_color, ground) * tint;
}
