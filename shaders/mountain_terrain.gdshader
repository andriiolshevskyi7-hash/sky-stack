// Winter mountain terrain (MountainWorld) from a heightmap: deep snow,
// bare rock ribs on the steep faces with snow on the ledges and in the
// gullies, the valley road and the front trenches; lit by the sun in soft bands with shadows
// marched across the heightmap, sky fill, cloud shadows, haze.
//
// Rendered at a low pixel resolution, so everything small is band-limited
// by the size of one screen pixel on the ground (`px`): edges are
// antialiased over a pixel, and a detail fades into its average tone before
// it gets smaller than a couple of pixels - nothing flickers as the camera
// moves.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/common.gdshaderinc"

uniform vec4 siver_roads[3]; // crossing centre and road direction
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float size = 24000.0;
uniform float hn = 1024.0; // heightmap texels per side
uniform float snowline = 950.0;
uniform float fields_h = 300.0;
uniform float k = 1.3; // scale of the ground detail
uniform float top_h = 4600.0; // highest peak: shadow rays stop above it
uniform bool winter = true; // (the only style this world has)
// The Valdmark map: rings of detail (odd vertices on a ring's outer edge
// take their neighbours' average, see MountainWorld._build_rings) and a
// feature map instead of the old valley formula (no valley road or trenches)
uniform bool rings = false;
uniform bool has_feat = false;
uniform sampler2D feat : filter_linear, repeat_disable;

// The pixel-art style (PROMPT_MAP_STYLE) over the whole Valdmark map
// (`style_rect` x0, z0, x1, z1, faded over `style_fade`): the relief itself
// makes the cliffs (the detail's broken rock and gorge walls), the shader
// only colours it in big clean areas from the zone concepts' palette: snow on
// whatever is gentle enough to hold it, rock on the steep, light in three
// hard steps; the fir groves are FirForest's trees (all of them in 3D), here
// only their average tone once they get smaller than a few pixels.
uniform bool style2 = false;
uniform vec4 style_rect = vec4(0.0);
// the mountains from the artist's stamps (PROMPT_MOUNTAIN_STAMPS), all over
// Valdmark: from height x (none) to y (whole) their look - big faces of rock
// where they are steep and along the aretes, the rest under big masses of
// snow with crisp edges; below, the valleys and the plain as before (y 0:
// none)
uniform vec2 style_h = vec2(0.0);
float style_k(float h) {
	return style_h.y > 0.0 ? smoothstep(style_h.x, style_h.y, h) : 0.0;
}
uniform float style_fade = 600.0;
// The fir groves over the detail's area (MountainWorld.VALDMARK_GROVES,
// 15.6 m a texel: 1 where firs stand)
uniform sampler2D grove_tex : filter_linear, repeat_disable;
// the pixel-art textures (MountainWorld.TEXTURES, mipmapped in code)
uniform sampler2D tex_snow : filter_nearest_mipmap, repeat_enable;
uniform sampler2D tex_snow_rocks : filter_nearest_mipmap, repeat_enable;
uniform sampler2D tex_cliff : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_slope : filter_nearest_mipmap, repeat_enable;
uniform sampler2D tex_forest_top : filter_nearest_mipmap, repeat_enable;

#include "res://shaders/pixel_palette.gdshaderinc"
#include "res://shaders/valley_mist.gdshaderinc"

// a fir's crown across (FirForest: TREE_H 34 m, the lowest tier 0.33 of it
// in radius)
uniform float tree_range = 6000.0;
const float TREE_PX = 22.0;

varying vec3 wpos;

float HC(vec2 xz) {
	return textureLod(hmap, xz / size + 0.5, 0.0).r;
}

float H(vec2 xz) {
	return HC(xz) + det_res(xz);
}

// The detail's faceted normal: the plane of the texel grid's triangle the
// point lies in (one normal a face, so the light falls on each face of a
// rock block in its own step - PROMPT_MOUNTAINS). Only close up (the
// detail's full weight there).
float det_corner(ivec2 i, ivec2 m) {
	ivec2 c = clamp(i, ivec2(0), m) * 2;
	vec2 p = det_rect.xy + (vec2(c) + 0.5) * (det_rect.z / det_rect.w);
	return HC(p) + texelFetch(det_tex, c, 0).r * 255.0 - 128.0;
}

vec3 facet_n(vec2 xz) {
	// (over 2 x 2 texels: a texel's own triangles are slivers on a wall)
	float N = det_rect.w * 0.5;
	vec2 t = det_uv(xz) * N - 0.25;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - floor(t);
	ivec2 m = ivec2(int(N) - 1);
	float h00 = det_corner(i, m);
	float h10 = det_corner(i + ivec2(1, 0), m);
	float h01 = det_corner(i + ivec2(0, 1), m);
	float h11 = det_corner(i + ivec2(1, 1), m);
	float T = det_rect.z / N;
	vec2 g = f.x + f.y < 1.0 ? vec2(h10 - h00, h01 - h00) : vec2(h11 - h01, h11 - h10);
	return normalize(vec3(-g.x, T, -g.y));
}

// coverage of a shape `d` units inside its edge, antialiased over one pixel
float cover(float d, float px) {
	return clamp(d / px + 0.5, 0.0, 1.0);
}

// smooth value noise 0..1
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Streaks running straight down a slope: value noise in (across the face,
// height), narrow across and long down. A face looking along x spans z and
// one looking along z spans x; both are blended by the face's direction, so
// nothing swirls where the slope turns. Each octave fades into its average
// once a cell gets near a pixel across (measured on the coordinate itself,
// so steep faces seen edge-on fade too).
float streak1(float u, float y, vec2 per, float off) {
	vec2 q = vec2(u, y) / per;
	vec2 fw = fwidth(q);
	float kb = 1.0 - smoothstep(0.18, 0.4, max(fw.x, fw.y));
	return kb > 0.0 ? mix(0.5, vnoise(q + off), kb) : 0.5;
}

float streaks(vec2 xz, float y, float wx, float wz, vec2 per, float off) {
	float s = 0.0;
	if (wx > 0.02) s += wx * streak1(xz.y, y, per, off);
	if (wz > 0.02) s += wz * streak1(xz.x, y, per, off + 13.0);
	return s + 0.5 * (1.0 - step(0.02, wx) * wx - step(0.02, wz) * wz);
}

// The Valdmark plains: snowed-over fields in a patchwork (each a slightly
// different white, fences between them), wind drifts, conifer woods in
// clumps, reeds and willow scrub along the river. Every detail fades into
// its average tone before it gets near a pixel, so nothing shimmers.
vec3 plains(vec3 col, vec2 xz, float h, float px, vec3 n0) {
	float rd = texture(feat, xz / size + 0.5).r * 2550.0;
	// fields: a grid that turns slowly across the land
	float ang = vnoise(xz / 9000.0) * 3.0;
	vec2 fq = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * xz;
	vec2 fsz = vec2(260.0, 170.0);
	vec2 fc = floor(fq / fsz);
	float tone = hash12(fc + 7.0);
	float farm = smoothstep(0.35, 0.55, vnoise(xz / 5200.0 + 3.0)) * smoothstep(250.0, 500.0, rd);
	col *= 1.0 - farm * (0.035 * tone + 0.015 * step(0.8, tone));
	vec2 fe = abs(fract(fq / fsz) - 0.5) * fsz; // distance to the field's centre lines
	float edge = min(fsz.x * 0.5 - fe.x, fsz.y * 0.5 - fe.y); // to its edge
	float fence = cover(1.0 - edge, px) * (1.0 - smoothstep(3.0, 7.0, px)) + (1.0 - smoothstep(1.6, 4.0, edge)) * 0.25 * smoothstep(3.0, 7.0, px) * (1.0 - smoothstep(30.0, 60.0, px));
	col = mix(col, vec3(0.66, 0.66, 0.7), fence * farm * 0.7 * step(0.45, hash12(fc + 3.0)));
	// wind drifts and sastrugi
	col *= 0.965 + 0.05 * vnoise(xz / 340.0 + 1.7) + 0.02 * vnoise(xz / 61.0) * (1.0 - smoothstep(4.0, 10.0, px));
	// woods: clumps of dark firs, thinning at their edges, never on the
	// fields, the river banks or steep ground
	float wd = vnoise(xz / 2600.0 + 11.0) * 0.65 + vnoise(xz / 650.0 - 4.0) * 0.35;
	float wood = smoothstep(0.54, 0.64, wd) * (1.0 - farm * 0.8) * smoothstep(260.0, 420.0, rd) * smoothstep(0.75, 0.9, n0.y);
	if (wood > 0.0) {
		// a dark canopy (gaps where the wood thins), snow on single crowns
		vec3 fir = vec3(0.21, 0.27, 0.26);
		float gaps = vnoise(xz / 23.0) * 0.5 + vnoise(xz / 7.0) * 0.5 * (1.0 - smoothstep(2.0, 5.0, px));
		float canopy = smoothstep(0.0, 0.25, wood - (gaps - 0.5) * 0.5 - 0.1);
		vec3 c = mix(col, fir, canopy * 0.85);
		float tk = 1.0 - smoothstep(3.0, 7.0, px);
		if (tk > 0.0) {
			vec2 tc = floor(xz / 7.0);
			vec2 to = fract(xz / 7.0) - 0.5 - (vec2(hash12(tc + 1.0), hash12(tc + 2.0)) - 0.5) * 0.4;
			float crown = step(0.55, hash12(tc)) * cover(1.6 - length(to - vec2(0.08, -0.08)) * 7.0, px);
			c = mix(c, vec3(0.78, 0.8, 0.86), crown * canopy * tk * 0.8);
		}
		col = c;
	}
	// reeds and willow scrub along the river banks
	float scrub = (1.0 - smoothstep(200.0, 480.0, rd)) * mix(0.6, step(0.45, vnoise(xz / 40.0)), 1.0 - smoothstep(5.0, 12.0, px));
	col = mix(col, vec3(0.4, 0.38, 0.38), scrub * 0.55);
	return col * vec3(0.86, 0.87, 0.9);
}

float style_w(vec2 xz) {
	vec2 d = max(style_rect.xy - xz, xz - style_rect.zw);
	return 1.0 - smoothstep(0.0, style_fade, max(d.x, d.y));
}

// The pixel-art ground: returns the lit, hazed colour. Pixel-art textures
// (docs/art/textures, the user's; 128 px, 2.5 m a texel) picked by the
// slope with crisp, pixel-stepped edges: snow on the gentle ground, snow with
// stones steeper, a scree band, the cliff texture on the steep (projected on
// the wall's own face, upright); far away their mipmaps (nearest within a
// level: each a block's average) so they turn into their average tone
// instead of flickering. The light falls on them in three steps.
const float TEXEL = 2.5;
const float TEX_TILE = 128.0 * TEXEL;
// the rock close up: 1.25 m a texel
const float CLIFF_TILE = 128.0 * 1.25;
// tex_forest_top: a crown 8..10 m across (about 28 texels)
const float FOREST_TILE = 128.0 * 0.32;

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Painted rock facets: a Voronoi of angular plates on the face's plane,
// each tilted its own way (so the sun picks some out and leaves others in
// shade), with a fine crack along their edges. Returns (the plate's light
// against the broad face's, the distance to its edge in cells).
vec2 rock_facets(vec2 p, vec3 nb, vec3 t1, vec3 t2, vec3 sd) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best = ip;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = 0.12 + 0.76 * vec2(hash12(ip + g), hash12(ip + g + 17.31));
			vec2 r = g + o - fp;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best = ip + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	// (neighbours tilted much alike: the light breaks into broad angular
	// planes, not a paving of single stones)
	vec2 tl = vec2(vnoise(best * 0.31 + 2.3), vnoise(best * 0.31 + 8.9)) * 2.4 - 1.2;
	tl += 0.35 * (vec2(hash12(best + 5.13), hash12(best + 9.71)) * 2.0 - 1.0);
	// (a little more often turned up to the sky: lit tops, shaded fronts)
	vec3 fnrm = normalize(nb + 0.8 * (tl.x * t1 + (tl.y + 0.25) * t2));
	return vec2(dot(fnrm, sd) - dot(nb, sd), sqrt(d2) - sqrt(d1));
}

vec3 style2_col(vec3 w, float px, float pxg) {
	float h = w.y;
	vec2 pu = det_uv(w.xz);
	bool inp = in_det(pu);
	float tx = inp ? det_rect.z / det_rect.w : size / hn;
	// the light's normal: over a texel (or a pixel, far away)
	float e = max(tx, pxg * 0.75);
	vec3 n0 = normalize(vec3(H(w.xz - vec2(e, 0.0)) - H(w.xz + vec2(e, 0.0)), 2.0 * e, H(w.xz - vec2(0.0, e)) - H(w.xz + vec2(0.0, e))));
	// the ground's kind: decided on a broader normal (no specks)
	float e3 = max(tx * 2.0, pxg * 2.0);
	vec3 nb = normalize(vec3(H(w.xz - vec2(e3, 0.0)) - H(w.xz + vec2(e3, 0.0)), 2.0 * e3, H(w.xz - vec2(0.0, e3)) - H(w.xz + vec2(0.0, e3))));
	float ny = min(n0.y, nb.y + 0.04) + 0.05 * smoothstep(2400.0, 3600.0, h);
	// the textures: from above on the ground, on the face on the walls
	vec2 tg = w.xz / TEX_TILE;
	vec2 hd = normalize(nb.xz + 1e-4);
	vec3 c_snow = texture(tex_snow, tg).rgb;
	vec3 c_rocks = texture(tex_snow_rocks, tg).rgb;
	// the scree band: its stripes turned to run across the fall line (in
	// eight steps, so they stay whole over a slope)
	float ang = round(atan(hd.y, hd.x) / (PI * 0.25)) * (PI * 0.25);
	vec3 c_slope = texture(tex_slope, rot2(tg, ang + PI * 0.25)).rgb;
	// edges between the kinds stepped along the textures' own pixels
	float jit = (dot(c_rocks, vec3(0.33)) - 0.6) * 0.06;
	// the rock muted grey-violet as on zone_06 (the textures' blue taken
	// down)
	c_slope = mix(vec3(dot(c_slope, vec3(0.3, 0.5, 0.2))), c_slope, 0.65);
	c_rocks = mix(vec3(dot(c_rocks, vec3(0.3, 0.5, 0.2))), c_rocks, 0.7);
	// near (a block a few pixels big): the faceted normal of the broken
	// rock, each block's face its own
	// (not on Valdmark's stamps' mountains: the grid's own triangles, each
	// lit in its step, were a scale-like pattern on the steep faces)
	bool isnear = inp && pxg < tx * 0.6 && det_w(w.xz) > 0.999 && style_h.y <= 0.0;
	vec3 nf = isnear ? facet_n(w.xz) : n0;
	// the rock texture denser close up (1.25 m a texel), projected on the
	// face's own upright plane: its facing in eight fixed steps (stretch
	// under 8%), so the texture stays put and is not smeared on the walls
	vec2 fh = normalize((isnear ? nf.xz : n0.xz) + 1e-4);
	float fa = round(atan(fh.y, fh.x) / (PI * 0.25)) * (PI * 0.25);
	vec2 fd = vec2(cos(fa), sin(fa));
	vec2 tw = vec2(dot(w.xz, vec2(-fd.y, fd.x)), -w.y) / CLIFF_TILE;
	// Project the painted pillars in larger groups on mountain faces.
	// Derivatives across projection seams otherwise erase entire strips.
	float alpine = smoothstep(12800.0, 18000.0, abs(w.z)) * style_k(h);
	vec2 wall_uv = tw / vec2(2.4, 3.2);
	// Warp the painted frost lines across adjacent pillars. A single
	// repeated snowy patch otherwise forms a grid on the fjord wall.
	// Jointed stone belongs to the lower coastal escarpment and pass.
	// Keep the high painted massifs on their original snow/rock treatment.
	vec2 coast = abs(w.xz - vec2(-6400.0, -24320.0));
	vec2 pass_dist = abs(w.xz - vec2(7680.0, -18560.0));
	float cliff_zone = max(1.0 - smoothstep(1100.0, 1550.0, max(coast.x, coast.y)),
		1.0 - smoothstep(1150.0, 1490.0, max(pass_dist.x, pass_dist.y * 0.52)));
	cliff_zone *= 1.0 - smoothstep(1160.0, 1450.0, h);
	// A broad, oblique rock grain on peaks rather than upright joints.
	if (cliff_zone < 0.01) wall_uv = rot2(wall_uv, 0.67);
	float sheer = cliff_zone * (1.0 - smoothstep(0.24, 0.65, nb.y));
	float bank = (1.0 - smoothstep(72.0, 77.0, h)) * (1.0 - smoothstep(3000.0, 4200.0, abs(w.z))) * step(-3350.0, w.x);
	vec2 harbour = w.xz - vec2(-10240.0, 5120.0);
	float headland = 1.0 - smoothstep(340.0, 480.0, length(harbour - vec2(310.0, 458.0)));
	float bluff = (1.0 - smoothstep(140.0, 285.0, abs(harbour.x - 614.0))) * (1.0 - smoothstep(690.0, 980.0, abs(harbour.y + 1280.0)));
	float river_face = max(bank, max(headland, bluff)) * (1.0 - smoothstep(0.79, 0.94, nb.y));
	sheer = max(sheer, river_face);
	float bedding = 0.0;
	if (sheer > 0.0) {
		bedding = 0.21 * sin(wall_uv.x * 4.7 + wall_uv.y * 0.82)
			+ 0.38 * sin(wall_uv.x * 1.8 - wall_uv.y * 1.3);
		wall_uv.y += bedding;
		wall_uv.x += (0.17 * sin(wall_uv.y * 1.5) + 0.09 * sin(wall_uv.y * 3.3));
	}
	float wall_lod = max(0.0, log2(px / (1.25 + 1.75 * alpine)));
	vec3 c_cliff = textureLod(tex_cliff, wall_uv, wall_lod).rgb;
	// (snow on a steep face: on the face's plane too, not smeared from
	// above)
	if ((isnear ? nf.y : n0.y) < 0.75) {
		vec2 tws = tw * (CLIFF_TILE / TEX_TILE);
		c_snow = texture(tex_snow, tws).rgb;
		c_rocks = mix(vec3(dot(texture(tex_snow_rocks, tws).rgb, vec3(0.3, 0.5, 0.2))), texture(tex_snow_rocks, tws).rgb, 0.7);
	}
	c_cliff = mix(vec3(dot(c_cliff, vec3(0.3, 0.5, 0.2))), c_cliff, 0.5) * vec3(1.06, 1.0, 0.98);
	// stone ribs and snow couloirs down the fall line (noise stretched
	// along it), on the high faces
	vec2 hq = vec2(cos(ang), sin(ang));
	float across = dot(w.xz, vec2(-hq.y, hq.x));
	// (fewer and shorter than they were: not a comb of white stripes)
	float coul = vnoise(vec2(across / 70.0, h / 170.0) + 17.0) * 0.75 + vnoise(vec2(across / 22.0, h / 60.0)) * 0.25;
	float hi = smoothstep(1500.0, 1800.0, h);
	vec3 col = c_snow;
	bool rock = false;
	float hollow = 0.0;
	float dist = length(w - cam_pos);
	if (ny < 0.85 + jit || isnear) {
		// where the snow lies: by a smooth normal (not the facets: their
		// triangles cut it into shards), close up over a texel, farther
		// over the broad face (~60 m) so it lies in whole patches - the two
		// blended by the pixel's size, no seam; its edge rounded and ragged
		// by lumps on the face's texture-pixel grid
		float e4 = max(tx * 4.0, pxg * 3.0);
		float nby = normalize(vec3(H(w.xz - vec2(e4, 0.0)) - H(w.xz + vec2(e4, 0.0)), 2.0 * e4, H(w.xz - vec2(0.0, e4)) - H(w.xz + vec2(0.0, e4)))).y;
		float wfar = inp ? smoothstep(tx * 0.25, tx * 0.9, pxg) : 1.0;
		vec2 pq = floor(tw * 128.0);
		float lump = (vnoise(pq / 6.0) - 0.5) * 0.18 + (vnoise(pq / 2.5 + 9.0) - 0.5) * 0.07;
		float tw = style_k(h);
		// (the trial: the snow's edge on the broad face, clean - rock in
		// whole bands, not a speckle)
		// (Valdmark: below the stamps' look too, by the broad normal - over
		// a texel the steep lower cliffs broke into angular shards, a
		// fine triangular "scale")
		float sy0 = style_h.y > 0.0 ? nby + lump * 0.5 : mix(n0.y, nby, wfar) + lump * (1.0 - 0.6 * wfar);
		float sy = mix(sy0, nby, tw);
		// On the carved faces the local normal resolves narrow snow shelves.
		float joint = cliff_zone * (1.0 - smoothstep(0.58, 0.81, nby)) * det_w(w.xz);
		sy = mix(sy, nb.y, joint);
		bool cl = coul > mix(0.74, 0.66, hi) + jit * 2.0;
		float rock_ny = 0.5;
		if (tw > 0.0) {
			// Measure relief in metres per 90 m, even when the distant
			// LOD needs a wider stencil. Positive in a snow chute.
			float ea = max(90.0, pxg * 2.0);
			float lap = 0.25 * (H(w.xz + vec2(ea, 0.0)) + H(w.xz - vec2(ea, 0.0)) + H(w.xz + vec2(0.0, ea)) + H(w.xz - vec2(0.0, ea))) - H(w.xz);
			float relief = lap * (90.0 / ea);
			hollow = tw * smoothstep(3.0, 22.0, relief);
			// Expose buttresses on the lower slopes. At altitude let
			// snow bridge the ribs, except on near-vertical faces.
			float steep = 1.0 - smoothstep(0.42, 0.89, sy);
			float cap = smoothstep(1550.0, 2450.0, h) * smoothstep(0.38, 0.78, sy);
			bool trock = relief < mix(-10.0, 8.0, steep) - 15.0 * cap;
			if (joint > 0.5 && nb.y > 0.82) trock = false;
			// A sheer wall cannot retain a vertical ribbon of snow.
			if (cliff_zone > 0.5 && nb.y < 0.46) trock = true;
			float tsw = step(0.5, tw + (vnoise(w.xz / 160.0 + 31.0) - 0.5) * 0.9);
			rock_ny = mix(0.5, trock ? 2.0 : -1.0, tsw);
			cl = cl && tsw < 0.5;
		}
		if ((sy < rock_ny + jit && !cl) || sheer > 0.52) {
			col = c_cliff;
			rock = true;
			// the snow cap's lip: right under a snowy top's edge it hangs
			// 1..3 texture pixels down the face, ragged
			if (wfar < 0.5) {
				float tp = CLIFF_TILE / 128.0;
				vec2 inw = w.xz - fh * tx * 0.7;
				float top = H(inw);
				float flat_top = abs(H(inw - fh * tx * 0.7) - top) / (tx * 0.7);
				float lip = (1.0 + floor(3.0 * fract(sin(pq.x * 12.9898 + floor(top)) * 43758.55))) * tp;
				float dl = top - floor(h / tp) * tp;
				if (flat_top < 0.8 && dl >= 0.0 && dl < lip) {
					col = c_snow;
					rock = false;
				}
			}
		} else if (wfar < 0.9 && nb.y < 0.8 && !cl
				&& 0.5 * (H(w.xz + vec2(-fh.y, fh.x) * tx * 1.5) + H(w.xz - vec2(-fh.y, fh.x) * tx * 1.5)) - H(w.xz) > 2.5) {
			// a crack between two blocks down a wall: too narrow to hold
			// snow (it would run down the wall as a white stripe)
			col = c_cliff;
			rock = true;
		} else if (sy < 0.6 + jit && !cl) {
			col = coul < 0.45 && wfar > 0.5 ? c_slope : c_rocks;
		}
	}
	// far away the rock a little lighter (its texture's dark average
	// against the snow read as a speckle from high up)
	if (rock) col = mix(col, vec3(0.42, 0.42, 0.48), 0.25 * smoothstep(1200.0, 3500.0, dist));
	// light: the sun (or the moon) in three hard steps, shadows marched
	// over the heights (hard edged)
	vec3 sd = light_dir();
	// (Valdmark's stone lit by the broader normal too: over a single
	// texel the bilinear height's steps cut steep faces into fine
	// triangular "scales" under the stepped light)
	vec3 nl = rock ? (style_h.y > 0.0 ? normalize(mix(nf, nb, 0.65)) : nf) : normalize(mix(isnear ? nf : n0, nb, 0.5));
	float facing = max(dot(nl, sd), 0.0);
	float sh = 1.0;
	// (start a little off the surface along its broad normal: on a sheer
	// wall the ray would otherwise start inside the rock next to it on one
	// pixel and outside on the next - a speckle of shade)
	vec3 p = vec3(w.x, max(w.y, H(w.xz)), w.z) + nb * (6.0 + 14.0 * (1.0 - nb.y)) + vec3(0.0, 2.0, 0.0);
	float t = 15.0;
	// Back-facing slopes cannot receive direct light. On lower presets
	// keep the same ray length with fewer height samples.
	int samples = gfx_quality < 0.5 ? 14 : (gfx_quality < 1.5 ? 21 : 28);
	float stride = samples == 14 ? 1.51 : (samples == 21 ? 1.31 : 1.22);
	for (int i = 0; i < 28; i++) {
		if (facing <= 0.0 || i >= samples) break;
		vec3 q = p + sd * t;
		if (q.y > top_h) break;
		if (q.y < H(q.xz)) {
			sh = 0.0;
			break;
		}
		t *= stride;
	}
	float lk = light_strength();
	float sun_face = facing * sh * lk;
	float b = steps3(sun_face);
	// (the rock's lit, warm tone only on the faces turned right at the
	// light and the crests; the rest of the stone the cold half tone)
	if (rock && b > 1.5 && sun_face < 0.7 + 0.16 * style_k(h)) b = 1.0;
	// the palette's tone by the light step (the concepts: no sun colour,
	// no sky colour), the texture only picking snow or stone and a little
	// of its detail
	vec3 ctex = col;
	// (the trial: the snow in big clean masses - its texture's darker
	// pixels would turn into a speckle of stone)
	if (!rock && style_k(h) > 0.5) ctex = vec3(max(dot(ctex, vec3(0.3, 0.59, 0.11)), 0.8));
	// (the rock texture's snowy texels only as snow on lit stone close
	// up: in the shade, or far away, they were a speckle of blue dots)
	if (rock && (b < 0.5 || pxg > 1.5)) ctex = min(ctex, vec3(0.58));
	// Keep the warm end of the ramp for sunlit rock. In shade, shift
	// the texture towards the cool slate tones and simplify it at range.
	float tk = style_k(h);
	float detail_k = 1.0 - smoothstep(2.0, 9.0, pxg);
	if (rock && b < 1.5) ctex *= 1.0 - 0.38 * tk;
	// Snow in recessed chutes drops by up to one light step.
	col = rock ? paint_k(ctex, b, 1.0 + 1.3 * tk * detail_k) : paint(ctex, max(0.0, b - hollow));
	// (the concepts: the rock faces turned right at the sun take the warm
	// accent - peach at dawn and dusk, a warm grey by day)
	if (rock && b > 1.5 && sun_face > 0.9 + 0.07 * tk) col = mix(col, palc(P_ACCENT), 1.0 - 0.65 * tk);
	// Read the hand-painted cliff texels as fissures, facets and snow shelves.
	if (rock && max(alpine, sheer) > 0.0 && px < 10.0) {
		float ink = dot(c_cliff, vec3(0.3, 0.59, 0.11));
		float facet = floor(clamp((ink - 0.12) * 6.0, 0.0, 3.0));
		// Shade the sides of each rib relative to the broad wall. The
		// cool recesses remain legible even when the sun is behind it.
		float side = dot(n0 - nb, normalize(sd + vec3(0.01)));
		float cut = clamp(floor(0.5 + side * 4.0), -1.0, 1.0);
		float face = 0.14 + 0.47 * b + 0.46 * facet + cliff_zone * 0.36 * cut;
		// Near-vertical cuts at the Citadel have little horizontal
		// area for the height grid. Carry the joints up the wall in
		// world space with a recessed seam and two lit planes.
		if (sheer > 0.0) {
			vec2 axis = abs(nb.x) > abs(nb.z) ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
			float u = dot(w.xz, axis) + 0.065 * h;
			float band = u / 31.0 + 0.53 * sin(u / 51.0) + 0.13 * sin(h / 77.0 + u / 90.0);
			float side_u = fract(band + 0.07 * (ink - 0.3));
			float plane = side_u < 0.13 ? -0.95 : (side_u < 0.48 ? 0.48 : -0.16);
			face += sheer * plane;
		}
		vec3 stone = tone(P_ROCK, face);
		// Broken snow ledges cap clusters of columns, leaving clean
		// dark expanses between them on the steepest cuts.
		float frost = ink - 0.045 * sheer;
		float ledge = fract(h / 301.0 + bedding * 0.46 + 0.12 * ink);
		float shelf = 0.0;
		if (sheer > 0.5) {
			float shelf_width = sin(wall_uv.x * 8.0 + wall_uv.y * 4.5)
				+ 0.7 * sin(wall_uv.x * 13.0 - wall_uv.y * 5.2);
			shelf = 0.105 * max(shelf_width, 0.0);
		}
		if (frost > 0.61 || (ledge < shelf && ink > 0.26))
			stone = tone(P_SNOW, 0.8 + 0.8 * b);
		col = mix(col, stone, max(alpine, sheer) * 0.88 * (1.0 - smoothstep(3.0, 10.0, px)));
	}
	// The Siver runs east-west. Project upright stone along the river
	// instead of switching axes on each small facet of a buttress.
	if (river_face > 0.0 && pxg < 6.0) {
		float u = (bluff > 0.0 || (headland > 0.0 && abs(nb.x) > abs(nb.z)) ? w.z + 0.18 * w.x : w.x + 0.24 * w.z) + 0.19 * h;
		float grain = vnoise(floor(vec2(u, h) * 1.5) / vec2(7.0, 13.0));
		vec2 uv = vec2(u + 2.8 * grain, -h + 3.0 * sin(u / 16.0)) / vec2(92.0, 81.0);
		vec3 texel = textureLod(tex_cliff, uv, max(0.0, log2(pxg * 1.45))).rgb;
		float value = dot(texel, vec3(0.3, 0.55, 0.15));
		float rib = fract(u / 13.0 + 0.21 * grain + 0.24 * sin(u / 29.0));
		float facet = rib < 0.12 ? -0.75 : (rib < 0.43 ? 0.58 : -0.1);
		vec3 slate = tone(P_ROCK, floor((value * 4.0 + facet + b * 0.35) * 2.0) * 0.5);
		slate = mix(slate, texel, 0.46);
		float cap = smoothstep(0.75, 0.96, n0.y) + (grain - 0.5) * 0.42;
		if (value > 0.62 || cap > 0.55) slate = tone(P_SNOW, 0.8 + b * 0.65);
		col = mix(col, slate, river_face * (1.0 - smoothstep(2.0, 6.0, pxg)));
	}
	// Follow the local folds of the terrain with streaks of snow, exposed
	// shale and sunlit turf. The higher, cooler ridges recede into haze.
	if (alpine_light > 0.0) {
		// A painted summer landscape: sunlit yellow-green turf, cool
		// blue-green shade, patchwork farmland on the flats, lilac-grey
		// shale and cream snow with periwinkle shadows on the heights.
		float wash = vnoise(w.xz / 175.0) + 0.4*vnoise(w.xz / 38.0);
		float broad = vnoise(w.xz / 1900.0 + 5.0)*0.7 + vnoise(w.xz / 640.0 - 2.0)*0.3;
		float flecks = vnoise(w.xz / vec2(7.0,3.0)) - 0.5;
		vec3 face_normal = normalize(mix(nb,n0,0.37));
		float face = dot(face_normal,sd) + 0.15*(wash-0.7);
		float lightk = clamp(face*0.8 + 0.25, 0.0, 1.0) * (0.55 + 0.45*sh);
		float sun = smoothstep(0.22,0.5,lightk);
		// the meadows: emerald to lime, broad drifts of yellower grass
		vec3 grass_lit = mix(vec3(0.34,0.60,0.21), vec3(0.58,0.71,0.27), smoothstep(0.3,0.8,broad));
		vec3 grass_shade = mix(vec3(0.11,0.34,0.31), vec3(0.18,0.40,0.28), smoothstep(0.3,0.8,broad));
		vec3 turf = mix(grass_shade, grass_lit, sun);
		turf += vec3(0.06,0.05,0.0) * (step(0.68, wash + 0.23*flecks) - 0.3) * sun;
		if (dist < 520.0) {
			// brush-stroke blades and specks of wildflowers close by
			float blade = vnoise(w.xz * vec2(1.8, 3.5)) + 0.24*flecks;
			float nearf = 1.0-smoothstep(90.0,520.0,dist);
			turf += vec3(0.10,0.09,0.02) * (step(0.56,blade)-0.5) * nearf;
			vec2 fcell = floor(w.xz / 1.6);
			float bloom = step(0.93, hash12(fcell)) * step(0.45, vnoise(w.xz / 60.0)) * sun;
			vec3 petal = hash12(fcell + 3.1) > 0.5 ? vec3(1.0,0.86,0.22) : vec3(0.98,0.97,0.92);
			turf = mix(turf, petal, bloom * nearf * 0.9);
		}
		// upper pastures: cooler and shorter grass towards the rock
		float ridge = smoothstep(700.0,1500.0,h);
		turf = mix(turf, mix(vec3(0.17,0.40,0.36), vec3(0.47,0.62,0.33), sun), ridge*0.55);
		// lilac-grey shale with a warm lit face
		// rock: violet-blue in shade, warm pale grey in the sun, its
		// painted grain carried from the cliff texture
		// (the real sun shapes the big faces; the painted grain and the
		// gullies' dark streaks run down them)
		// (farther off the light's edge crisper: the far ranges in clean
		// lit and shaded planes, as painted)
		float far_k = smoothstep(1500.0, 6000.0, dist);
		float rock_lit = smoothstep(mix(0.18, 0.27, far_k), mix(0.55, 0.40, far_k), sun_face) * 0.75 + sun * 0.25;
		// (the relief painted in: ribs whose finer faces turn to the sun
		// catch light, the gullies between them fall into shade, with
		// crisp edges, as a background painter draws a mountain)
		vec3 n_rib = normalize(mix(n0, nb, 0.35));
		float rib = dot(n_rib, sd) - dot(nb, sd);
		float rib_k = 1.0 - smoothstep(1800.0, 5200.0, dist);
		rock_lit = clamp(rock_lit + (smoothstep(-0.06, 0.10, rib) - 0.5) * 0.45 * rib_k * sh, 0.0, 1.0);
		float crease = smoothstep(0.08, 0.20, length(n_rib - nb)) * (1.0 - smoothstep(0.0, 0.12, rib));
		// The rock's texture: angular plates at two sizes, stretched down
		// the fall line, lit or shaded each by its own tilt, a crack along
		// their edges; each size fading out before it nears a pixel.
		float plate_l = 0.0;
		float plate_crack = 0.0;
		if (dist < 14000.0 && nb.y < 0.9) {
			vec3 t1 = normalize(vec3(-fd.y, 0.0, fd.x));
			vec3 t2 = normalize(cross(nb, t1));
			vec2 pf = vec2(dot(w.xz, vec2(-fd.y, fd.x)), w.y - dot(w.xz, fd));
			float kb = 1.0 - smoothstep(6.0, 14.0, px);
			float ks = 1.0 - smoothstep(1.8, 4.0, px);
			float kt = 1.0 - smoothstep(0.6, 1.4, px);
			// (the far faces: big plates, the mountain's own planes)
			float kh = smoothstep(3.0, 9.0, px) * (1.0 - smoothstep(30.0, 60.0, px));
			if (kh > 0.0) {
				vec2 fh2 = rock_facets(pf / vec2(120.0, 330.0) + 23.5, nb, t1, t2, sd);
				plate_l += fh2.x * kh * 1.7;
			}
			if (kb > 0.0) {
				vec2 fb = rock_facets(pf / vec2(30.0, 95.0) + 3.7, nb, t1, t2, sd);
				plate_l += fb.x * kb;
				plate_crack = max(plate_crack, (1.0 - smoothstep(0.0, max(0.05, px / 30.0 * 1.2), fb.y)) * kb);
				if (ks > 0.0) {
					vec2 fs = rock_facets(pf / vec2(9.0, 28.0) + 11.2, nb, t1, t2, sd);
					plate_l += fs.x * ks * 0.7;
					plate_crack = max(plate_crack, (1.0 - smoothstep(0.0, max(0.07, px / 9.0 * 1.2), fs.y)) * ks * 0.7);
					// (close by: the finest chips, a hand's breadth of brush)
					if (kt > 0.0) {
						vec2 ft = rock_facets(pf / vec2(3.2, 9.0) + 31.7, nb, t1, t2, sd);
						plate_l += ft.x * kt * 0.5;
					}
				}
			}
			// (two clean tones a plate, as painted: lit or in shade)
			float plate_k = clamp(kb + kh, 0.0, 1.0);
			rock_lit = clamp(rock_lit + mix(plate_l * 1.1, (smoothstep(-0.1, 0.1, plate_l) - 0.5) * 0.55, 0.6) * plate_k * sh, 0.0, 1.0);
		}
		// warm light beige-grey in the sun, soft blue-grey in the shade
		vec3 shale = mix(vec3(0.35,0.39,0.48),vec3(0.80,0.79,0.77) * mix(1.0, 0.86, far_k),rock_lit);
		shale *= 1.0 - 0.16 * crease * rib_k;
		// (the cliff texture's painted cracks and lit flecks, crisper)
		shale *= mix(1.0, mix(0.84, 1.16, smoothstep(0.36, 0.56, c_cliff.g)), rib_k * (0.4 + 0.6 * rock_lit));
		shale = mix(shale, shale * vec3(0.92,0.98,1.06), smoothstep(1200.0,2600.0,h));
		shale *= 0.92 + 0.1 * smoothstep(0.2, 0.8, coul);
		shale += (c_cliff.g - 0.45)*0.08*(0.5+0.5*rock_lit);
		if (dist < 760. && nb.y < .88) {
			vec2 cut = vec2(w.x + .68*w.z + .42*h, h);
			float stroke = vnoise(cut / vec2(2.2,8.5)) + .2*flecks;
			shale += vec3(.15,.13,.12)*(smoothstep(.28,.72,stroke)-.5)*(1.-smoothstep(180.,760.,dist));
		}
		// (low down the bare ground is earth and gravel, not mountain rock)
		vec3 earth = mix(vec3(0.30,0.36,0.24), vec3(0.62,0.56,0.38), rock_lit);
		shale = mix(earth, shale, smoothstep(380.0, 900.0, h));
		float bare = smoothstep(0.17,0.25,1.0-nb.y + 0.15*ridge + 0.35*smoothstep(1500.0,2300.0,h) + (broad-0.5)*0.1);
		vec3 land = mix(turf,shale,bare);
		// Fingers of snow follow the gullies down from the sunlit crest.
		float drift_bias = 160.0 * (broad-.5) + 95.0 * (face-.33);
		float drift = h - drift_bias + 570.0*(nb.y-0.72) + 220.0*(wash-0.7) + hollow*530.0 + 350.0*(coul-0.5);
		float ridge_cut = face_normal.y + (c_cliff.g-0.45)*0.28 + 0.12*(coul-0.5);
		float snow = smoothstep(1780.0,1880.0,drift) * smoothstep(0.52,0.61,ridge_cut + 0.15*smoothstep(1190.0,1970.0,h) + 0.26*(wash-0.7) + 0.3*(coul-0.5));
		// soft cel light: two clean tones and a narrow blended edge
		float cel = smoothstep(0.32, 0.46, lightk);
		// (the snow modelled by the light: white where it faces the sun, a
		// soft lavender-blue as it turns away)
		float snow_lit = smoothstep(0.22, 0.7, lightk) * 0.7 + cel * 0.3;
		vec3 ice = mix(vec3(0.64,0.73,0.90),vec3(0.99,0.99,0.97),clamp(snow_lit + 0.2*(coul-0.5) + 0.6*plate_l*sh,0.0,1.0));
		land *= mix(0.82, 1.05, cel);
		// (ribs of rock down the big faces, broad enough to read from afar)
		float rib_far = vnoise(vec2(across / 230.0, h / 520.0) + 41.0) * 0.7 + vnoise(vec2(across / 90.0, h / 260.0) + 7.0) * 0.3;
		snow *= smoothstep(0.26, 0.38, rib_far + 0.3 * (1.0 - smoothstep(1500.0, 5000.0, dist)));
		// Snow caps: the crests and the summits white, a clean edge down
		// to the rock (the higher, the more of the top under snow)
		float ec = max(94.0, pxg * 2.0);
		float crest = H(w.xz) - 0.25 * (H(w.xz + vec2(ec, 0.0)) + H(w.xz - vec2(ec, 0.0)) + H(w.xz + vec2(0.0, ec)) + H(w.xz - vec2(0.0, ec)));
		crest *= 94.0 / ec;
		// (the summits: how far a point stands above the ground ~2 km round
		// it - a high plateau is not a peak)
		float above = h - textureLod(hmean, w.xz / hmean_size + 0.5, 6.0).r;
		// (the steep faces under the cap break into dark ribs of rock running
		// down the fall line, snow in the chutes between them)
		float cap_score = 0.0025 * clamp(above - 380.0, -400.0, 180.0) + 0.006 * clamp(crest, -60.0, 60.0) + 0.12 * smoothstep(1300.0, 2400.0, h)
			- 0.6 * (1.0 - smoothstep(0.3, 0.72, nb.y)) + 0.55 * (coul - 0.5) + 0.2 * (wash - 0.7)
			+ 0.7 * (rib_far - 0.5) * smoothstep(1500.0, 5000.0, dist);
		float cap_w = max(0.025, 0.5 * fwidth(cap_score));
		snow = max(snow, smoothstep(-cap_w, cap_w, cap_score) * smoothstep(1050.0, 1200.0, h));
		land = mix(land,ice,snow);
		// Patches of old snow caught on the ledges of the bare rock, the
		// painted texture's pale flecks along the grain (the near faces;
		// far off they settle into the rock's tone)
		float ledge_snow = smoothstep(0.50, 0.62, c_cliff.g + 0.30 * (n_rib.y - 0.55) + 0.10 * (wash - 0.7) + 0.08 * smoothstep(1100.0, 1700.0, h));
		ledge_snow *= bare * (1.0 - snow) * smoothstep(650.0, 1100.0, h) * rib_k;
		land = mix(land, ice, ledge_snow * 0.85);
		// Farther off the same snow in streaks down the fall line, where
		// the near ledges' patches would be under a pixel
		float fs_n = vnoise(vec2(across / 45.0, h / 160.0) + 3.3) * 0.75 + vnoise(vec2(across / 18.0, h / 70.0) + 8.1) * 0.25;
		float far_snow = smoothstep(0.6, 0.68, fs_n + 0.25 * (nb.y - 0.5) + 0.06 * smoothstep(1100.0, 1700.0, h));
		far_snow *= bare * (1.0 - snow) * smoothstep(800.0, 1300.0, h) * smoothstep(1500.0, 4000.0, dist) * (1.0 - smoothstep(16.0, 32.0, px));
		land = mix(land, ice, far_snow * 0.8);
		// Patchwork farmland on the flats between the foothills and the Siver.
		float plain = (1.-smoothstep(260.,620.,h))*smoothstep(.93,.985,nb.y);
		// (no fields under the capital: its own lawns and lanes)
		plain *= smoothstep(900.0, 1300.0, length(w.xz - vec2(3200.0, 10240.0)));
		if (plain > 0.) {
			vec2 farm = mat2(vec2(.96,.28),vec2(-.28,.96))*w.xz;
			vec2 block = (farm+90.*broad)/vec2(760.,430.);
			block.x += floor(block.y)*.41;
			vec2 cell = floor(block);
			// A few family plots share the same hedge; leave others
			// unbroken. Subdivide only along the long axis.
			float divisions = 1. + floor(2.9*hash12(cell+6.4));
			float section = fract(block.x)*divisions;
			float crop = hash12(cell+vec2(19.0*floor(section),.0));
			vec2 bounds = abs(fract(block)-.5);
			// a hedge ~5 m wide, fading out before it is under a pixel
			float to_edge = min((0.5 - bounds.x) * 760.0, (0.5 - bounds.y) * 430.0);
			float path_dist = abs(fract(section+.5)-.5)*760./divisions;
			float path = (1.-smoothstep(1.,1.+max(pxg,1.),path_dist))*(1.-smoothstep(3.,9.,pxg));
			float hedge = (1.0 - smoothstep(2.5, 2.5 + max(pxg, 1.0), to_edge)) * (1.0 - smoothstep(6.0, 18.0, pxg));
			vec3 field = vec3(0.40,0.63,0.23);
			if (crop < 0.2) field = vec3(0.84,0.77,0.38);        // ripe hay
			else if (crop < 0.3) field = vec3(0.93,0.84,0.34);   // rapeseed
			else if (crop < 0.5) field = vec3(0.55,0.72,0.30);   // young wheat
			else if (crop < 0.66) field = vec3(0.27,0.53,0.25);  // pasture
			else if (crop < 0.74) field = vec3(0.70,0.58,0.42);  // ploughed
			// each field's own light: no two quite alike
			field *= 0.9 + 0.2 * hash12(cell + 9.0);
			// rows in the crop while they are a few pixels apart
			vec2 rowd = vec2(cos(crop*6.0), sin(crop*6.0));
			float rows = sin(dot(farm, rowd) * 0.9) * (1.0 - smoothstep(0.6, 2.0, pxg));
			field *= 1.0 + 0.05 * rows;
			field *= mix(0.86, 1.04, cel) * (0.96 + 0.08*(wash-0.65));
			field = mix(field,vec3(.84,.74,.54),path*.79);
			field = mix(field, vec3(0.07,0.26,0.16), hedge*0.85);
			// from high up the patchwork settles into its average greens
			float settle = smoothstep(6.0, 22.0, pxg);
			field = mix(field, mix(field, vec3(0.42,0.62,0.25), 0.55), settle);
			land = mix(land,field,plain*0.92);
		}
		// Brushwork, as in a painted background: the turf and the fields
		// laid in with soft dabs - warm, lighter strokes where the sun
		// falls, cool blue-green ones in the shade - at two sizes, each
		// fading before it nears a pixel, plus a broad wash across fields.
		{
			// Warp the stroke field locally. Rotating by a varying angle
			// around the map origin shrank brush marks at the far borders.
			vec2 sp = rot2(w.xz, .78) + vec2(91.*broad,42.*wash);
			float wash2 = vnoise(w.xz / 150.0) * 0.6 + vnoise(w.xz / 47.0) * 0.4;
			land *= 1.0 + (0.2 * wash2 - 0.1) * (1.0 - snow);
			float big = vnoise(sp / vec2(46.0, 13.0)) * 0.75 + vnoise(sp / vec2(11.0, 4.0)) * 0.25;
			float small = vnoise(sp / vec2(9.0, 2.6)) * 0.7 + vnoise(w.xz / 2.2) * 0.3;
			// (on grass and fields only: on steep rock the ground-plane
			// strokes stretched into streaks down the wall)
			float turf_k = (1.0 - snow) * (1.0 - bare) * smoothstep(0.8, 0.92, nb.y);
			float k_big = (1.0 - smoothstep(5.0, 16.0, pxg)) * turf_k;
			float k_small = (1.0 - smoothstep(0.8, 3.2, pxg)) * turf_k;
			// (wide, soft ramps: a hard threshold on the noise drew its
			// contour lines as rings across the fields)
			float dab = max(smoothstep(0.45, 0.85, big) * k_big, smoothstep(0.45, 0.85, small) * k_small * 0.7);
			float hollow_dab = max((1.0-smoothstep(0.2, 0.55, big)) * k_big, (1.0-smoothstep(0.2, 0.55, small)) * k_small * 0.7) * 0.5;
			vec3 warm_dab = land * vec3(1.14, 1.12, 0.9) + vec3(0.03, 0.03, 0.0);
			vec3 cool_dab = land * vec3(0.84, 0.95, 1.1);
			land = mix(land, mix(cool_dab, warm_dab, cel), dab * 0.55);
			land = mix(land, land * vec3(0.86, 0.93, 1.02), hollow_dab * (1.0 - cel * 0.5));
		}
		// Wildflower meadows: drifts of white daisies and buttercups on the
		// gentle pasture, a stipple close up that settles into a soft
		// cream-and-gold tint farther off.
		{
			float meadow = smoothstep(0.62, 0.74, vnoise(w.xz / 140.0 + 21.0) * 0.7 + vnoise(w.xz / 37.0) * 0.3);
			meadow *= (1.0 - bare) * (1.0 - snow) * smoothstep(0.9, 0.97, nb.y) * (1.0 - smoothstep(900.0, 1400.0, h)) * (1.0 - 0.85 * plain);
			if (meadow > 0.0) {
				float kind = step(0.5, vnoise(w.xz / 260.0 + 7.0));
				vec3 petal = mix(vec3(1.0, 0.97, 0.9), vec3(1.0, 0.85, 0.2), kind);
				float cellsz = 1.3;
				vec2 fcell = floor(w.xz / cellsz);
				float dots = step(0.55, hash12(fcell + 17.0));
				vec2 fo = fract(w.xz / cellsz) - 0.5;
				dots *= 1.0 - smoothstep(0.18, 0.32, length(fo));
				float near_k = 1.0 - smoothstep(1.0, 2.5, pxg);
				vec3 tinted = mix(land, petal, 0.28 * (0.6 + 0.4 * cel));
				land = mix(land, mix(tinted, mix(land, petal, dots), near_k), meadow);
			}
		}
		// The wind across the grass: bright rolling waves where the blades
		// bend and show their pale undersides, travelling downwind.
		{
			vec2 wd = normalize(vec2(0.8, 0.6));
			float along = dot(w.xz, wd);
			float gust = vnoise(w.xz / 260.0 + vec2(TIME * 0.05, 0.0));
			float wave = sin(along / 38.0 - TIME * 1.7 + gust * 7.0) * 0.5 + 0.5;
			wave *= smoothstep(0.35, 0.75, vnoise(w.xz / 180.0 - wd * TIME * 0.18));
			float grassy = (1.0 - bare) * (1.0 - snow) * smoothstep(0.85, 0.95, nb.y) * (1.0 - smoothstep(1100.0, 1600.0, h));
			grassy *= 1.0 - smoothstep(1200.0, 4000.0, dist);
			vec3 sheen = land * vec3(1.16, 1.15, 0.95) + vec3(0.04, 0.045, 0.02);
			land = mix(land, sheen, smoothstep(0.55, 0.95, wave) * grassy * 0.75 * (0.5 + 0.5 * cel));
		}
		// A thin light rim along the ridgelines where they turn away
		// against the sky, as a background painter edges a crest
		{
			vec3 vv = normalize(cam_pos - w);
			float nv = dot(n0, vv);
			float rim = (1.0 - smoothstep(0.06, 0.3, nv)) * step(0.0, nv);
			rim *= smoothstep(2.0, 14.0, crest) * smoothstep(850.0, 1250.0, h) * clear_day();
			rim *= 1.0 - smoothstep(9000.0, 16000.0, dist);
			vec3 rim_col = mix(vec3(0.93, 0.95, 1.0), vec3(1.0, 0.95, 0.84), sun);
			land = mix(land, max(land, rim_col), rim * 0.85);
		}
		vec3 shore = mix(vec3(.93,.86,.66),vec3(.34,.58,.22),bank);
		land = mix(shore,land,smoothstep(60.,70.,h+wash*2.));
		// drifting shadows of fair-weather clouds, cool and soft-edged
		vec2 cs_p = (w.xz + cloud_offset * 1.6) / 2900.0;
		float cs_n = vnoise(cs_p) * 0.65 + vnoise(cs_p * 2.7 + 4.0) * 0.35;
		float cs = smoothstep(0.64, 0.7, cs_n) * clear_day();
		land *= mix(vec3(1.0), vec3(0.70,0.77,0.93), cs);
		col = mix(col,summer_lit(land),alpine_light);
	}
	// the fir groves: the trees themselves are FirForest's (3D, all of
	// them); once a fir is under a few pixels, the ground under the grove
	// takes the forest texture's (its average, that far)
	if (inp) {
		float gv = textureLod(grove_tex, pu, 0.0).r;
		float gw = max(fwidth(gv) * 0.5, 0.02);
		float grove = smoothstep(0.5 - gw, 0.5 + gw, gv) * float(!rock);
		// (a fir's size on screen: by its distance and the pixel's angle,
		// not the ground's footprint, which grows on a slope seen edge-on)
		float pa = length(fwidth(normalize(w - cam_pos)));
		float far = 1.0 - smoothstep(2.0, 5.0, TREE_PX / max(length(w - cam_pos) * pa, 0.05));
		if (tree_range < 6000.0) far = max(far, smoothstep(tree_range - 1050.0, tree_range, length(w - cam_pos)));
		vec3 ft = texture(tex_forest_top, w.xz / FOREST_TILE).rgb;
		float fl = dot(ft, vec3(0.3, 0.59, 0.11));
		// (the woods thinner than they were: more of the snow between
		// the firs shows through, far off too)
		vec3 fc = fl > 0.7 ? tone(P_SNOW, 1.0 + b) : tone(P_FIR, 1.0 + b + clamp((fl - 0.22) * 4.0, -0.7, 0.6));
		fc = mix(fc, tone(P_SNOW, 1.0 + b), 0.2 * float(fl <= 0.7));
		// Dark understory unifies individual crowns into wooded slopes.
		float shade = 0.42 * smoothstep(12800.0, 18000.0, abs(w.z));
		fc = mix(fc,summer_lit(mix(vec3(0.05,0.22,0.17),vec3(0.20,0.44,0.16),clamp(fl*1.2+0.3*b-0.1,0.0,1.0))),alpine_light);
		col = mix(col, fc, grove * mix(shade, 1.0, far));
	}
	// Wheel ruts in packed snow. Use the actual crossing axes.
	if (bank > 0.0 && h > 67.0 && px < 12.0) {
		for (int i = 0; i < 3; i++) {
			vec4 road = siver_roads[i];
			vec2 delta = w.xz - road.xy;
			float along = abs(dot(delta, road.zw));
			float lateral = abs(dot(delta, vec2(road.w, -road.z)));
			float fade = smoothstep(235.0, 275.0, along) * (1.0 - smoothstep(620.0, 940.0, along));
			float rut = 1.0 - smoothstep(1.0, max(2.0, px), abs(lateral - 6.0));
			float track = 1.0 - smoothstep(14.0, 18.0, lateral);
			col *= 1.0 - fade * (track * 0.18 + rut * 0.27);
		}
	}
	if (alpine_light < .5) {
		float wash = vnoise(w.xz / vec2(73.,38.)) + .24*vnoise(w.xz / vec2(14.,6.));
		float warmth = clamp(.24 + .64*sun_face*sh + .23*(wash-.62),0.,1.);
		vec3 powder = mix(vec3(.42,.56,.77),vec3(1.,.96,.88),warmth);
		float cover = smoothstep(.32,.79,nb.y + .28*(wash-.62));
		col = mix(col*.78 + vec3(.05,.08,.14),summer_lit(powder),cover);
	}
	col = day_tint(col);
	// The existing horizon ray keeps the sun below each local ridge
	// until the summit clears it. Preserve the cold shadow palette.
	float grazing = smoothstep(0.0, 0.09, sun_dir.y) * (1.0 - smoothstep(0.15, 0.38, sun_dir.y));
	float sunset_k = grazing * (1.0 - overcast) * smoothstep(130.0, 760.0, w.y);
	float exposed = sh * smoothstep(0.015, 0.30, sun_face);
	vec3 blush = mix(vec3(0.96,0.58,0.46), vec3(1.0,0.82,0.66), nb.y);
	col *= mix(vec3(1.0), vec3(0.84,0.88,1.0), sunset_k * (1.0-exposed));
	col = mix(col, blush, sunset_k * exposed * (rock ? 0.29 : 0.56));
	col = mist(col, w);
	return fogged(col, w);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y = H(w.xz);
	if (rings) {
		float sp = UV.x;
		if (COLOR.r > 0.5) VERTEX.y = 0.5 * (H(w.xz - vec2(sp, 0.0)) + H(w.xz + vec2(sp, 0.0)));
		else if (COLOR.g > 0.5) VERTEX.y = 0.5 * (H(w.xz - vec2(0.0, sp)) + H(w.xz + vec2(0.0, sp)));
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// one screen pixel on the surface (world units): the size of its
	// footprint in 3D, so steep faces seen edge-on count their real size
	float px = max(sqrt(length(dFdx(wpos)) * length(dFdy(wpos))), 0.05);
	float pxg = max(sqrt(length(dFdx(wpos.xz)) * length(dFdy(wpos.xz))), 0.05);
	float w2 = style2 ? style_w(wpos.xz) : 0.0;
	vec3 c2 = w2 > 0.0 ? style2_col(wpos, px, pxg) : vec3(0.0);
	ALBEDO = c2;
	if (w2 < 0.999) {
	float h = wpos.y;
	// slope from the heightmap, over at least a pixel: far away the
	// normal (and the snow it decides) is the average over the pixel, not
	// one texel picked at random each frame
	float e = max(size / hn, pxg * 0.75);
	float hl = H(wpos.xz - vec2(e, 0.0));
	float hr = H(wpos.xz + vec2(e, 0.0));
	float hd = H(wpos.xz - vec2(0.0, e));
	float hu = H(wpos.xz + vec2(0.0, e));
	vec3 n0 = normalize(vec3(hl - hr, 2.0 * e, hd - hu));
	vec3 n = n0;
	// curvature over a wider stencil: > 0 in gullies and hollows (snow
	// collects), < 0 on ridges and buttresses (the wind scours them)
	float e2 = max(size / hn * 2.5, pxg * 1.5);
	float curv = (H(wpos.xz + vec2(e2, 0.0)) + H(wpos.xz - vec2(e2, 0.0)) + H(wpos.xz + vec2(0.0, e2)) + H(wpos.xz - vec2(0.0, e2)) - 4.0 * H(wpos.xz)) / (e2 * 4.0);
	// rocky relief: broad bumps everywhere above the valley floor, finer
	// ones only while they are several pixels big
	float relief = smoothstep(fields_h - 60.0, fields_h + 60.0, h);
	vec2 s1 = texture(detail, wpos.xz / (900.0 * k)).rg - 0.5;
	vec2 s2 = texture(detail, wpos.xz / (260.0 * k)).rg - 0.5;
	float k2 = 1.0 - smoothstep(40.0, 90.0, px);
	n = normalize(n + vec3(s1.x + s2.x * 0.6 * k2, 0.0, s1.y + s2.y * 0.6 * k2) * 0.9 * relief);
	float steep0 = 1.0 - smoothstep(0.5, 0.8, n.y);
	vec2 tp = abs(n.x) > abs(n.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	tp = mix(wpos.xz, tp, step(0.5, steep0));
	float k3 = 1.0 - smoothstep(7.0, 16.0, px);
	float k4 = 1.0 - smoothstep(2.5, 5.5, px);
	if (k3 > 0.0) {
		vec2 s3 = texture(detail, tp / 58.0).rg - 0.5;
		vec2 s4 = texture(detail, tp / 19.0).rg - 0.5;
		n = normalize(n + (vec3(s3.x, s3.y * 0.4, s3.y) * 0.9 * k3 + vec3(s4.x, s4.y * 0.4, s4.y) * 0.5 * k4) * (0.35 + steep0 * 0.7));
	}
	float var1 = texture(detail, wpos.xz / (3100.0 * k)).b;
	float var2 = texture(detail, wpos.xz / (610.0 * k)).b;
	float grain = mix(0.5, texture(detail, wpos.xz / (17.0 * k)).b, k4);
	vec3 SNOW_W = mix(vec3(0.82, 0.85, 0.91), vec3(0.88, 0.9, 0.95), grain);
	SNOW_W *= 0.97 + 0.05 * var1; // broad wind-packed / fresh drifts
	vec3 ROCK_W = mix(vec3(0.14, 0.15, 0.18), vec3(0.24, 0.245, 0.26), var2); // cool dark granite
	// rock strata on the cliffs only (on gentler rock they would draw
	// contour lines): bands 36 units apart, faded out under ~3 px
	float py = max(fwidth(wpos.y), 0.05);
	float strata_k = (1.0 - smoothstep(6.0, 12.0, py)) * steep0;
	float strata = fract(wpos.y / 36.0 + texture(detail, tp / 340.0).b * 0.9);
	ROCK_W *= mix(0.97, 0.9 + 0.14 * smoothstep(0.3, 0.7, strata), strata_k);
	vec3 col = SNOW_W;

	if (h < fields_h && has_feat) {
		col = plains(col, wpos.xz, h, px, n0);
	} else if (h < fields_h) {
		// valley floor. Coordinates along / across the valley (as
		// MountainWorld.valley_point / river_c)
		vec2 AX = vec2(-0.5667, -0.8239);
		float va = dot(wpos.xz, AX);
		float vc = -wpos.x * AX.y + wpos.z * AX.x;
		float dc = vc - (1500.0 * sin(va / 3400.0) + 600.0 * sin(va / 1150.0 + 1.0));
		float d_road = abs(dc - 380.0);
		// zigzag fire trenches in front of each side's pillboxes
		for (int side = -1; side <= 1; side += 2) {
			float zig = abs(fract(vc / 84.0) - 0.5) * 2.0 * 20.0 + 14.0 * sin(vc / 260.0 + float(side));
			float zig1 = abs(fract((vc + 1.0) / 84.0) - 0.5) * 2.0 * 20.0 + 14.0 * sin((vc + 1.0) / 260.0 + float(side));
			float dt = abs(va - float(side) * 1100.0 - zig) / sqrt(1.0 + (zig1 - zig) * (zig1 - zig));
			float on = step(260.0, abs(dc)) * step(abs(dc), 1500.0);
			col = mix(col, vec3(0.62, 0.62, 0.64), cover(7.0 - dt, px) * on * 0.7); // spoil
			col = mix(col, vec3(0.2, 0.19, 0.19), cover(3.2 - dt, px) * on);
		}
		// the valley road: packed, dirty snow, two ruts while they show
		if (abs(va) < 9000.0) {
			vec3 rd = vec3(0.6, 0.58, 0.58) * (0.97 + 0.03 * grain);
			float rut = cover(1.1 - abs(d_road - 3.8), px) * (1.0 - smoothstep(1.5, 3.0, px));
			rd *= 1.0 - 0.28 * rut;
			col = mix(col, rd, cover(11.0 - d_road, px));
		}
	} else {
		// slopes. Snow lies where the ground is gentle enough to hold it
		// (up to ~35 deg), slides off the steep faces, fills gullies and
		// hollows, is blown off the ridges; on steep ground it runs in
		// streaks down the fall line between ribs of bare rock.
		float slope_y = n0.y;
		float wx = n0.x * n0.x;
		float wz = n0.z * n0.z;
		float ws = wx + wz + 1e-4;
		wx /= ws;
		wz /= ws;
		float streak = streaks(wpos.xz, h, wx, wz, vec2(38.0, 260.0), 0.0) * 0.65
			+ streaks(wpos.xz, h, wx, wz, vec2(13.0, 90.0), 31.0) * 0.35;
		float patches = vnoise(wpos.xz / 700.0) * 0.6 + vnoise(wpos.xz / 2100.0 + 9.0) * 0.4;
		float hold = slope_y
			+ clamp(curv * 0.9, -0.16, 0.2)
			+ (streak - 0.5) * 0.34 * (1.0 - smoothstep(0.86, 0.95, slope_y))
			+ (patches - 0.5) * 0.12
			+ 0.1 * smoothstep(1600.0, 3200.0, h); // snow plastered on the high faces
		// the snow line antialiased over a pixel
		float hw = max(fwidth(hold) * 0.6, 0.04);
		float snow = smoothstep(0.61 - hw, 0.61 + hw, hold);
		// couloirs: thin lines of snow running down the steep rock faces
		float coul = streaks(wpos.xz, h, wx, wz, vec2(24.0, 320.0), 57.0);
		float cw = max(fwidth(coul) * 0.6, 0.03);
		snow = max(snow, 0.9 * smoothstep(0.67 - cw, 0.67 + cw, coul) * smoothstep(0.28, 0.44, slope_y));
		float rock_tone = 0.85 + 0.3 * streaks(wpos.xz, h, wx, wz, vec2(60.0, 140.0), 7.0);
		vec3 rock = ROCK_W * rock_tone;
		col = mix(rock, SNOW_W, snow);
		if (has_feat && h < 900.0) {
			// low gentle slopes and valley floors: fields and woods as on the plains
			float low = smoothstep(0.86, 0.95, slope_y) * (1.0 - smoothstep(550.0, 900.0, h)) * snow;
			if (low > 0.0) col = mix(col, plains(col, wpos.xz, h, px, n0), low);
		}
		// snow is smooth: the rocky relief only shows on the rock
		n = normalize(mix(n0, n, 1.0 - snow * 0.85));
	}
	if (h < fields_h) n = normalize(mix(n0, n, has_feat ? 0.5 : 0.25));

	// sunlight with marched shadows
	vec3 sd = normalize(sun_dir);
	float sh = 1.0;
	// start on the smooth (bilinear) surface, not the flat triangle under it:
	// no diamond-shaped self-shadows on gentle slopes
	vec3 p = vec3(wpos.x, max(wpos.y, H(wpos.xz)), wpos.z) + n0 * 6.0;
	float t = 25.0;
	for (int i = 0; i < 26; i++) {
		vec3 q = p + sd * t;
		if (q.y > top_h) break;
		float hq = H(q.xz);
		sh = min(sh, clamp((q.y - hq) / (t * 0.05) + 0.2, 0.0, 1.0));
		if (sh < 0.02) break;
		t *= 1.22;
	}
	float ndl = max(dot(n, sd), 0.0) * sh;
	float band = smoothstep(0.0, 0.07, ndl) * 0.45 + ndl * 0.75;
	vec3 sky = mix(fog_low, fog_color, 0.5 + 0.5 * n.y);
	// painted palette: warm cream sunlight, blue-lavender shade
	vec3 lit = col * (sky * vec3(0.84, 0.92, 1.14) * 0.52 + sun_col * vec3(1.14, 1.02, 0.86) * band * (1.0 - night));
	lit *= 1.0 - shadow_amount(wpos) * 0.45;
	ALBEDO = mix(fogged(lit, wpos), c2, w2);
	}
}
