extends Node3D
## Cold Harbour, MAP_SPEC 3. Local Y zero is the liman's waterline.
const ORIGIN := Vector3(-10240, 60, 5120)
const KIT := preload("res://shaders/airfield_kit.gdshader")
const IRON := Color(0.23, 0.24, 0.32)
const STONE := Color(0.45, 0.45, 0.54)
const SNOW := Color(0.86, 0.88, 0.98)
const BRICK := Color(0.52, 0.36, 0.32)
const GOLD := Color(1, 0.79, 0.42)
const DECK := 16.0
var k := AirfieldKit.new()
var materials := {}
var route := Curve3D.new()
var boats: Array[MeshInstance3D] = []
var wash := ImmediateMesh.new()
var travelled := 0.0
const SPACING := 162.0
const SPEED := 9.0

# Deck footprints used for ground clearance and open-water queries.
static func on_deck(x: float, z: float) -> bool:
	x -= ORIGIN.x
	z -= ORIGIN.z
	if x >= 445.0 and x <= 897.0:
		return z >= -470.0 and z <= 340.0
	if x < 128.0 or x > 445.0:
		return false
	return absf(z+425.0) <= 28.0 or (x >= 289.0 and absf(z-218.0) <= 28.0) or (x >= 363.0 and absf(z-310.0) <= 28.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position = ORIGIN
	_quay()
	_lighthouse()
	_breakwater()
	for z in [-300, -98]:
		_crane(Vector3(471, DECK, z))
	_industry()
	_village()
	_ship(Vector3(400, 0, 29), 1.0, 0.0)
	_ship(Vector3(-167, 0, -692), 1.16, 1.1)
	_yard()
	_traffic()
	_harbour_air()
	_add_mesh(k.commit(), "harbour", Vector3.ZERO, 0, 5400)
	k = null

func _add_mesh(mesh: Mesh, kind: String, at: Vector3, yaw: float, limit: float, factor := 1.0) -> MeshInstance3D:
	if not materials.has(kind):
		var mat := AirfieldKit.material(kind, KIT).duplicate() as ShaderMaterial
		mat.set_shader_parameter("port_lights", true)
		materials[kind] = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = materials[kind]
	instance.position = at
	instance.rotation.y = yaw
	instance.scale = Vector3.ONE * factor
	instance.visibility_range_end = limit
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _model(kind: String, x: float, z: float, yaw := -PI/2) -> void:
	_add_mesh(AirfieldKit.mesh(kind, 1), kind, Vector3(x, DECK, z), yaw, 3600)

func _slab(p: Vector3, half: Vector3, colour := STONE) -> void:
	k.box(p, half, colour, k.PLAIN, 0, SNOW, k.ROOF)

func _pier(x: float, z: float, length: float) -> void:
	_slab(Vector3(x + length/2, 9, z), Vector3(length/2, 3.5, 28))
	for side in [-1, 1]:
		for i in range(0, int(length), 14):
			var p := Vector3(x+i, -3, z+side*27)
			k.cyl(p, 2.2, 21, 6, IRON, k.PLAIN, SNOW)
			if i % 56 == 0:
				_lamp(p + Vector3(0, 19, -side*4), 12)
	for i in range(15, int(length)-10, 28):
		k.crates(Vector3(x+i, DECK, z+12), 5)

func _lamp(p: Vector3, h: float) -> void:
	k.cyl(p, 0.65, h, 5, IRON)
	k.box(p+Vector3.UP*h, Vector3(1.7, 1.4, 1.7), GOLD, k.LAMP)
	k.box(p+Vector3.UP*(h+2.8), Vector3(2, 0.4, 2), IRON)

func _quay() -> void:
	_slab(Vector3(671, -7, -65), Vector3(226, 11.5, 405))
	_pier(128, -425, 317)
	_pier(289, 218, 156)
	_pier(363, 310, 82)
	for z in range(-463, 340, 12):
		k.box(Vector3(444, -2, z), Vector3(2, 10, 2), IRON)
		if (z+463)%60 == 0:
			_lamp(Vector3(450, DECK, z), 18)
			k.crates(Vector3(490, DECK, z), 6)
	# Timber fenders and snow-dusted road with twin wheel tracks.
	for y in [3,11]:
		k.box(Vector3(442,y,-65),Vector3(1,1.3,404),IRON)
	k.box(Vector3(518,16,-65),Vector3(16,0.12,404),STONE,k.PLANK)
	for x in [504, 510, 524, 530, 674, 680]:
		k.box(Vector3(x, DECK, -60), Vector3(0.5, 0.22, 399), IRON)
	for z in [-375, -185, 71, 240]:
		_model("truck", 518, z, 0)
	for z in [-235, 103, 284]:
		_model("truck", 635, z, PI)
	for z in [-360, -30, 172]:
		var p := Vector3(534, DECK, z)
		for s in [-1, 1]:
			k.beam(p+Vector3(0,0,s*6), p+Vector3(0,51,s*2), 1, IRON)
			for j in 4:
				k.beam(p+Vector3(0,j*12,s*(6-j)), p+Vector3(0,j*12+12,-s*(5-j)), 0.6, IRON)
			k.box(p+Vector3(-2,51,4*s),Vector3(2,2,3),GOLD,k.LAMP)

func _lighthouse() -> void:
	var p := Vector3(124, 0, -425)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3458
	for i in 34:
		var r := rng.randf_range(24, 54)
		var a := TAU*i/34
		k.cyl(p+Vector3(r*cos(a),-5,r*sin(a)), rng.randf_range(8,16), 31-r*0.32, 6, STONE.darkened(rng.randf()*0.32), k.PLAIN, SNOW)
	k.cyl(p, 36, 17, 12, STONE, k.PLAIN, SNOW)
	for i in 5:
		k.cyl(p+Vector3.UP*(17+i*8), 13-i, 8, 10, SNOW)
		k.box(p+Vector3(0,20+i*8,13-i),Vector3(1,1.8,0.5),IRON)
	k.cyl(p+Vector3.UP*57, 14, 3, 12, IRON)
	k.cyl(p+Vector3.UP*60, 8, 10, 10, GOLD, k.LAMP)
	for i in 8:
		k.cyl(p+Vector3(8*cos(i*PI/4),60,8*sin(i*PI/4)),0.65,10,4,IRON)
	k.cyl(p+Vector3.UP*70, 10, 2, 10, IRON, k.PLAIN, IRON, k.PLAIN, 7)
	k.cyl(p+Vector3.UP*76, 0.7, 7, 5, IRON)

# Granite riprap wraps the exposed southern edge of the quay.
func _breakwater() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5834
	for i in 78:
		var x := rng.randf_range(418, 624)
		var z := rng.randf_range(350, 409)
		var rise := 22.0 - (z-350.0)*0.27 + rng.randf_range(-4, 5)
		var r := rng.randf_range(10, 23)
		k.cyl(Vector3(x,-6,z), r, rise+6, 6, STONE.darkened(rng.randf()*0.43), k.PLAIN, SNOW, k.ROOF, 3)


func _crane(p: Vector3) -> void:
	for a in [-1,1]:
		for b in [-1,1]:
			k.beam(p+Vector3(a*16,0,b*16),p+Vector3(a*8,45,b*8),2.3,IRON)
			k.beam(p+Vector3(a*14,9,b*14),p+Vector3(-a*10,34,b*10),1,IRON)
	k.box(p+Vector3.UP*42,Vector3(17,3,15),IRON)
	_slab(p+Vector3(6,48,0),Vector3(14,7,10),BRICK)
	k.box(p+Vector3(3,55,10),Vector3(9,2,0.5),GOLD,k.GLASS)
	var tip := p+Vector3(-79,106,-14)
	for side in [-1,1]:
		var foot := p+Vector3(-10,49,side*7)
		var head := tip+Vector3(0,0,side*2)
		k.beam(foot, head, 1.5, IRON)
		k.beam(foot+Vector3.UP*13,head,1.3,IRON)
		k.beam(p+Vector3(19,61,side*7),head,0.55,IRON)
		for j in 8:
			k.beam(foot.lerp(head,j/8.0), (foot+Vector3.UP*13).lerp(head,(j+1)/8.0),0.8,IRON)
	k.beam(tip,tip-Vector3.UP*58,0.6,IRON)
	k.box(tip-Vector3.UP*68,Vector3(6,5,6),k.WOOD,k.CRATE)

func _industry() -> void:
	for z in [-288,-149,-10]:
		_model("hangar_l", 594, z)
	_model("garage", 585, 111)
	_model("barracks", 592, 259)
	for z in [10,110,210]:
		_model("tanks", 755, z)
	for x in [721,825]:
		_slab(Vector3(x,16,-246),Vector3(43,22,121),BRICK)
		for i in range(-5,6):
			for y in [25,43]:
				k.box(Vector3(x-43,y,-246+i*20),Vector3(0.6,4,4),GOLD,k.GLASS if i%3 else k.PLAIN)
		for i in range(-3,4):
			k.box(Vector3(x+i*12,32,-125),Vector3(3,5,1),GOLD,k.GLASS)
		k.cyl(Vector3(x,60,-257),11,98,10,BRICK)
		for y in [83,110,144,155]:
			k.cyl(Vector3(x,y,-257),12,2,10,IRON)
		k.cyl(Vector3(x,158,-257),8,0.5,10,IRON)
	for z in [-90,39,170]:
		k.beam(Vector3(697,16,z), Vector3(697,46,z), 2, IRON)
	k.beam(Vector3(697,46,-141),Vector3(697,46,233),2.6,IRON)

func _ship(p: Vector3, scale_factor: float, yaw: float) -> void:
	var hull := AirfieldKit.new()
	var prev := 0.0
	for j in range(-10,11):
		var width := minf(18, (11-abs(j))*4.0)
		if j > -10:
			var z := float(j*10)
			for s in [-1,1]:
				var a := Vector3(prev*s,17,z-10)
				var b := Vector3(width*s,17,z)
				hull.quad(a,b,Vector3(width*s*0.8,-4,z),Vector3(prev*s*0.8,-4,z-10),STONE,k.PLAIN)
				hull.quad(a,b,Vector3(0,17,z),Vector3(0,17,z-10),IRON,k.ROOF)
				if width == 18:
					hull.box(Vector3(width*s,11,z-4),Vector3(0.6,1,1),IRON)
		prev = width
	for s in [-1,1]:
		hull.beam(Vector3(18*s,17,-60),Vector3(18*s,17,60),0.7,IRON)
		hull.beam(Vector3(16*s,3,-60),Vector3(16*s,3,60),1.3,BRICK)
		for j in range(-58,59,12):
			hull.box(Vector3(s*17.9,14,j), Vector3(0.6,1.8,1.25), IRON)
		for j in range(-60,61,10):
			hull.cyl(Vector3(18*s,17,j),0.45,3,4,IRON)
		hull.beam(Vector3(18*s,20,-60),Vector3(18*s,20,60),0.4,IRON)
		hull.box(Vector3(0,0,100*s),Vector3(4,8.5,1),STONE)
		hull.cyl(Vector3(0,17,60*s),0.95,42,6,IRON)
		hull.beam(Vector3(0,59,60*s),Vector3(0,18,98*s),0.38,IRON)
		hull.box(Vector3(0,17,55*s),Vector3(12,2,14),BRICK)
	for i in 3:
		hull.box(Vector3(0,17+i*7,-19),Vector3(14-i,3.5,17-i),STONE,k.PLAIN,0,SNOW)
		for j in range(-3,4):
			hull.box(Vector3(-14+i,20+i*7,-19+j*4),Vector3(0.6,1,1),GOLD,k.GLASS)
	for i in range(-2,3):
		hull.box(Vector3(i*4,34,-3), Vector3(1.2,1.2,0.6),GOLD,k.GLASS)
	for i in [-1,1]:
		hull.beam(Vector3(0,67,-19),Vector3(i*13,18,41),0.38,IRON)
		hull.cyl(Vector3(i*12,38,-24),0.6,6,5,IRON)
		hull.box(Vector3(i*12,44,-24),Vector3(1,1,1),GOLD,k.LAMP)
	hull.cyl(Vector3(0,17,15),6,29,8,BRICK)
	hull.cyl(Vector3(0,46,15),6,5,8,IRON)
	hull.cyl(Vector3(0,38,-19),1,31,5,IRON)
	hull.beam(Vector3(-10,57,-19),Vector3(10,57,-19),0.8,IRON)
	_add_mesh(hull.commit(), "harbour", p, yaw, 5400, scale_factor)

func _yard() -> void:
	for z in [-388, -219, -158, -49, 16, 98, 156, 268]:
		for i in 3:
			var p := Vector3(458+i*13, DECK, z)
			k.crates(p, 6, 0.08*i)
			k.crates(p+Vector3(0,0,10), 4)
			k.barrel(p+Vector3(6,0,-2), 1.6, 4, 8)
	for x in [323,358,398]:
		k.crates(Vector3(x,DECK,211),6)
		_slab(Vector3(x,DECK,203),Vector3(7,4,4),k.WOOD)
	# Ribbed doors, roof vents and lit panes on the packing house.
	_slab(Vector3(566,DECK,206),Vector3(28,12,19),STONE)
	for i in range(-2,3):
		k.box(Vector3(566+i*10,26,225),Vector3(2.6,3,0.5),GOLD,k.GLASS)
		k.box(Vector3(566+i*10,40,206),Vector3(2,2,2),IRON)
	k.box(Vector3(537,16,206),Vector3(1,8,9),IRON,k.PLANK)
	for z in [-425,218,310]:
		var start := 140 if z < 0 else (299 if z == 218 else 376)
		for j in range(start,444,14):
			k.cyl(Vector3(j,DECK,z+23),1.2,2.4,6,IRON)
			k.cyl(Vector3(j,DECK+2.4,z+23),1.9,0.8,6,IRON)


# One draw for drifting smoke and the haloes around the dock lamps.
func _harbour_air() -> void:
	var positions: Array[Vector3] = [Vector3(124,65,-425)]
	var data: Array[Color] = [Color(54,0,0)]
	for z in [-360,-30,172]:
		positions.append(Vector3(529,69,z))
		data.append(Color(46,0,0))
	for z in range(-463,340,60):
		positions.append(Vector3(448,36,z))
		data.append(Color(23,0,0))
	for x in [721,825]:
		for i in 16:
			positions.append(Vector3(x,154,-257))
			data.append(Color(75,i/16.0,1))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = positions.size()
	for i in positions.size():
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
		batch.set_instance_custom_data(i, data[i])
	var air := MultiMeshInstance3D.new()
	air.multimesh = batch
	air.custom_aabb = AABB(Vector3(50,0,-550),Vector3(880,340,980))
	air.visibility_range_end = 3700
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/harbour_air.gdshader")
	air.material_override = mat
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(air)


func _traffic() -> void:
	# A closed lighter route inside the breakwater. Sample by arc length
	# so the vessels keep their spacing and speed through both turns.
	var points := [Vector3(-101,0,163), Vector3(-61,0,-83), Vector3(-15,0,-265),
		Vector3(96,0,-306), Vector3(225,0,-165), Vector3(205,0,154), Vector3(8,0,290)]
	for i in range(points.size()+1):
		var tangent: Vector3 = (points[(i+1)%points.size()] - points[i-1]) / 6.0
		route.add_point(points[i%points.size()], -tangent, tangent)
	var boat := AirfieldKit.new()
	boat.box(Vector3(0,-2,0), Vector3(11,4,32),IRON)
	for s in [-1,1]:
		boat.box(Vector3(10*s,6,0),Vector3(1,2,32),STONE)
		boat.box(Vector3(0,6,31*s),Vector3(10,2,1),STONE)
		for j in range(-30,31,10):
			boat.cyl(Vector3(10*s,9,j),0.65,4,5,IRON)
		boat.beam(Vector3(10*s,13,-30),Vector3(10*s,13,30),0.45,IRON)
		boat.box(Vector3(9*s,13,-29),Vector3(1,1,1),GOLD,boat.LAMP)
	for j in 4:
		boat.crates(Vector3(0,6,j*10-23),6)
	boat.box(Vector3(0,6,22),Vector3(8,5,6),STONE,boat.PLAIN,0,SNOW)
	boat.box(Vector3(0,12,28),Vector3(6,1,0.5),GOLD,boat.GLASS)
	boat.cyl(Vector3(6,16,23),0.6,10,5,IRON)
	var mesh := boat.commit()
	for i in 3:
		boats.append(_add_mesh(mesh, "harbour", Vector3.ZERO, 0, 3400))
	var foam := MeshInstance3D.new()
	foam.mesh = wash
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/wake.gdshader")
	mat.set_shader_parameter("winter_foam", true)
	foam.material_override = mat
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam)
	_move_boats()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	travelled = fposmod(travelled + SPEED * delta, route.get_baked_length())
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_squared_to(global_position) < 4000.0 * 4000.0:
		_move_boats()


func _move_boats() -> void:
	var length := route.get_baked_length()
	wash.clear_surfaces()
	for i in boats.size():
		var d := travelled + i * SPACING + 40.0
		boats[i].transform = route.sample_baked_with_rotation(fposmod(d, length), true)
		wash.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in 17:
			var age := float(j)/16.0
			var pose := route.sample_baked_with_rotation(fposmod(d-29.0-j*9.0, length), true)
			for side in [-1,1]:
				wash.surface_set_color(Color(1,1,1,1.0-age*0.6))
				wash.surface_set_uv(Vector2(0.5+0.5*side,age))
				wash.surface_add_vertex(pose * Vector3(side*(12+age*18), 0.65, 0))
		wash.surface_end()


# Snowbound houses along the upper road, set into the hillside.
func _village() -> void:
	var world := get_parent() as MountainWorld
	for i in 18:
		var x := 941.0 + 80.0 * (i % 3) + sin(i*4.0)*17.0
		var z := -1220.0 + 113.0 * (i / 3) + 22.0*(i % 3)
		var y := world.height(position.x+x, position.z+z) - position.y
		var p := Vector3(x,y,z)
		_slab(p-Vector3.UP*18, Vector3(23,20,28), BRICK if i%3 else STONE)
		for side in [-1,1]:
			var a := p+Vector3(26*side,21,-31)
			var b := p+Vector3(0,35,-31)
			var depth := Vector3(0,0,62)
			k.quad(a,b,b+depth,a+depth,SNOW,k.ROOF)
			k.tri(a+depth,b+depth,p+Vector3(0,21,31),STONE,k.PLAIN)
			for j in [-1,0,1]:
				k.box(p+Vector3(23*side,10,j*15),Vector3(1,3,3),GOLD,k.GLASS)
		k.box(p+Vector3(12,26,6),Vector3(3,7,3),IRON)
		if i == 7:
			_slab(p+Vector3(0,0,37),Vector3(12,33,12),BRICK)
			k.cyl(p+Vector3(0,66,37),18,2,4,IRON,k.PLAIN,IRON,k.PLAIN,46)
			k.box(p+Vector3(-12,46,37),Vector3(1,6,3),GOLD,k.GLASS)
