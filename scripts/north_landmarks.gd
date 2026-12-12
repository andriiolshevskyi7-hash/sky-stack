extends Node3D
## Valdmark's two northern sites, in local metres (tools/gen_valdmark.py).
const KEEP := Vector3(-6400, 0, -24320)
const PASS := Vector3(7680, 0, -18560)
const KIT := preload("res://shaders/airfield_kit.gdshader")
const STONE := Color(0.39, 0.41, 0.52)
const SHADE := Color(0.18, 0.19, 0.27)
const ROAD := Color(0.34, 0.34, 0.39)
const SNOW := Color(0.87, 0.9, 0.99)
const LAMP := Color(1.0, 0.75, 0.36)
var convoy: MultiMesh
var travel := 0.0
var masonry: ShaderMaterial

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	masonry = ShaderMaterial.new()
	masonry.shader = preload("res://shaders/north_masonry.gdshader")
	get_parent().set_detail_params(masonry)
	_fortress()
	_viaduct()

func _place(mesh: Mesh, mat: Material, at: Vector3, limit: float, yaw := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = yaw
	mi.visibility_range_end = limit
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _tower(k: AirfieldKit, x: float, base: float, z: float, h: float, radius: float) -> void:
	var p := Vector3(x, base, z)
	k.box(p, Vector3(radius, h/2, radius), STONE)
	p.y += h
	k.box(p, Vector3(radius+4, 4, radius+4), SHADE, k.PLAIN, 0, SNOW, k.ROOF)
	for i in range(-2, 3):
		for sign_x in [-1, 1]:
			var edge := float(sign_x)*radius
			k.box(p+Vector3(i*radius*0.5, 8, edge), Vector3(4, 4, 4), STONE, k.PLAIN, 0, SNOW, k.ROOF)
			k.box(p+Vector3(edge, 8, i*radius*0.5), Vector3(4, 4, 4), STONE, k.PLAIN, 0, SNOW, k.ROOF)
		for y in [-18, -39]:
			k.box(p+Vector3(i*radius*0.37, y, radius), Vector3(2, 4, 1), LAMP, k.GLASS if (i+y)%3 else k.PLAIN)

func _fortress() -> void:
	var k := AirfieldKit.new()
	# Runway and apron on the 420 m bench.
	k.box(Vector3(0, 412, 70), Vector3(152, 5, 370), ROAD, 0.74)
	for side in [-1, 1]:
		k.box(Vector3(side*63, 422, 70), Vector3(1, 0.25, 368), SNOW)
		for i in range(-6, 9):
			k.box(Vector3(side*68, 422, i*48), Vector3(2, 1, 2), LAMP, k.LAMP)
	for x in [-143, 143]:
		for z in range(-258, 440, 62):
			k.box(Vector3(x,422,z), Vector3(1.7,1.3,1.7), LAMP, k.LAMP)
	for i in range(-5, 9):
		k.box(Vector3(0, 422, i*50), Vector3(1, 0.25, 13), SNOW)
	for i in range(-3, 4):
		k.box(Vector3(i*13, 422, 408), Vector3(4, 0.3, 18), SNOW)
	# Parked silhouettes on the apron, batched with the runway.
	for z in [-115, -32, 52, 137, 222]:
		var origin := Vector3(101,422,z)
		k.box(origin+Vector3(0,4,0), Vector3(17,2,2), SHADE)
		k.box(origin+Vector3(-3,6,0), Vector3(4,2,1.7), STONE)
		k.box(origin+Vector3(12,5,0), Vector3(4,1,7), SHADE)
		k.box(origin+Vector3(14,6,0), Vector3(2,3,1), SHADE)
		for side in [-1,1]:
			k.box(origin+Vector3(-5,0,side*3),Vector3(1,2.5,1),SHADE)
			k.quad(origin+Vector3(-10,5,0),origin+Vector3(-6,5,19*side),
				origin+Vector3(-1,5,19*side),origin+Vector3(2,5,0),STONE,k.PLAIN)
	# Upper curtain wall, buttresses and square keeps.
	k.box(Vector3(30, 505, -418), Vector3(271, 74, 24), STONE, k.PLAIN, 0, SNOW, k.ROOF)
	for i in range(-7, 10):
		k.box(Vector3(i*32, 513, -392), Vector3(5, 72, 8), STONE, k.PLAIN, 0, SNOW, k.ROOF)
		k.box(Vector3(i*32+12, 622, -393), Vector3(2, 4, 1), LAMP, k.GLASS)
	for x in [-196, -58, 96, 263]:
		_tower(k, x, 496, -409, 190 if x == 96 else 166, 33)
	k.box(Vector3(62, 580, -520), Vector3(112, 52, 65), STONE, k.PLAIN, 0, SNOW, k.ROOF)
	_tower(k, 24, 570, -495, 165, 49)
	k.beam(Vector3(24, 740, -495), Vector3(24, 797, -495), 1.8, SHADE)
	k.box(Vector3(44, 774, -495), Vector3(20, 11, 1), Color(0.76, 0.17, 0.15))
	for i in 9:
		var x := float(i*32-91)
		k.box(Vector3(x,584,-389),Vector3(5,12,8),SHADE)
		k.box(Vector3(x,607,-384),Vector3(3,1,4),LAMP,k.LAMP)
	# Recessed arched portal on the lower gallery.
	k.box(Vector3(0, 420, -317), Vector3(87, 55, 24), STONE, k.PLAIN, 0, SNOW, k.ROOF)
	k.box(Vector3(0, 422, -292), Vector3(53, 18, 2), Color(0.05, 0.05, 0.09))
	for side in [-1,1]:
		k.box(Vector3(61*side,422,-287),Vector3(7,19,7),SHADE)
		k.box(Vector3(58*side,447,-279),Vector3(2,2,2),LAMP,k.LAMP)
		k.box(Vector3(50*side,421,-263),Vector3(5,1,16),SHADE)
	var center := Vector3(0, 458, -289)
	for i in 16:
		var a := center + Vector3(cos(i*PI/16), sin(i*PI/16), 0)*53
		var b := center + Vector3(cos((i+1)*PI/16), sin((i+1)*PI/16), 0)*53
		k.tri(center, a, b, Color(0.05, 0.05, 0.09), k.PLAIN)
		k.beam(a,b,5,STONE.lightened(0.16))
		if i%3 == 1:
			k.box(a.lerp(center,0.17)+Vector3.BACK*2, Vector3(2,1,1), LAMP, k.LAMP)
	# Retaining wall and quay overlooking the fjord.
	for i in range(-4, 5):
		var z := float(i)*90
		var x := -246.0 + 0.16*z + 42*sin(z/194) + 18*sin(z/57)
		k.box(Vector3(x,205,z),Vector3(19,114,48),STONE,k.PLAIN,0,SNOW,k.ROOF)
		k.box(Vector3(x-20,195,z),Vector3(9,123.5,12),SHADE,k.PLAIN,0,SNOW,k.ROOF)
		k.box(Vector3(x-24,431,z),Vector3(3,3,3),LAMP,k.LAMP)
		if i%3 == 0:
			_tower(k,x,393,z,85,23)
	# A stepped gallery along the east ridge.
	for i in range(-4, 5):
		var z := float(i*86)
		var x := 399.0 - 38*sin(z/110)
		k.box(Vector3(x,560,z),Vector3(21,51,48),STONE,k.PLAIN,0,SNOW,k.ROOF)
		if i%3 == 0:
			_tower(k,x,579,z,113,28)
	for i in 3:
		_place(AirfieldKit.mesh("hangar_l",1), AirfieldKit.material("hangar_l",KIT), KEEP+Vector3(184,420,-180+i*160), 4600, -PI/2)
	_place(k.commit(), masonry, KEEP, 7800)

# Must match the centreline and grade in north_landmarks().
static func road(z: float) -> Vector3:
	return Vector3(295*sin(z/244)+80*sin(z/490), 872-0.102*z, z)

static func lateral(z: float) -> Vector3:
	return Vector3.UP.cross(road(z+1)-road(z-1)).normalized()

func _viaduct() -> void:
	var k := AirfieldKit.new()
	for i in range(-80,80):
		var z := float(i)*24
		var a := road(z)
		var b := road(z+24)
		var u := lateral(z)*22
		var v := lateral(z+24)*22
		k.quad(a-u,a+u,b+v,b-v,ROAD,0.74)
		k.quad(a-u-Vector3.UP*11,a+u-Vector3.UP*11,b+v-Vector3.UP*11,b-v-Vector3.UP*11,SHADE,k.PLAIN)
		for side in [-1.0,1.0]:
			var p := a+u*float(side)
			var q := b+v*float(side)
			k.quad(p,q,q-Vector3.UP*11,p-Vector3.UP*11,STONE,k.PLAIN)
			k.beam(p+Vector3.UP,q+Vector3.UP,1.5,SNOW)
			k.beam(p+Vector3.UP*4,q+Vector3.UP*4,0.64,SHADE)
			k.box(p,Vector3(0.9,2,0.9),STONE)
			if i%3 == 0:
				k.box(p+Vector3.UP*4,Vector3(1.4,1,1.4),LAMP,k.LAMP)
		if i%4 == 0:
			k.box(a-Vector3.UP*320, Vector3(15,159,10),STONE,k.PLAIN,atan2(-u.z,u.x))
			for j in 6:
				var p := road(z+j*16)-Vector3.UP*(57-49*sin(j*PI/6))
				var q := road(z+(j+1)*16)-Vector3.UP*(57-49*sin((j+1)*PI/6))
				for side in [-1.0,1.0]:
					k.beam(p+lateral(z+j*16)*float(side)*13,q+lateral(z+(j+1)*16)*float(side)*13,5,STONE)
	_place(k.commit(),masonry,PASS,5700)
	var mi := MultiMeshInstance3D.new()
	convoy = MultiMesh.new()
	convoy.transform_format = MultiMesh.TRANSFORM_3D
	convoy.mesh = AirfieldKit.mesh("truck",1)
	convoy.instance_count = 18
	mi.multimesh = convoy
	mi.material_override = AirfieldKit.material("truck",KIT)
	mi.position = PASS
	mi.visibility_range_end = 3700
	add_child(mi)
	_move_trucks()

func _move_trucks() -> void:
	for i in convoy.instance_count:
		var z := fposmod(travel + 2700 - (i/6)*1190 - (i%6)*52, 3740) - 1870
		var forward := (road(z+1)-road(z-1)).normalized()
		var right := lateral(z)
		convoy.set_instance_transform(i,Transform3D(Basis(right,forward.cross(right),forward),road(z)+right*7))

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not is_visible_in_tree() or cam == null or cam.global_position.distance_squared_to(PASS) > 6000.0*6000.0:
		return
	travel = fposmod(travel+delta*13,3740)
	_move_trucks()
