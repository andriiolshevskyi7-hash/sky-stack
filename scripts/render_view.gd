class_name RenderView
extends Node
## The world renders into its own view at the screen's resolution (a lower
## share of it only on the low and medium graphics settings), then the post
## pass (bloom, light shafts, haze, the colour trims) draws it to the screen.
## The HUD stays at screen resolution, including on tall phones.

## Graphics quality -> the share of the screen's height the world renders at.
const QUALITY_SCALE := [0.6, 0.8, 1.0]

var world_vp: SubViewport
var post_vp: SubViewport
var post_rect: ColorRect
var overlay: Node2D # 2D overlay in the render's resolution (speed lines, cockpit)
var display: TextureRect
var post_mat: ShaderMaterial
## Screen pixels per render pixel (1 at high quality).
var view_scale := 1.0
## The render's size in pixels.
var res := Vector2i(1280, 720)
var _quality := 2
## the free camera's 3D resolution (fraction of the screen; 0 = the quality's)
var res_scale := 0.0
## UI scale for overlays drawn in render pixels (cockpit HUD): 2 at 720p.
var ui_k := 1


## The render size for a screen at a graphics quality.
static func compute(screen: Vector2i, quality: int = 2) -> Vector2i:
	var k: float = QUALITY_SCALE[clampi(quality, 0, 2)]
	return Vector2i(maxi(1, roundi(screen.x * k)), maxi(1, roundi(screen.y * k)))


func _ready() -> void:
	world_vp = SubViewport.new()
	world_vp.name = "WorldView"
	world_vp.own_world_3d = true
	world_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_vp.msaa_3d = Viewport.MSAA_DISABLED
	world_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	world_vp.positional_shadow_atlas_size = 0
	world_vp.audio_listener_enable_3d = false
	add_child(world_vp)

	post_vp = SubViewport.new()
	post_vp.name = "PostView"
	post_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	post_vp.disable_3d = true
	add_child(post_vp)
	post_rect = ColorRect.new()
	post_mat = ShaderMaterial.new()
	post_mat.shader = preload("res://shaders/post.gdshader")
	post_mat.set_shader_parameter("src", world_vp.get_texture())
	post_mat.set_shader_parameter("src_lin", world_vp.get_texture())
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
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)
	get_viewport().size_changed.connect(_relayout)
	_relayout()


func _relayout() -> void:
	var screen := Vector2i(get_viewport().get_visible_rect().size)
	res = compute(screen, _quality)
	if res_scale > 0.0:
		res = Vector2i(maxi(1, roundi(screen.x * res_scale)), maxi(1, roundi(screen.y * res_scale)))
	view_scale = float(screen.y) / maxi(1, res.y)
	# smooth edges on high quality
	world_vp.msaa_3d = Viewport.MSAA_2X if _quality >= 2 else Viewport.MSAA_DISABLED
	ui_k = maxi(1, res.y / 360)
	post_mat.set_shader_parameter("res_k", float(res.y) / 336.0)
	world_vp.size = res
	post_vp.size = res
	post_rect.size = Vector2(res)
	display.size = Vector2(screen)
	display.position = Vector2.ZERO


## Graphics quality -> render resolution (0 low, 1 medium, 2 high: full).
func set_quality(q: int) -> void:
	q = clampi(q, 0, 2)
	if q != _quality:
		_quality = q
		_relayout()


## The free camera's 3D resolution (0: back to the graphics quality's).
func set_res_scale(k: float) -> void:
	if k != res_scale:
		res_scale = k
		_relayout()


func set_post(param: String, value: Variant) -> void:
	post_mat.set_shader_parameter(param, value)
