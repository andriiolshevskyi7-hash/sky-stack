class_name Cockpit
extends Node2D
## Symbology layer of the cockpit view (the cockpit itself is 3D geometry,
## see Cockpit3D). Drawn in the world's render on top of the composited image:
##  HUD     - green symbology ONLY inside the combiner glass, as projected
##            from the 3D cockpit (it moves with the head): heading tape,
##            boxed speed and altitude, pitch ladder around the boresight,
##            flight-path marker, gun reticle per tier, G / rounds / AAM /
##            throttle read-outs; brighter at night
##  helmet  - seeker circle with arcs / a triangle towards enemies, yellow
##            brackets on enemies, red lock circle, yellow lead marker; these
##            may sit anywhere on the glass (not over the instrument panel)

var game: Node
var size := Vector2(748, 336)
var alpha := 0.0
## Fraction of the screen height where the glareshield lip is (HUD layer
## keeps markers above it).
var DASH_FRAC := 0.7

var HUD := Color(0.47, 0.95, 0.55, 0.92)
var HUD_DIM := Color(0.47, 0.95, 0.55, 0.5)
const YEL := Color("ffd84a")
const YEL_DIM := Color(1.0, 0.85, 0.3, 0.55)
const RED := Color("ff3b30")
const ORANGE := Color("f0580e")
const RETICLES := ["cross", "circle", "pipper", "diamond"]

var _font: Font
var _clip := Rect2()


func _ready() -> void:
	_font = UI.font(8)


func ptext(pos: Vector2, t: String, col: Color, center: bool = false, sc: int = 1) -> void:
	PixFont.draw(self, pos, t, col, center, sc)


func wtext(pos: Vector2, key: String, col: Color, fs: int = 8) -> void:
	var t := tr(key)
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, Vector2(floorf(pos.x - w * 0.5), floorf(pos.y)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _process(_d: float) -> void:
	visible = alpha > 0.02
	if visible:
		queue_redraw()


var px_k := 1.0


## The reflector ring was drawn on the sight glass this frame (the HUD
## then draws no second reticle of its own).
var sight_on := false


func _draw() -> void:
	if game == null or game.cockpit3d == null:
		return
	modulate.a = alpha
	var jet: Jet = game.jet
	var c3: Cockpit3D = game.cockpit3d
	var night: float = game.daynight.night if game.daynight != null else 0.0
	var g: Color = c3.glow
	HUD = Color(g.r, g.g, g.b, lerpf(0.85, 1.0, night))
	HUD_DIM = Color(g.r, g.g, g.b, lerpf(0.45, 0.6, night))
	# the overlay is drawn in "classic" low-res pixels (px_k = 2 at HD), so
	# the symbology keeps its size on screen and gets twice as sharp
	var ly := c3.lip_y() / px_k
	DASH_FRAC = clampf(ly / maxf(1.0, size.y), 0.3, 1.0)
	var hs: Array = c3.hud_screen()
	var hr: Rect2 = Rect2(hs[0].position / px_k, hs[0].size / px_k)
	var bs: Vector2 = hs[1] / px_k if hs[1] != Vector2.INF else Vector2.INF
	var head_turned: bool = game.cam.look.length() > 0.25
	# the HUD is only readable looking through the combiner
	sight_on = false
	if hr.size.x > 10.0 and bs != Vector2.INF and game.cam.look.length() < 0.3:
		_hud(jet, hr, bs.round(), c3.tier)
	_targets(jet, bs.round() if bs != Vector2.INF else size * 0.5, ly, head_turned)


# ------------------------------------------------------------------ HUD

## Line clipped to the combiner (Liang-Barsky).
func _cline(a: Vector2, b: Vector2, col: Color) -> void:
	var r := _clip
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var pq := [[-d.x, a.x - r.position.x], [d.x, r.end.x - a.x], [-d.y, a.y - r.position.y], [d.y, r.end.y - a.y]]
	for e: Array in pq:
		var p: float = e[0]
		var q: float = e[1]
		if absf(p) < 1e-6:
			if q < 0.0:
				return
		else:
			var t := q / p
			if p < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
	if t0 > t1:
		return
	draw_line((a + d * t0).round(), (a + d * t1).round(), col, 1.0)


## The reflector gunsight: an amber ring with ticks and a centre dot
## projected on the sight's glass (the plane's speed, height and ammo are
## on the status strip, as outside the cockpit).
func _hud(_jet: Jet, hr: Rect2, c: Vector2, _tier: int) -> void:
	# a collimated image at infinity: it sits where the rounds go, on the
	# glass in steady flight and past its edge in a hard turn
	_clip = Rect2(Vector2.ZERO, size)
	var r := floorf(minf(hr.size.x, hr.size.y) * 0.34)
	if r < 4.0 or not _clip.grow(-r).has_point(c):
		return
	sight_on = true
	var col := Color(1.0, 0.62, 0.22, HUD.a)
	draw_arc(c, r, 0, TAU, 32, col, 1.0)
	for k in 4:
		var d := Vector2.RIGHT.rotated(k * PI * 0.5)
		draw_line(c + d * (r - 2.0), c + d * (r + 3.0), col, 1.0)
	draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), col)


func _reticle(c: Vector2, tier: int) -> void:
	match RETICLES[clampi(tier - 1, 0, 3)]:
		"cross":
			draw_line(c + Vector2(-3, 0), c + Vector2(3, 0), HUD, 1.0)
			draw_line(c + Vector2(0, -3), c + Vector2(0, 3), HUD, 1.0)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var p := c + Vector2(sx * 9.0, sy * 9.0)
					draw_line(p, p - Vector2(sx * 4.0, 0), HUD, 1.0)
					draw_line(p, p - Vector2(0, sy * 4.0), HUD, 1.0)
		"circle":
			draw_arc(c, 7.0, 0, TAU, 18, HUD, 1.0)
			draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), HUD)
		"pipper":
			var amm := clampf(game.jet.ammo / Jet.MAX_AMMO, 0.0, 1.0)
			draw_arc(c, 8.0, -PI * 0.5, -PI * 0.5 + TAU * amm, 20, HUD, 1.0)
			draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), HUD)
		"diamond":
			draw_polyline(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0), c + Vector2(0, -6)]), HUD, 1.0)
			draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), HUD)


# ------------------------------------------------------------------ helmet

func _targets(jet: Jet, c: Vector2, lip: float, head_turned: bool) -> void:
	var m: Missiles = game.missiles
	var w := size.x
	var tgts: Array = []
	for pl in game.fleet.planes:
		if pl.alive and pl.team != jet.team:
			tgts.append(pl)
	var sr := 40.0
	if not tgts.is_empty() and not head_turned:
		for k in 24:
			var a0 := TAU * k / 24.0
			draw_arc(c, sr, a0, a0 + TAU / 48.0, 3, YEL_DIM, 1.0)
	var cam_r: Vector3 = game.cam.global_transform.basis.x
	var cam_u: Vector3 = game.cam.global_transform.basis.y
	var nearest := 1e9
	var near_ang := 0.0
	for e in tgts:
		var ep: Vector3 = Missiles.tpos(e)
		if ep == Vector3.INF:
			continue
		var to: Vector3 = ep - game.cam.global_position
		var dist := to.length()
		var behind: bool = game.cam.is_position_behind(ep)
		var sp := Vector2.ZERO
		if not behind:
			sp = (game.cam.unproject_position(ep) / px_k).round()
		var on_glass := not behind and sp.y < lip - 4 and sp.y > 4 and sp.x > 6 and sp.x < w - 6
		var ang := atan2(-to.dot(cam_u), to.dot(cam_r)) if (behind or not on_glass or sp.distance_to(c) > sr) else (sp - c).angle()
		if dist < nearest:
			nearest = dist
			near_ang = ang
		if on_glass and e != m.lock_target:
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var p := sp + Vector2(sx * 6.0, sy * 6.0)
					draw_line(p, p - Vector2(sx * 3.0, 0), YEL, 1.0)
					draw_line(p, p - Vector2(0, sy * 3.0), YEL, 1.0)
		if (not on_glass or sp.distance_to(c) > sr) and not head_turned:
			draw_arc(c, sr, ang - 0.12, ang + 0.12, 6, YEL, 1.0)
	if nearest < 1e8 and not head_turned:
		var tn := Vector2(cos(near_ang), sin(near_ang))
		var tp := c + tn * (sr + 1)
		var tt := Vector2(-tn.y, tn.x)
		draw_colored_polygon(PackedVector2Array([tp + tn * 6.0, tp + tt * 3.0, tp - tt * 3.0]), YEL)
	var lpos: Vector3 = Missiles.tpos(m.lock_target)
	if lpos != Vector3.INF and not game.cam.is_position_behind(lpos):
		var lp2: Vector2 = (game.cam.unproject_position(lpos) / px_k).round()
		if lp2.y < lip:
			var k := clampf(m.lock_t / m.lock_time, 0.0, 1.0)
			var rr := lerpf(26.0, 9.0, k)
			draw_arc(lp2, rr, 0, TAU, 28, RED if m.locked else YEL, 1.0)
			var e = m.lock_target
			var dist2: float = jet.position.distance_to(lpos)
			var lead: Vector3 = lpos + Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * e.speed * dist2 / 600.0
			if not game.cam.is_position_behind(lead):
				var ld: Vector2 = (game.cam.unproject_position(lead) / px_k).round()
				draw_arc(ld, 3.0, 0, TAU, 10, YEL, 1.0)
				draw_line(lp2, ld, Color(YEL.r, YEL.g, YEL.b, 0.4), 1.0)
			if m.locked:
				wtext(lp2 + Vector2(0, rr + 10), "LOCK", RED)
