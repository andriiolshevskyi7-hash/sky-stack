class_name BridgeKit
extends RefCounted
## The bridges over the Siver from the artist's model sheet
## (docs/art/kits/bridges_kit_01.png; tools/bridge_tex.py cuts the side
## views to assets/bridges/<type>_s.png, the ruined ones to _r.png in the
## same frame, a stretch of each deck from above to _t.png):
##   truss  - the steel truss bridge on stone piers;
##   conc   - the low concrete beam bridge;
##   stone  - the stone arch bridge;
##   pont   - the pontoon bridge (boats under a plank deck).
## Each is modular as drawn: the head (an abutment and what the drawing has
## up to its first repeating unit), the unit (a span and its pier) repeated
## to the length the river wants, the tail; never stretched - one scale,
## K units a sheet pixel. A ruined bridge is the same with one unit (or
## two) taken from the ruined drawing (missions 5-6 swap the whole bridge).
## The drawing stands on two cut-out planes along the deck's edges (its
## railings, lamps, trusses, arches as drawn); the solid body under them
## (deck, piers, the arches' vaults) follows the drawing's own outline
## column by column (pixel steps: the arches' curve as the sheet draws
## it), its top the deck seen from above. Local frame: x along the bridge
## (head at -x), y up from the water's surface, z across. No normals (the
## shader lights faces flat). COLOR.a the face's source (bridge_kit.gdshader).

## units a sheet pixel: the deck about 21-30 across (our trucks 12.7)
const K := 0.5
## per type (frame pixels; rows down from the crop's top):
##   water - the waterline's row, road - the deck's surface, w - the deck's
##   width (the top view), head / unit / tail - their columns [from, to),
##   ruin - the ruined drawing's columns replacing whole units, float - no
##   pier down to the bed (the pontoon's boats float), chords - the truss's
##   top chord rows (from above it shows)
const TYPES := {
	"truss": {"water": 95, "road": 47, "w": 45, "head": [11, 203], "unit": [203, 443], "tail": [443, 516],
		"ruin": [203, 443], "chords": [6, 12]},
	"conc": {"water": 78, "road": 37, "w": 42, "head": [12, 109], "unit": [109, 185], "tail": [419, 516],
		"ruin": [264, 419]},
	"stone": {"water": 95, "road": 38, "w": 59, "head": [10, 137], "unit": [137, 236], "tail": [434, 510],
		"ruin": [236, 335]},
	"pont": {"water": 37, "road": 24, "w": 40, "head": [12, 92], "unit": [92, 168], "tail": [470, 522],
		"float": true},
}
## the body's pixel columns grouped per LOD (finer near)
const GROUP := [2, 6, 16]
## the face sources (COLOR.a)
const SIDE := 1.0
const RUIN := 0.9
const TOP := 0.8
const PROP := 0.7
const PLAIN := 0.5
const BED := -14.0 # the piers' feet (under the river's bed)

static var _imgs := {}
static var _mats := {}

var st := SurfaceTool.new()
var tris := 0


static func image(path: String) -> Image:
	if not _imgs.has(path):
		var t: Texture2D = load(path)
		var im := t.get_image()
		if im.is_compressed():
			im.decompress()
		_imgs[path] = im
	return _imgs[path]


## The type's material (shared: its `lights` set by Bridges).
static func material(type: String) -> ShaderMaterial:
	if not _mats.has(type):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/bridge_kit.gdshader")
		if TYPES.has(type):
			m.set_shader_parameter("tex_s", load("res://assets/bridges/%s_s.png" % type))
			if TYPES[type].has("ruin"):
				m.set_shader_parameter("tex_r", load("res://assets/bridges/%s_r.png" % type))
			m.set_shader_parameter("tex_t", load("res://assets/bridges/%s_t.png" % type))
		else:
			m.set_shader_parameter("tex_s", load("res://assets/bridges/%s.png" % type))
		_mats[type] = m
	return _mats[type]


## The unit's length (units) and the head's and tail's.
static func unit_len(type: String) -> float:
	var u: Array = TYPES[type]["unit"]
	return float(u[1] - u[0]) * K


static func ends_len(type: String) -> float:
	var t: Dictionary = TYPES[type]
	return float(t["head"][1] - t["head"][0] + t["tail"][1] - t["tail"][0]) * K


## The abutments' length at each end (the drawn block solid to the water
## at the head's start and the tail's end): the bridge's ends on the bank.
static func abut_len(type: String, tail: bool) -> float:
	var t: Dictionary = TYPES[type]
	var im := image("res://assets/bridges/%s_s.png" % type)
	var r: Array = t["tail"] if tail else t["head"]
	var n := 0
	var x: int = r[1] - 1 if tail else r[0]
	while n < 120 and _bottom(im, x, t) >= int(t["water"]) - 3:
		n += 1
		x += -1 if tail else 1
	return float(n) * K


## How many units a crossing `span` long needs (the water between the
## abutments' inner faces at least that).
static func units_for(type: String, span: float) -> int:
	var inner := ends_len(type) - abut_len(type, false) - abut_len(type, true)
	return maxi(1, ceili((span - inner) / unit_len(type)))


## The bridge's whole length with `n` units.
static func length(type: String, n: int) -> float:
	return ends_len(type) + n * unit_len(type)


## The deck's height over the water.
static func deck_y(type: String) -> float:
	var t: Dictionary = TYPES[type]
	return float(int(t["water"]) - int(t["road"])) * K


static func width(type: String) -> float:
	return float(TYPES[type]["w"]) * K


## A bridge of `n` units, the unit `ruined` (from the start, -1 none)
## taken from the ruined drawing; at LOD `lod` (0 near .. 2 far).
static func mesh(type: String, n: int, ruined: int, lod: int) -> ArrayMesh:
	var k := BridgeKit.new()
	return k._build(type, n, ruined, lod)


# ------------------------------------------------------------------ build

## The lowest row of the body under the deck's surface at column `x`
## (contiguous drawing down from the road, gaps of 2 pixels bridged), or
## -1 where nothing is drawn there.
static func _bottom(im: Image, x: int, t: Dictionary) -> int:
	if x < 0 or x >= im.get_width():
		return -1
	# (its start: the first drawn row a little under the road's - the
	# railing's gaps lie on the road's own row)
	var y: int = int(t["road"]) + 1
	var y_end := y + 7
	while y < y_end and im.get_pixel(x, y).a < 0.25:
		y += 1
	if y >= y_end:
		return -1
	var last := y
	var gap := 0
	while y < im.get_height():
		if im.get_pixel(x, y).a >= 0.25:
			last = y
			gap = 0
		else:
			gap += 1
			if gap > 2:
				break
		y += 1
	return last


func _build(type: String, n: int, ruined: int, lod: int) -> ArrayMesh:
	var t: Dictionary = TYPES[type]
	var ims := image("res://assets/bridges/%s_s.png" % type)
	var imr: Image = image("res://assets/bridges/%s_r.png" % type) if t.has("ruin") else null
	# the modules: [image, its source flag, from, to]
	var mods: Array = []
	mods.append([ims, SIDE, t["head"][0], t["head"][1]])
	var ru: Array = t.get("ruin", [])
	var rn := 0
	if ruined >= 0 and imr != null:
		rn = maxi(1, roundi(float(ru[1] - ru[0]) / float(t["unit"][1] - t["unit"][0])))
	var i := 0
	while i < n:
		if rn > 0 and i == ruined:
			mods.append([imr, RUIN, ru[0], ru[1]])
			i += rn
		elif imr == null and i == ruined:
			# (no ruined drawing - the pontoon: a section gone, a gap)
			mods.append([null, SIDE, t["unit"][0], t["unit"][1]])
			i += 1
		else:
			mods.append([ims, SIDE, t["unit"][0], t["unit"][1]])
			i += 1
	mods.append([ims, SIDE, t["tail"][0], t["tail"][1]])
	var total := 0.0
	for md: Array in mods:
		total += float(int(md[3]) - int(md[2])) * K
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -total * 0.5
	for md: Array in mods:
		if md[0] != null:
			_module(md[0], float(md[1]), int(md[2]), int(md[3]), x0, t, type, lod)
		x0 += float(int(md[3]) - int(md[2])) * K
	return st.commit()


## One module: the drawing's columns [p0, p1) of `im` from x `x0`.
func _module(im: Image, src: float, p0: int, p1: int, x0: float, t: Dictionary, type: String, lod: int) -> void:
	var wr: int = t["water"]
	var hw := float(t["w"]) * K * 0.5
	var tw := float(im.get_width())
	var th := float(im.get_height())
	var x1 := x0 + float(p1 - p0) * K
	var ytop := float(wr) * K
	var ybot := float(wr - im.get_height()) * K
	# the two drawn planes along the deck's edges
	for zs: float in [hw, -hw]:
		_quad([Vector3(x0, ytop, zs), Vector3(x1, ytop, zs), Vector3(x1, ybot, zs), Vector3(x0, ybot, zs)],
			[Vector2(p0 / tw, 0.0), Vector2(p1 / tw, 0.0), Vector2(p1 / tw, 1.0), Vector2(p0 / tw, 1.0)], Color(1, 1, 1, src))
	# the body: per group of columns its bottom (the drawing's outline)
	var g: int = GROUP[lod]
	var yr := float(wr - int(t["road"])) * K
	var tile := image("res://assets/bridges/%s_t.png" % type)
	var tl := float(tile.get_width()) * K
	var bz := hw - 0.25
	var px := p0
	var runs: Array = [] # [from px, to px, bottom row]
	while px < p1:
		var q := mini(px + g, p1)
		var bs: Array[int] = []
		for x in range(px, q):
			bs.append(_bottom(im, x, t))
		bs.sort()
		var b: int = bs[bs.size() / 2]
		if runs.size() > 0 and int(runs[-1][2]) == b and int(runs[-1][1]) == px:
			runs[-1][1] = q
		else:
			runs.append([px, q, b])
		px = q
	for r: Array in runs:
		var b: int = r[2]
		if b < 0:
			continue
		var xa := x0 + float(int(r[0]) - p0) * K
		var xb := x0 + float(int(r[1]) - p0) * K
		var yb := float(wr - b) * K
		if b >= wr - 3 and not t.get("float", false):
			yb = BED
		var mid := (int(r[0]) + int(r[1])) / 2
		var cs := _col(im, mid, int(t["road"]) + 2, b)
		# the deck's top: the deck seen from above, in tiles along it
		_quad([Vector3(xa, yr, -bz), Vector3(xb, yr, -bz), Vector3(xb, yr, bz), Vector3(xa, yr, bz)],
			[Vector2(xa / tl, 0.0), Vector2(xb / tl, 0.0), Vector2(xb / tl, 1.0), Vector2(xa / tl, 1.0)], Color(1, 1, 1, TOP))
		# underneath, and its ends (the drawing's colour there, darker below)
		var under := Color(cs.r * 0.62, cs.g * 0.62, cs.b * 0.7, PLAIN)
		_quad([Vector3(xa, yb, -bz), Vector3(xb, yb, -bz), Vector3(xb, yb, bz), Vector3(xa, yb, bz)], [], under)
		for xe: float in [xa, xb]:
			_quad([Vector3(xe, yr, -bz), Vector3(xe, yr, bz), Vector3(xe, yb, bz), Vector3(xe, yb, -bz)], [], Color(cs.r, cs.g, cs.b, PLAIN))
	# the truss's top chords and the ties across them (seen from above)
	if t.has("chords") and lod < 2:
		var cr: Array = t["chords"]
		var ya := float(wr - int(cr[0])) * K
		var yc := float(wr - int(cr[1])) * K
		var on := -1
		for x in range(p0, p1 + 1):
			var has := x < p1 and im.get_pixel(x, int(cr[0]) + 3).a >= 0.25
			if has and on < 0:
				on = x
			elif not has and on >= 0:
				if x - on >= 6:
					var xa := x0 + float(on - p0) * K
					var xb := x0 + float(x - p0) * K
					var cc := _col(im, (on + x) / 2, int(cr[0]), int(cr[1]))
					for zc: float in [hw - 0.7, -hw + 0.7]:
						_box(Vector3(xa, yc, zc - 0.6), Vector3(xb, ya, zc + 0.6), cc)
					var xt := xa + 6.0
					while xt < xb - 3.0:
						_box(Vector3(xt - 0.5, ya - 1.0, -hw + 0.7), Vector3(xt + 0.5, ya, hw - 0.7), cc)
						xt += 12.0
				on = -1


## The drawing's mean colour down column `x` between rows a and b.
func _col(im: Image, x: int, a: int, b: int) -> Color:
	var c := Color(0, 0, 0)
	var nn := 0
	for y in range(a, maxi(b, a + 1)):
		var p := im.get_pixel(clampi(x, 0, im.get_width() - 1), clampi(y, 0, im.get_height() - 1))
		if p.a > 0.25:
			c += p
			nn += 1
	if nn == 0:
		return Color(0.5, 0.5, 0.56, PLAIN)
	c /= float(nn)
	return Color(c.r, c.g, c.b, PLAIN)


func _quad(p: Array, uv: Array, col: Color) -> void:
	var idx := [0, 1, 2, 0, 2, 3]
	for i: int in idx:
		st.set_color(col)
		st.set_uv(uv[i] if uv.size() == 4 else Vector2.ZERO)
		st.add_vertex(p[i])
	tris += 2


func _box(a: Vector3, b: Vector3, col: Color) -> void:
	var c := Color(col.r, col.g, col.b, PLAIN)
	_quad([Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], [], c)
	_quad([Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)], [], c)
	_quad([Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], [], c)
	_quad([Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z)], [], c)
	_quad([Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z)], [], c)
