extends Node3D
## Single-track section on the eastern edge of Cold Harbour's upper terrace.
## Coordinates below are local to the midpoint of the track.
const CENTRE := Vector3(1300, 188, -1160)
const HALF := 400.0
const SPACING := 44.0
const CARS := 6
const SPEED := 23.0
const PASS := 2.0 * (HALF + 125.0) + CARS * SPACING
const SLATE := Color("555366")
const IRON := Color("302f40")
const CREAM := Color("ebd5a5")
const SNOW := Color("dce1f2")
const PAINT := Color("a13d33")
var cars: Array[MeshInstance3D] = []
var phase := HALF + 155.0
var coach: ArrayMesh
var wagon: ArrayMesh
var freight := false


static func weight(x: float, z: float) -> float:
	var edge := maxf(absf(x-CENTRE.x)-50.0, absf(z-CENTRE.z)-540.0)
	return 1.0 - smoothstep(0.0, 92.0, edge)


static func elevation(z: float) -> float:
	return CENTRE.y + 83.0 * smoothstep(HALF+44.0, HALF+125.0, absf(z-CENTRE.z))


func _instance(mesh: Mesh, material: Material, limit: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = limit
	add_child(node)
	return node


func build(material: Material) -> void:
	var track := AirfieldKit.new()
	track.box(Vector3(0,-2,0), Vector3(12,1.5,500), SLATE, track.PLANK)
	for z in range(-500,501,5):
		track.box(Vector3(0,1,z), Vector3(7,0.35,0.85), IRON, track.PLANK)
	for side in [-1,1]:
		track.box(Vector3(side*4,1.7,0), Vector3(0.52,0.5,500), SLATE)
		_portal(track, side)
	_instance(track.commit(), material, 3600)
	coach = _vehicle(false, false)
	wagon = _vehicle(false, true)
	var engine := _vehicle(true, false)
	for i in CARS:
		cars.append(_instance(engine if i == 0 else coach, material, 2900))
	_place_train()


func _portal(kit: AirfieldKit, side: int) -> void:
	var mouth := Vector3(0,0,side*HALF)
	var depth := Vector3(0,0,side*54)
	# A stepped retaining wall and a stone crown across the arch.
	kit.box(mouth+Vector3.UP*26, Vector3(22,4,4), SLATE)
	kit.box(mouth+Vector3.UP*34, Vector3(24,1,5), IRON)
	kit.box(mouth+Vector3.UP*36, Vector3(24,0.6,5), SNOW)
	for sign_x in [-1,1]:
		for j in 3:
			var block := mouth + Vector3(sign_x*(16+8*j),-3,side*(3+j*4))
			kit.box(block, Vector3(4,17-j*3,6), SLATE)
			kit.box(block+Vector3.UP*(34-j*6), Vector3(4.5,0.7,6.5), SNOW)
		var foot := mouth + Vector3(sign_x*16,-3,0)
		kit.box(foot+depth, Vector3(5,9,54), SLATE)
		kit.box(foot, Vector3(5.5,10,3), IRON)
		kit.box(foot+Vector3.UP*15, Vector3(6,1,4), CREAM)
		kit.box(foot+Vector3(0,12,-side*3), Vector3(1,1,1), CREAM, kit.LAMP)
	# Extrude the stone arch into the hillside, leaving a clear bore.
	var spring := mouth + Vector3.UP*15
	for j in 12:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, PI*j/12.0)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, PI*(j+1)/12.0)
		var inner := spring+a*11
		var outer := spring+a*21
		kit.quad(inner, spring+b*11, spring+b*21, outer, SLATE if j%2 else IRON, kit.PLAIN)
		kit.quad(inner, spring+b*11, spring+b*11+depth*2, inner+depth*2, IRON, kit.PLAIN)
		kit.quad(outer, spring+b*21, spring+b*21+depth*2, outer+depth*2, SNOW, kit.ROOF)


func _vehicle(engine: bool, cargo: bool) -> ArrayMesh:
	var kit := AirfieldKit.new()
	kit.box(Vector3(0,4.7,0), Vector3(6,1,21), IRON)
	for side in [-1,1]:
		kit.box(Vector3(0,2.7,side*13), Vector3(5,1.2,5), IRON)
		kit.box(Vector3(0,5,side*21), Vector3(1.5,0.6,1), IRON)
	var paint := PAINT if engine else Color("28616a")
	if cargo:
		kit.box(Vector3(0,6.7,0), Vector3(6,4.4,20), Color("8c5545"), kit.PLANK)
		for z in range(-18,19,6):
			kit.box(Vector3(0,6.7,z), Vector3(6.3,4.6,0.5), IRON)
	else:
		kit.box(Vector3(0,6.7,0), Vector3(6,4.6,20), paint)
		kit.box(Vector3(0,10,0), Vector3(6.1,0.45,20.1), CREAM)
		for side in [-1,1]:
			for j in 8:
				var glass := not engine or j < 2
				kit.box(Vector3(side*6,11.6,-17+j*4.8), Vector3(0.2,1.55,1.6), IRON, kit.GLASS if glass else kit.PLAIN)
		if engine:
			kit.box(Vector3(0,12,-20), Vector3(5,1.5,0.3), IRON, kit.GLASS)
			kit.box(Vector3(0,8,-20), Vector3(1,1,0.5), CREAM, kit.LAMP)
			kit.box(Vector3(0,16,5), Vector3(4,1,9), IRON)
	kit.box(Vector3(0,15.9,0), Vector3(6.4,0.45,20.4), SNOW)
	return kit.commit()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	phase = fposmod(phase + SPEED * delta, PASS * 2.0)
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(global_position) < 3600.0 * 3600.0:
		_place_train()


func _place_train() -> void:
	var swap := freight != (phase >= PASS)
	freight = phase >= PASS
	var lead := fposmod(phase, PASS) - HALF - 125.0
	for i in cars.size():
		var car := cars[i]
		if swap and i > 0:
			car.mesh = wagon if freight else coach
		var z := (lead - i*SPACING) * (-1.0 if freight else 1.0)
		car.visible = absf(z) < HALF + 104.0
		car.position.z = z
		car.rotation.y = 0.0 if freight else PI
