class_name UI
## Full-resolution lettering and enamel plates over the pixel world.
const NAVY := Color("111d32ed")
const NAVY_HI := Color("233754f8")
const BORDER := Color("879ab3")
const BORDER_DIM := Color("526580")
const ORANGE := Color("ffaf53")
const ORANGE_HI := Color("ffdd94")
const WHITE_FILL := Color("dae6f2")
const INK := Color("10192b")
const TEXT := Color("f6f3e7")
const MUTED := Color("b0c1db")
const GOLD := Color("ffbf68")
const RED := Color(1.0, 0.42, 0.38)
const BLUE := Color(0.4, 0.7, 1.0)
const GREEN := Color(0.35, 0.85, 0.45)

enum { NORMAL, PRIMARY, SELECTED, DISABLED, GOOD }

static var _base: Font
static var _cache := {}
static var _press := {}
static var _coins := -1.0
static var _coins_ms := 0


static func _load_face(path: String) -> FontFile:
	var f: FontFile = load(path)
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.force_autohinter = false
	f.multichannel_signed_distance_field = false
	return f


static func base_font() -> Font:
	if _base == null:
		var face := _load_face("res://assets/fonts/RussoOne-Regular.ttf")
		face.hinting = TextServer.HINTING_NORMAL
		face.fallbacks = [ThemeDB.fallback_font]
		_base = face
	return _base


static func min_px() -> int:
	return maxi(10, roundi(DisplayServer.window_get_size().y / 60.0))


const SCALE := 1.0

static func px(size: float) -> int:
	return maxi(min_px(), roundi(size * SCALE))


## Split text into lines no wider than w at a font size (word wrap; a single
## over-long word stays on its own line).
static func wrap_lines(t: String, size: float, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in t.split(" ", false):
		var trial := word if cur == "" else cur + " " + word
		if cur != "" and width(trial, size) > w:
			out.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "" or out.is_empty():
		out.append(cur)
	return out


## Text that wraps onto more lines instead of shrinking. `pos` is the
## baseline of a single line; extra lines are centred around it, grow
## downwards (down = 1) or upwards so the last line sits on pos (down = -1). Only if it would need more than max_lines
## does the size step down. Returns the number of lines drawn.
static func text_wrap(ci: CanvasItem, pos: Vector2, t: String, size: float, col: Color, w: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_lines: int = 2, down: int = 0, outline: int = 0) -> int:
	var fs := float(px(size))
	var lines := wrap_lines(t, fs, w)
	# only when it cannot wrap (too many lines, or one word wider than w)
	# does the size step down
	while (lines.size() > max_lines or _widest(lines, fs) > w) and fs > float(min_px()):
		fs -= 1.0
		lines = wrap_lines(t, fs, w)
	var lh := fs * 1.05
	var y0 := pos.y - (lines.size() - 1) * lh * 0.5
	if down > 0:
		y0 = pos.y
	elif down < 0:
		y0 = pos.y - (lines.size() - 1) * lh
	for i in lines.size():
		var lp := Vector2(pos.x, y0 + i * lh)
		_text_px(ci, lp, lines[i], int(fs), col, align, w, outline)
	return lines.size()


static func _widest(lines: PackedStringArray, fs: float) -> float:
	var m := 0.0
	for l in lines:
		m = maxf(m, width(l, fs))
	return m


static func _text_px(ci: CanvasItem, pos: Vector2, t: String, fs: int, col: Color, align: HorizontalAlignment, w: float, outline: int) -> void:
	var f := font(fs)
	pos = pos.round()
	if outline > 0:
		ci.draw_string_outline(f, pos, t, align, w, fs, outline, Color(0, 0, 0, 0.75))
	ci.draw_string(f, pos, t, align, w, fs, col)


## Track display sizes more widely than small instrument labels.
static func font(size_px: int) -> Font:
	if not _cache.has(size_px):
		var fv := FontVariation.new()
		fv.base_font = base_font()
		fv.spacing_glyph = roundi(size_px / 32.0)
		fv.spacing_space = roundi(size_px / 32.0)
		_cache[size_px] = fv
	return _cache[size_px]


## Width of t at an already snapped pixel size.
static func width(t: String, fs_px: float) -> float:
	var fs := int(fs_px)
	return font(fs).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## Largest snapped size <= size at which t fits in w (returned as a layout
## size, i.e. already divided by SCALE).
static func fit(t: String, size: float, w: float) -> float:
	var fs := float(px(size))
	while fs > float(min_px()) and width(t, fs) > w:
		fs -= 1.0
	return fs / SCALE


static func text(ci: CanvasItem, pos: Vector2, t: String, size: float, col: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0, outline: int = 0) -> void:
	_text_px(ci, pos, t, px(size), col, align, w, outline)


## Border thickness: 1 px on small screens, 2 px on big ones.
static func bw(s: float) -> float:
	return 2.0 if s >= 1.2 else 1.0


static func frame(ci: CanvasItem, r: Rect2, s: float, col: Color) -> void:
	r = Rect2(r.position.round(), r.size.round())
	var b := bw(s)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, b)), col)
	ci.draw_rect(Rect2(Vector2(r.position.x, r.end.y - b), Vector2(r.size.x, b)), col)
	ci.draw_rect(Rect2(r.position, Vector2(b, r.size.y)), col)
	ci.draw_rect(Rect2(Vector2(r.end.x - b, r.position.y), Vector2(b, r.size.y)), col)


static func panel(ci: CanvasItem, r: Rect2, s: float, fill: Color = NAVY, border: Color = BORDER) -> void:
	r = Rect2(r.position.round(), r.size.round())
	var b := bw(s)
	var cut := minf(roundf(5*s), floorf(minf(r.size.x,r.size.y)/5))
	if cut < 2:
		ci.draw_rect(r, fill)
		frame(ci, r, s, border)
		return
	var x := r.position.x
	var y := r.position.y
	var u := r.end.x
	var v := r.end.y
	var pts := PackedVector2Array([Vector2(x+cut,y),Vector2(u-cut,y),Vector2(u,y+cut),
		Vector2(u,v-cut),Vector2(u-cut,v),Vector2(x+cut,v),Vector2(x,v-cut),Vector2(x,y+cut)])
	ci.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	ci.draw_polyline(pts, border, b)
	ci.draw_rect(Rect2(x+cut,y+b,r.size.x-2*cut,b), Color(1,1,1,0.14))
	ci.draw_rect(Rect2(x+cut,v-3*b,r.size.x-2*cut,2*b), Color(0,0,0,0.23))


## Remember a press (for the bounce + darker pressed look).
static func press(key: String) -> void:
	_press[key] = Time.get_ticks_msec()


## 0..1..0 over 180 ms after a press.
static func bounce(key: String) -> float:
	var dt := (Time.get_ticks_msec() - int(_press.get(key, -100000))) / 1000.0
	return sin(clampf(dt / 0.18, 0.0, 1.0) * PI) if dt < 0.18 else 0.0


static func button(ci: CanvasItem, r: Rect2, label: String, s: float, kind: int = NORMAL, size: float = 20.0, key: String = "", symbol := "") -> void:
	var k := bounce(key if key != "" else label)
	r = r.grow(-minf(r.size.x, r.size.y) * 0.05 * k)
	var fill := NAVY
	var border := BORDER
	var col := TEXT
	match kind:
		PRIMARY:
			fill = ORANGE
			border = ORANGE_HI
			col = INK
		SELECTED:
			fill = WHITE_FILL
			border = Color.WHITE
			col = INK
		DISABLED:
			fill = Color(0.12, 0.14, 0.2, 0.85)
			border = BORDER_DIM
			col = MUTED
		GOOD:
			fill = Color(0.12, 0.42, 0.22, 0.95)
			border = GREEN
	if k > 0.0:
		fill = fill.darkened(0.25)
	panel(ci, r, s, fill, border)
	if symbol != "":
		var center := r.position + Vector2(36*s, r.size.y/2)
		icon(ci, center, 1.2*s, symbol, col if kind != NORMAL else GOLD)
		ci.draw_rect(Rect2(r.position + Vector2(68,14)*s, Vector2(bw(s), r.size.y-28*s)), Color(col,0.3))
		var space := r.size.x - 132*s
		var fs := fit(label, size*s, space)
		text(ci, Vector2(r.position.x+90*s,r.get_center().y+fs*0.36),label,fs,col)
		icon(ci, Vector2(r.end.x-27*s,center.y),0.7*s,"next",col)
		return
	# long labels wrap onto two lines (centred) instead of shrinking
	var fs := float(px(size * s))
	text_wrap(ci, Vector2(r.position.x + 6.0 * s, r.get_center().y + fs * 0.34), label, size * s, col, r.size.x - 12.0 * s, HORIZONTAL_ALIGNMENT_CENTER, 2)


## Slide-in offset (px) for a panel opened `t` seconds ago.
static func slide(t: float, s: float) -> float:
	var k := clampf(t / 0.28, 0.0, 1.0)
	return (1.0 - (1.0 - pow(1.0 - k, 3.0))) * 40.0 * s


## Coin counter that ticks up/down towards the real value.
static func coins_shown(real: int) -> int:
	var now := Time.get_ticks_msec()
	var dt := minf(0.1, (now - _coins_ms) / 1000.0)
	_coins_ms = now
	if _coins < 0.0:
		_coins = real
	var diff := real - _coins
	_coins += signf(diff) * minf(absf(diff), maxf(1.0, absf(diff) * 6.0 * dt) + 40.0 * dt)
	return int(round(_coins))

# Icons share a 24-unit grid. Snap each vertex at the final display scale.
const SYMBOLS := {
	"map": [[-11,-8,-4,-11,4,-8,11,-11,11,8,4,11,-4,8,-11,11,-11,-8],[-4,-11,-4,8],[4,-8,4,11]],
	"hangar": [[-11,10,-11,-4,0,-11,11,-4,11,10,-11,10],[-6,10,-6,-2,6,-2,6,10],[-6,3,6,3]],
	"flight": [[0,-11,2,-7,2,-3,11,2,11,4,2,2,1,7,5,10,-5,10,-1,7,-2,2,-11,4,-11,2,-2,-3,-2,-7,0,-11]],
	"settings": [[-11,-7,-6,-7],[-2,-7,11,-7],[-11,0,3,0],[7,0,11,0],[-11,7,-4,7],[0,7,11,7],[-6,-10,-2,-10,-2,-4,-6,-4,-6,-10],[3,-3,7,-3,7,3,3,3,3,-3],[-4,4,0,4,0,10,-4,10,-4,4]],
	"next": [[-4,-8,4,0,-4,8]],
	"speed": [[-10,6,-10,-3,-5,-9,5,-9,10,-3,10,6],[0,3,6,-5],[-5,7,5,7]],
	"alt": [[-11,8,-2,-8,7,8,-11,8],[2,0,6,-5,12,8,6,8]],
	"load": [[-10,0,-5,0,-2,-8,2,8,5,0,10,0]],
	"view": [[-12,0,-6,-6,6,-6,12,0,6,6,-6,6,-12,0],[0,-3,3,0,0,3,-3,0,0,-3]],
	"pause": [[-4,-8,-4,8],[4,-8,4,8]]
}

static func icon(ci: CanvasItem, center: Vector2, scale: float, symbol: String, color: Color) -> void:
	for path: Array in SYMBOLS[symbol]:
		var points := PackedVector2Array()
		for i in range(0,path.size(),2):
			points.append((center + Vector2(path[i],path[i+1])*scale).round())
		ci.draw_polyline(points,color,maxf(1,roundf(scale*(4 if symbol == "pause" else 2))))


static func backdrop(ci: CanvasItem, image: Texture2D, vs: Vector2) -> void:
	var size := image.get_size()
	var scaled := size * maxf(vs.x/size.x,vs.y/size.y)
	ci.draw_texture_rect(image,Rect2((vs-scaled)*0.5,scaled),false)


const BRASS := Color("daa461")
const IVORY := Color("fff0cb")
const ENAMEL := Color("211f20ed")

static func instrument_plate(ci: CanvasItem, r: Rect2, s: float, alpha := 1.0, pressed := false) -> void:
	var fill := Color("503523") if pressed else ENAMEL
	panel(ci, r, s, Color(fill, fill.a * alpha), Color(BRASS, alpha))
	var inset := r.grow(-roundf(4*s))
	frame(ci, inset, s, Color(Color("8e714d"), alpha*0.68))
	for x in [inset.position.x + 5*s, inset.end.x - 5*s]:
		for y in [inset.position.y + 5*s, inset.end.y - 5*s]:
			var p := Vector2(x,y).round()
			ci.draw_circle(p, 3*s, Color(Color.BLACK,alpha))
			ci.draw_circle(p, 2.2*s, Color(BRASS,alpha))
			ci.draw_line(p-Vector2.ONE*s,p+Vector2.ONE*s,Color(INK,alpha),bw(s))
