// The cockpit panorama (Cockpit3D): the painted 360-degree equirectangular
// cockpit (assets/cockpit/panorama.png) on a sphere round the pilot's eye,
// sampled by direction; its glass is alpha 0 (the world shows through).
// Above the painting's top (about 60 degrees up) only the canopy's glass.
shader_type spatial;
// (drawn over everything but the stick: the plane's own model stands round
// the eye and shows only through the cut-out glass)
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled;

uniform sampler2D pano : filter_linear_mipmap, repeat_enable;
uniform float horizon_row = 432.0; // the painting's row at eye level
uniform float deg_px = 0.13975; // degrees a pixel (360 / width)
uniform vec2 size = vec2(2576.0, 1104.0);
uniform float night = 0.0;
uniform vec3 amb_col = vec3(1.0);
uniform float flash = 0.0;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 d = normalize(lp);
	float yaw = atan(d.x, -d.z); // 0: the nose, + to the right
	float el = degrees(asin(clamp(d.y, -1.0, 1.0)));
	vec2 uv = vec2(yaw / TAU + 0.5, (horizon_row - el / deg_px) / size.y);
	if (uv.y < 0.0 || uv.y > 1.0) discard;
	// (the seam behind the head: the gradient from a copy shifted half a turn)
	float u2 = fract(uv.x + 0.5);
	vec2 gx = vec2(dFdx(uv.x), dFdx(uv.y));
	vec2 gy = vec2(dFdy(uv.x), dFdy(uv.y));
	float gx2 = dFdx(u2);
	float gy2 = dFdy(u2);
	if (abs(gx2) < abs(gx.x)) gx.x = gx2;
	if (abs(gy2) < abs(gy.x)) gy.x = gy2;
	vec4 t = textureGrad(pano, uv, gx, gy);
	if (t.a < 0.02) discard;
	// (painted in daylight: the ambient tints it, dusk and night dim it)
	vec3 c = t.rgb * mix(vec3(1.0), amb_col, 0.35);
	c *= mix(vec3(1.0), vec3(0.32, 0.36, 0.5), night);
	c += vec3(1.0, 0.7, 0.4) * flash * 0.25;
	ALBEDO = c;
	ALPHA = t.a;
}
