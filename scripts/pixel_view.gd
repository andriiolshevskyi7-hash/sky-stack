class_name PixelView
extends Node
## Renders the 3D world into a low-res SubViewport, post-processes it at
## that same resolution (bloom + palette), then shows it on screen scaled by
## a WHOLE number with nearest filtering, so every world pixel is the same
## size. HUD/menus are drawn on top at full resolution (project stretch mode
## stays "disabled"). The height cap follows the graphics quality: HD voxel
## (high) ~720 px (672 on a 1344 px phone), medium 540, low 400 (classic).

const MAX_H := 400
## The concepts' colour grading table (tools/make_grade_lut.py).
const GRADE_LUT := "res://assets/style/grade_lut.png"
const MIN_H := 280
const QUALITY_MAX_H := [400, 540, 720]

var world_vp: SubViewport
var post_vp: SubViewport
var post_rect: ColorRect
var overlay: Node2D # low-res 2D overlay (speed lines)
var display: TextureRect
var post_mat: ShaderMaterial
var pixel_scale := 1
var low := Vector2i(400, 224)
var max_h := 720
var _quality_h := 720
## Map art style: render height cap (0 = by graphics quality).
var style_h := 0
var _laid_style := -1
## UI scale for overlays drawn in world pixels (cockpit HUD): 2 at HD.
var ui_k := 1
## The dark contour along silhouettes (outline.gdshader), on the painted
## maps only.
var has_lut := false
var outline: MeshInstance3D
var outline_mat: ShaderMaterial


static func compute(screen: Vector2i, cap: int = MAX_H) -> Array:
	var s := maxi(1, int(ceil(float(screen.y) / cap)))
	var h := screen.y / s
	while h < MIN_H and s > 1:
		s -= 1
		h = screen.y / s
	if s == 1:
		h = screen.y
	var w := int(ceil(float(screen.x) / s))
	return [s, Vector2i(w, h)]


## A map's own pixel height (`target`): the whole-number scale that comes
## nearest to it (not the next one under it, as compute does: on a phone
## 1008 px tall that gave 336 for both 450 and 340), never above `cap`.
## 1344 px tall: 450 -> 448, 340 -> 336; 1008 px: 450 -> 504, 340 -> 336.
static func compute_target(screen: Vector2i, target: int, cap: int) -> Array:
	var s := maxi(1, roundi(float(screen.y) / target))
	while screen.y / s > cap:
		s += 1
	var h := screen.y / s
	return [s, Vector2i(int(ceil(float(screen.x) / s)), h)]


func _ready() -> void:
	world_vp = SubViewport.new()
	world_vp.name = "WorldView"
	world_vp.own_world_3d = true
	world_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_vp.msaa_3d = Viewport.MSAA_DISABLED
	world_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	world_vp.positional_shadow_atlas_size = 0
	world_vp.audio_listener_enable_3d = false
	world_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(world_vp)
	outline_mat = ShaderMaterial.new()
	outline_mat.shader = preload("res://shaders/outline.gdshader")
	outline_mat.render_priority = 127
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	outline = MeshInstance3D.new()
	outline.name = "Outline"
	outline.mesh = qm
	outline.material_override = outline_mat
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (drawn wherever the camera is: never culled)
	outline.custom_aabb = AABB(Vector3(-1e7, -1e7, -1e7), Vector3(2e7, 2e7, 2e7))
	outline.visible = false
	world_vp.add_child(outline)

	post_vp = SubViewport.new()
	post_vp.name = "PostView"
	post_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	post_vp.disable_3d = true
	post_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(post_vp)
	post_rect = ColorRect.new()
	post_mat = ShaderMaterial.new()
	post_mat.shader = preload("res://shaders/post.gdshader")
	post_mat.set_shader_parameter("src", world_vp.get_texture())
	post_mat.set_shader_parameter("src_lin", world_vp.get_texture())
	post_mat.set_shader_parameter("palette", Pal.make_texture())
	has_lut = ResourceLoader.exists(GRADE_LUT)
	if has_lut:
		post_mat.set_shader_parameter("grade_lut", load(GRADE_LUT))
	# bright clean look: no palette snapping / ordered dither, soft bloom
	post_mat.set_shader_parameter("palette_mix", 0.0)
	post_mat.set_shader_parameter("dither_amount", 0.0)
	post_mat.set_shader_parameter("bloom", 0.4)
	post_mat.set_shader_parameter("threshold", 0.975)
	post_rect.material = post_mat
	post_vp.add_child(post_rect)
	overlay = Node2D.new()
	overlay.name = "Overlay"
	post_vp.add_child(overlay)

	display = TextureRect.new()
	display.name = "Display"
	display.texture = post_vp.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)
	get_viewport().size_changed.connect(_relayout)
	_relayout()


func _relayout() -> void:
	var screen := Vector2i(get_viewport().get_visible_rect().size)
	var r := compute_target(screen, style_h, _quality_h) if style_h > 0 and style_h <= _quality_h else compute(screen, max_h)
	pixel_scale = r[0]
	low = r[1]
	ui_k = maxi(1, low.y / 300)
	post_mat.set_shader_parameter("res_k", float(low.y) / 336.0)
	world_vp.size = low
	post_vp.size = low
	post_rect.size = Vector2(low)
	display.size = Vector2(low * pixel_scale)
	display.position = Vector2((screen - low * pixel_scale) / 2)


## Graphics quality -> render resolution (0 low, 1 medium, 2 high).
func set_quality(q: int) -> void:
	_quality_h = QUALITY_MAX_H[clampi(q, 0, 2)]
	_apply_h()


## Map art style: a lower render height for chunky painted pixels (0 = off).
func set_style(h: int, msaa: int = 4) -> void:
	style_h = h
	# the painted-pixel maps: MSAA in the low-res render (4x unless the map
	# says otherwise), so silhouettes (ridges, planes) do not crawl a pixel
	# at a time as the camera moves; the pixel-art Valdmark keeps crisp edges
	var ms := Viewport.MSAA_DISABLED
	if h > 0:
		ms = Viewport.MSAA_4X if msaa >= 4 else (Viewport.MSAA_2X if msaa >= 2 else Viewport.MSAA_DISABLED)
	world_vp.msaa_3d = ms
	_apply_h()


## The contour's strength (0 = off).
func set_outline(k: float) -> void:
	outline.visible = k > 0.001
	outline_mat.set_shader_parameter("strength", k)


func _apply_h() -> void:
	# the map's pixel height, never above what the graphics quality allows
	var h := mini(style_h, _quality_h) if style_h > 0 else _quality_h
	if h != max_h or style_h != _laid_style:
		max_h = h
		_laid_style = style_h
		_relayout()


func set_post(param: String, value: Variant) -> void:
	post_mat.set_shader_parameter(param, value)
