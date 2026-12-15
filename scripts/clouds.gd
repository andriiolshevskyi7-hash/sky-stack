class_name Clouds
extends Node3D
## Clouds you can fly through.
##  A full-screen ray-marched cumulus
##  layer (shaders/cloud_vol.gdshader) shaped by the shared coverage field
##  (Gfx.cloud_img / cloud_tex, drifting with DayNight.cloud_offset) - the
##  same field that casts the cloud shadows, so clouds and shadows move
##  together. Lit by the physical sun (pink at dusk), dark bases, silver
##  lining; inside one -> white-out.
## density() is the CPU twin of the shader's shape (no erosion detail): it
## drives the white-out fog, hides planes inside clouds from missiles and
## lock-on, and tells bots where to hide.

## Size of one tile of the coverage field (world units; GPU uses the same).
const FIELD := 4200.0
## The layer's threshold sits this far below `cover` (~35 % of the sky at
## 0.45 clouds).
const VOL_OFFSET := 0.13

var focus := Vector3.ZERO
var daynight: DayNight
## coverage threshold on the cloud noise (lower = more clouds), set from settings
var cover := 0.62
var fog := 0.0
var _cov: Image
## cloud layer: base altitude and full thickness (cumulus tops)
var base := 650.0
var thick := 500.0
var vol: MeshInstance3D
var vol_mat: ShaderMaterial
## weather (G7): heavier, darker clouds; lightning flash inside them
var darkness := 0.0
var flash := 0.0

## Back-compat for code that asked for the classic layer height.
var BASE_Y: float:
	get:
		return base


func _ready() -> void:
	_cov = Gfx.cloud_cov_img
	# the volumetric pass: a full-screen quad drawn after the world
	vol = MeshInstance3D.new()
	vol.name = "VolumetricClouds"
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	vol.mesh = q
	vol_mat = ShaderMaterial.new()
	vol_mat.shader = preload("res://shaders/cloud_vol.gdshader")
	vol_mat.set_shader_parameter("detail_tex", Gfx.cloud_detail_tex)
	vol_mat.set_shader_parameter("noise3d", Gfx.cloud_noise3d)
	vol_mat.render_priority = 10
	vol.material_override = vol_mat
	vol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vol.extra_cull_margin = 16384.0
	vol.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
	add_child(vol)
	set_quality(2)


## Graphics quality: ray-march steps 8 / 12 / 20.
func set_quality(q: int) -> void:
	vol_mat.set_shader_parameter("steps", [8, 12, 20][clampi(q, 0, 2)])


## Cloud layer for the current map (base altitude, thickness).
func set_layer(p_base: float, p_thick: float) -> void:
	base = p_base
	thick = p_thick
	RenderingServer.global_shader_parameter_set("cloud_base", base)
	RenderingServer.global_shader_parameter_set("cloud_thick", thick)
	vol_mat.set_shader_parameter("thick", thick)


func _sample(img: Image, x: float, z: float, off: Vector2) -> float:
	if img == null:
		return 0.0
	# bilinear like the GPU's linear filter on the repeating texture
	var u := fposmod((x + off.x) / FIELD, 1.0) * 128.0 - 0.5
	var v := fposmod((z + off.y) / FIELD, 1.0) * 128.0 - 0.5
	var x0 := int(floor(u))
	var y0 := int(floor(v))
	var fx := u - x0
	var fy := v - y0
	var a := img.get_pixel(posmod(x0, 128), posmod(y0, 128)).r
	var b := img.get_pixel(posmod(x0 + 1, 128), posmod(y0, 128)).r
	var c := img.get_pixel(posmod(x0, 128), posmod(y0 + 1, 128)).r
	var d := img.get_pixel(posmod(x0 + 1, 128), posmod(y0 + 1, 128)).r
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _smooth(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Cloud density 0..1 at a world point (the shader's shape without the
## erosion detail).
func density(pos: Vector3) -> float:
	if pos.y < base or pos.y > base + thick:
		return 0.0
	var off := daynight.cloud_offset if daynight != null else Vector2.ZERO
	var vt := cover - VOL_OFFSET
	var a := _smooth(vt, vt + 0.2, _sample(_cov, pos.x, pos.z, off))
	if a <= 0.001:
		return 0.0
	var top := thick * (0.25 + 0.75 * sqrt(a))
	var h := (pos.y - base) / top
	if h < 0.0 or h > 1.0:
		return 0.0
	var prof := _smooth(0.0, 0.05, h) * sqrt(maxf(1.0 - h * h, 0.0))
	var d := prof * (0.35 + 0.65 * a) * _smooth(0.0, 0.25 + 0.6 * h, a) - 0.5 * 0.45
	return clampf(d * 3.0, 0.0, 1.0)


## A good hiding altitude / spot near p: the densest of a few samples in the
## middle of the layer (bots fly there to break a lock).
func hide_spot(p: Vector3) -> Vector3:
	var best := Vector3(p.x, base + thick * 0.3, p.z)
	var bd := density(best)
	for k in 8:
		var a := k * TAU / 8.0
		var c := Vector3(p.x + cos(a) * 700.0, base + thick * 0.3, p.z + sin(a) * 700.0)
		var dd := density(c)
		if dd > bd:
			bd = dd
			best = c
	return best


func _process(delta: float) -> void:
	vol_mat.set_shader_parameter("dark", darkness)
	vol_mat.set_shader_parameter("flash", flash)
	vol_mat.set_shader_parameter("density_k", 1.0 + darkness * 0.6)


## Is a point inside a cloud? (clouds block missile lock-on and seekers)
func inside(pos: Vector3) -> bool:
	return density(pos) > 0.3


## White-out amount for the camera / jet at pos (0..1).
func fog_at(pos: Vector3, delta: float) -> float:
	var want := clampf(density(pos) * 1.4, 0.0, 0.85)
	fog = move_toward(fog, want, delta * (2.5 if want > fog else 1.5))
	return fog
