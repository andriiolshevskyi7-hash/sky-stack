// Stable local coordinates keep the paint attached to moving surfaces.
// Use two scales of broken pigment without allocating per-model maps.
float pigment(vec2 uv) {
	vec2 cell = floor(uv);
	vec2 f = smoothstep(vec2(.08),vec2(.92),fract(uv));
	return mix(mix(hash12(cell),hash12(cell+vec2(1,0)),f.x),
		mix(hash12(cell+vec2(0,1)),hash12(cell+vec2(1)),f.x),f.y);
}

vec3 wash_surface(vec3 base, vec3 p, float roof, float dist) {
	if (dist > 1800. || gfx_quality < .5) return base;
	vec2 uv = vec2(p.x+.73*p.z, p.y+.21*p.z-.13*p.x);
	float wash = pigment(uv / vec2(9.,6.))-.5;
	float brush = pigment(uv / vec2(3.2,.89) + wash)-.5;
	float tone = .22*wash + .16*brush;
	if (roof > .5) {
		vec2 tile = p.xz / vec2(2.4,1.35);
		tile.x += .5*floor(tile.y);
		float seam = smoothstep(.72,1.,fract(tile.y + .08*brush));
		tone += (.16*(hash12(floor(tile))-.5)-.21*seam)*(1.-smoothstep(220.,750.,dist));
	}
	return base * (1. + tone*(1.-smoothstep(650.,1800.,dist)));
}

vec3 enamel(vec3 base, vec3 p) {
	vec2 uv = vec2(p.x+.38*p.y,p.z+.59*p.y);
	float wash = pigment(uv*vec2(1.7,3.8));
	float stroke = pigment(uv*vec2(4.,38.) + .3*wash);
	float wear = smoothstep(.85,.96,stroke)*smoothstep(.38,.65,wash);
	return base*(.86+.21*wash+.09*stroke) + vec3(.24,.21,.17)*wear;
}
