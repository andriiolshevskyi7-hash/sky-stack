extends Node3D
## Cold Harbour, MAP_SPEC 3. Local Y zero is the liman's waterline.
const ORIGIN := Vector3(-10240, 60, 5120)
const KIT := preload("res://shaders/airfield_kit.gdshader")
const IRON := Color(0.23, 0.24, 0.32)
const STONE := Color(0.45, 0.45, 0.54)
const SNOW := Color(0.86, 0.88, 0.98)
const BRICK := Color(0.52, 0.36, 0.32)
const GOLD := Color(1, 0.79, 0.42)
const PACKED_SNOW := 0.84 # UV.x measures distance from the centre of the street
const GRANITE := 0.94 # AirfieldKit material channel, local to the harbour
const DECK := 16.0
# Local x, z, scale and heading, also used to locate the water reflections.
const BERTHS := [Vector4(397,54,1.16,0), Vector4(-108,-695,1.27,1.1)]

var k := AirfieldKit.new()
var materials := {}
var route := Curve3D.new()
var boats: Array[MeshInstance3D] = []
var wash := ImmediateMesh.new()
const Rail := preload("res://scripts/village_rail.gd")
var railway := Rail.new()
var street := Curve3D.new()
var shuttles: Array[MeshInstance3D] = []
var street_distance := 0.0
var chimneys: Array[Vector3] = []
var travelled := 0.0
var water_mist: MultiMeshInstance3D
var flock: MultiMeshInstance3D
var snowfall: MultiMeshInstance3D
var wake_elapsed := 0.0
var ambient_quality := -1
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
	_village_street()
	for berth: Vector4 in BERTHS:
		_ship(Vector3(berth.x,0,berth.y), berth.z, berth.w)
	_yard()
	_traffic()
	_harbour_air()
	_cascades()
	_winter_air()
	_add_mesh(k.commit(), "harbour", Vector3.ZERO, 0, 5400)
	add_child(railway)
	railway.position = Rail.CENTRE - Vector3.UP * ORIGIN.y
	railway.build(materials["harbour"])
	k = null

func _add_mesh(mesh: Mesh, kind: String, at: Vector3, yaw: float, limit: float, factor := 1.0) -> MeshInstance3D:
	if not materials.has(kind):
		var mat := AirfieldKit.material(kind, KIT).duplicate() as ShaderMaterial
		mat.set_shader_parameter("port_lights", true)
		mat.set_shader_parameter("port_cliff", (get_parent() as MountainWorld).tmat.get_shader_parameter("tex_cliff"))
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

# Timber facing shared by the long edges and the seaward end of each pier.
func _facing(start: Vector3, along: Vector3, outward: Vector3, length: float, end_face := false) -> void:
	var spans := roundi(length / 14.0)
	var step := along * (length / spans)
	var timber := k.WOOD.darkened(0.35)
	for y in [4, 12, 15]:
		var a: Vector3 = start + outward * 1.4 + Vector3.UP * y
		k.beam(a, a + along * length, 0.85, timber if y != 12 else IRON, k.PLANK)
	for i in spans + 1:
		var p := start + step * i
		if i < spans:
			var foot := p + outward * 0.6
			var rise := Vector3.UP * 11
			k.beam(foot + (rise if i % 2 else Vector3.ZERO),
				foot + step + (Vector3.ZERO if i % 2 else rise), 0.95, timber)
		# Corners already have a pile on the long side.
		if end_face and (i == 0 or i == spans):
			continue
		k.cyl(p - Vector3.UP * 3, 2.2, 21, 8, timber, k.PLANK, SNOW)
		for y in [2, 13]:
			k.cyl(p + Vector3.UP * y, 2.45, 1.5, 8, IRON)
		if i % 3 == 1:
			var pad := p + outward * 2.3
			k.box(pad + Vector3.UP, Vector3(1.5, 5, 1.5), IRON.darkened(0.4))
			k.box(pad + Vector3.UP * 10, Vector3(1.55, 0.5, 1.55), k.WOOD)

func _pier(x: float, z: float, length: float) -> void:
	_slab(Vector3(x + length/2, 9, z), Vector3(length/2, 3.5, 28))
	_facing(Vector3(x, 0, z-27), Vector3.BACK, Vector3.LEFT, 54, true)
	for side in [-1, 1]:
		var edge := Vector3(x, 0, z+side*27)
		_facing(edge, Vector3.RIGHT, Vector3.BACK * side, length)
		for i in range(0, int(length), 56):
			_lamp(edge + Vector3(i, DECK, -side*4), 12)
		# Tracks in the snow leave a clear lane between the freight stacks.
		k.box(Vector3(x+length/2, DECK, z+side*4), Vector3(length/2, 0.07, 0.8), STONE, k.PLANK)
	for i in range(15, int(length)-10, 28):
		var cargo := Vector3(x+i, DECK, z+12)
		k.crates(cargo, 5)
		if i % 56 == 15:
			k.barrel(cargo + Vector3(7,0,1), 1.7, 4, 8)
			k.barrel(cargo + Vector3(7,0,5), 1.7, 4, 8)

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

# Each broken slab has a leaning, narrower crown and a stepped snow lip.
func _granite(base: Vector3, radius: float, height: float, rng: RandomNumberGenerator) -> void:
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	var lean := Vector3(rng.randf_range(-0.4,0.4),0,rng.randf_range(-0.35,0.35))*radius
	var cap := base + Vector3.UP*height + lean
	var phase := rng.randf_range(0, TAU)
	for i in 6:
		var angle := phase + TAU*i/6.0
		var axis := Vector3(cos(angle),0,sin(angle))*radius*rng.randf_range(0.81,1.22)
		bottom.append(base + axis)
		top.append(cap + axis*rng.randf_range(0.48,0.82) - Vector3.UP*rng.randf_range(0.3,2.4))
	for i in 6:
		var a := top[i-1]
		var b := top[i]
		var stone := Color(0.37,0.39,0.52).darkened(rng.randf_range(0.0,0.38))
		k.tri(a,b,cap,SNOW,k.ROOF)
		var dip := minf(0.24, rng.randf_range(0.8,3.8)/height)
		var lip := a.lerp(bottom[i-1],dip)
		k.quad(bottom[i-1],bottom[i],b,lip,stone,GRANITE)
		k.tri(a,b,lip,SNOW,k.ROOF)


# Local x, elevation, sideways bend and half width. The upper stream
# emerges below the village and spills over two shelves into the liman.
const CASCADE := [
	Vector4(733,109,0,3), Vector4(708,108,5,8), Vector4(679,107,-3,10),
	Vector4(653,106,-7,14), Vector4(625,105,0,15), Vector4(613,101,2,16),
	Vector4(601,85,4,15), Vector4(588,48,5,19), Vector4(576,46,6,22),
	Vector4(566,42,7,17), Vector4(554,22,10,19), Vector4(546,2,12,24),
	Vector4(528,1.1,14,32), Vector4(503,0.7,19,21), Vector4(483,-1,22,3)]
const STREAMS := [Vector2(-1270,1.0), Vector2(-1440,0.57)]


func _cascades() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 781
	var water := ImmediateMesh.new()
	water.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var puffs: Array[Color] = []
	var origins: Array[Vector3] = []
	for stream: Vector2 in STREAMS:
		var distance := 0.0
		var previous := Vector3.ZERO
		var width := 0.0
		for i in CASCADE.size():
			var knot: Vector4 = CASCADE[i]
			var p := Vector3(knot.x,knot.y,stream.x+knot.z)
			var radius := knot.w * stream.y
			if i > 0:
				var length := previous.distance_to(p)
				var drop := clampf((previous.y-p.y)/length,0,1)
				var foam := 1.0 if i in [8,12] else 0.0
				# A recessed rock bed follows the same profile as the sheet.
				if i <= 11:
					var inset := Vector3(3,-1.5,0)
					for side in [-1,1]:
						var a: Vector3 = previous + inset + Vector3.BACK*width*side
						var b: Vector3 = p + inset + Vector3.BACK*radius*side
						k.quad(a,b,Vector3(b.x,-5,b.z),Vector3(a.x,-5,a.z),STONE,GRANITE)
					k.quad(previous+inset-Vector3.BACK*width,previous+inset+Vector3.BACK*width,
						p+inset+Vector3.BACK*radius,p+inset-Vector3.BACK*radius,STONE,GRANITE)
				for corner in [0,1,2,2,1,3]:
					var u := float(corner%2)
					var next: bool = corner >= 2
					var cross_section := radius if next else width
					var outflow := clampf((float(i if next else i-1)-11.0)/2.0,0,1)
					water.surface_set_color(Color(drop,foam,outflow))
					water.surface_set_uv(Vector2(u,distance+length if next else distance))
					water.surface_add_vertex((p if next else previous)+Vector3.BACK*(2*u-1)*cross_section)
				distance += length
			if i in [7,11]:
				for j in 12:
					origins.append(p + Vector3(-4,3,rng.randf_range(-radius,radius)))
					puffs.append(Color(j/12.0,43.0*stream.y,0))
			previous = p
			width = radius
		# Granite under the stream bed and flanking, irregular snow caps.
		for i in range(1,11):
			var q: Vector4 = CASCADE[i]
			var r := q.w * stream.y
			for side in [-1,1]:
				var foot := Vector3(q.x,-7,stream.x+q.z+side*(r+15))
				_granite(foot, rng.randf_range(11,18), q.y+rng.randf_range(9,18),rng)
		for j in 55:
			var x := rng.randf_range(506,640)
			var z := stream.x + (1 if j%2 else -1)*rng.randf_range(39,81)
			var h := smoothstep(515,650,x)*rng.randf_range(80,129)
			_granite(Vector3(x,-8,z),rng.randf_range(7,22),h+13,rng)
	water.surface_end()
	var sheet := _add_mesh(water,"harbour",Vector3.ZERO,0,4200)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/coastal_stream.gdshader")
	sheet.material_override = mat
	var spray := _ambient_batch(QuadMesh.new(),preload("res://shaders/coastal_spray.gdshader"),
		puffs,AABB(Vector3(455,-30,-1500),Vector3(200,150,320)))
	for i in origins.size():
		spray.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,origins[i]))
	spray.visibility_range_end = 2100
	water_mist = spray


func _lighthouse() -> void:
	var p := Vector3(124, 0, -425)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3458
	for i in 34:
		var r := rng.randf_range(24, 54)
		var a := TAU*i/34
		_granite(p+Vector3(r*cos(a),-5,r*sin(a)), rng.randf_range(11,19), 35-r*0.37, rng)
	for i in 52:
		var a := TAU*i/52
		var r := rng.randf_range(52,68)
		_granite(p+Vector3(r*cos(a),-4,r*sin(a)), rng.randf_range(4,9), rng.randf_range(5,13), rng)
	k.cyl(p, 36, 17, 12, STONE, k.PLAIN, SNOW)
	for i in 5:
		k.cyl(p+Vector3.UP*(17+i*8), 13-i, 8, 10, SNOW)
		k.box(p+Vector3(0,20+i*8,13-i),Vector3(1,1.8,0.5),IRON)
	k.cyl(p+Vector3.UP*57, 14, 3, 12, IRON)
	k.cyl(p+Vector3.UP*60, 8, 10, 10, GOLD, k.LAMP)
	# Cast iron gallery with a double handrail.
	for i in 16:
		var a := TAU*i/16.0
		var b := TAU*(i+1)/16.0
		var foot := p+Vector3(13*cos(a),60,13*sin(a))
		var end := p+Vector3(13*cos(b),60,13*sin(b))
		k.cyl(foot,0.37,4.0,4,IRON)
		for y in [2,4]:
			k.beam(foot+Vector3.UP*y,end+Vector3.UP*y,0.32,IRON)
	k.box(p+Vector3(-13,17,0),Vector3(0.8,5,3),IRON)
	k.box(p+Vector3(-13,28,0),Vector3(1,0.7,1),GOLD,k.LAMP)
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
		_granite(Vector3(x,-6,z), r, rise+6, rng)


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
		k.cyl(Vector3(x,60,-257),11,98,10,BRICK)
		for y in [83,110,144,155]:
			k.cyl(Vector3(x,y,-257),12,2,10,IRON)
		k.cyl(Vector3(x,158,-257),8,0.5,10,IRON)
	# Service gallery, bays and recessed windows on the waterfront mill.
	for x in [721,825]:
		for y in [24,42]:
			for j in range(-3,4):
				k.box(Vector3(x+10*j,y,-125),Vector3(2.6,3.5,0.6),GOLD,k.GLASS if (x+j+y)%4 else k.PLAIN)
		for j in range(-4,5):
			k.box(Vector3(x+10*j,16,-124),Vector3(0.8,22,1),IRON)
		for y in [37,58]:
			k.box(Vector3(x,y,-124),Vector3(43,0.7,2),IRON)
		for y in range(68,151,7):
			k.beam(Vector3(x-2,y,-246),Vector3(x+2,y,-246),0.42,IRON)
		for side in [-1,1]:
			k.cyl(Vector3(x+side*2,60,-246),0.45,95,5,IRON)
	for z in [-90,39,170]:
		k.beam(Vector3(697,16,z), Vector3(697,46,z), 2, IRON)
	k.beam(Vector3(697,46,-141),Vector3(697,46,233),2.6,IRON)

func _ship(p: Vector3, scale_factor: float, yaw: float) -> void:
	var hull := AirfieldKit.new()
	# Asymmetric waterlines: a full stern, fine bow and raised forecastle.
	var sections := [
		Vector3(6,19,-102), Vector3(14,18,-92), Vector3(18,17,-68),
		Vector3(18,17,50), Vector3(15,18,74), Vector3(9,21,91), Vector3(0,23,108)]
	for side in [-1,1]:
		for i in range(1,sections.size()):
			var a: Vector3 = sections[i-1]
			var b: Vector3 = sections[i]
			a.x *= side
			b.x *= side
			var aw := Vector3(a.x*0.88, 3, a.z*0.97)
			var bw := Vector3(b.x*0.88, 3, b.z*0.97)
			hull.quad(a,b,bw,aw,Color(0.35,0.39,0.49),k.PLAIN)
			hull.quad(aw,bw,bw-Vector3.UP*7,aw-Vector3.UP*7,BRICK,k.PLAIN)
			hull.quad(a,b,Vector3(0,b.y,b.z),Vector3(0,a.y,a.z),IRON,k.ROOF)
			hull.beam(a,b,0.84,IRON)
			hull.beam(a+Vector3.UP*3,b+Vector3.UP*3,0.38,STONE)
			var count := ceili(a.distance_to(b)/9.0)
			for j in count:
				var post := a.lerp(b,float(j)/count)
				hull.cyl(post,0.42,3,4,IRON)
		for j in range(-65,51,9):
			hull.box(Vector3(side*17.65,13,j),Vector3(0.42,0.84,0.94),IRON)
		for z in [-62,56]:
			hull.cyl(Vector3(0,17,z),1,45,7,IRON)
			hull.beam(Vector3(0,62,z),Vector3(side*13,18,z*1.35),0.38,IRON)
			hull.beam(Vector3(0,27,z),Vector3(side*12,43,z*0.56),0.8,STONE)
			hull.beam(Vector3(0,60,z),Vector3(side*12,43,z*0.56),0.32,IRON)
		# Two lifeboats on davits.
		var boat := Vector3(side*14,28,5)
		hull.box(boat, Vector3(2.4,1.7,7),BRICK,k.PLAIN,0,SNOW)
		for z in [-5,5]:
			hull.beam(boat+Vector3(-side*4,-9,z),boat+Vector3(0,5,z),0.5,IRON)
	hull.quad(Vector3(-6,19,-102),Vector3(6,19,-102),Vector3(5.28,3,-98.94),Vector3(-5.28,3,-98.94),STONE,k.PLAIN)
	hull.box(Vector3(0,-4,-98.94),Vector3(5.28,3.5,0.2),BRICK)
	for z in [-76,38,72]:
		hull.box(Vector3(0,17,z),Vector3(10,1.7,10),BRICK,k.PLAIN,0,STONE)
		for t in [-8,0,8]:
			hull.box(Vector3(0,20.4,z+t),Vector3(10,0.4,0.6),IRON)
	# Stepped accommodation, projecting bridge wings and wheelhouse glazing.
	for i in 3:
		var y := 17+i*7
		var width := 14-i*2
		var centre := -20+i*3
		var depth := 19-i*4
		hull.box(Vector3(0,y,centre),Vector3(width,3.5,depth),STONE)
		hull.box(Vector3(0,y+6.6,centre),Vector3(width+1.6,0.5,depth+1),IRON,k.PLAIN,0,SNOW)
		for side in [-1,1]:
			for j in range(-depth+3,depth,5):
				hull.box(Vector3(side*width,y+3,centre+j),Vector3(0.45,1.1,1.2),GOLD,k.GLASS if (j+i)%3 else k.PLAIN)
			for j in range(-width+2,width,4):
				hull.box(Vector3(j,y+3,centre+side*depth),Vector3(1.25,1.2,0.5),GOLD,k.GLASS if i==2 else k.PLAIN)
	hull.cyl(Vector3(0,17,14),5.5,27,10,IRON)
	hull.cyl(Vector3(0,38,14),5.7,4,10,BRICK)
	hull.cyl(Vector3(0,44,14),6,1,10,IRON)
	hull.cyl(Vector3(0,38,-19),1,33,5,IRON)
	for y in [49,59,68]:
		var radius := (78.0-float(y))*0.38
		hull.beam(Vector3(-radius,y,-19),Vector3(radius,y,-19),0.72,IRON)
	hull.beam(Vector3(0,62,-62),Vector3(0,71,-19),0.34,IRON)
	hull.beam(Vector3(0,71,-19),Vector3(0,62,56),0.34,IRON)
	hull.cyl(Vector3(0,71,-19),1.1,1.6,6,GOLD,k.LAMP)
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
		var crate := Vector3(x,DECK,203)
		k.box(crate, Vector3(7,4,4), k.WOOD, k.PLANK, 0, SNOW, k.ROOF)
		for side in [-1, 1]:
			k.box(crate + Vector3(side*5,0,0), Vector3(0.5,4.1,4.2), IRON)
			var corner := crate + Vector3(-7.1,0,side*4)
			k.beam(corner, corner + Vector3(0,8,-side*8), 0.45, k.WOOD.darkened(0.45))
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
	for z in [-360,-30,172]:
		positions.append(Vector3(529,68,z))
		data.append(Color(52,0,2))
	for chimney in chimneys:
		for i in 8:
			positions.append(chimney)
			data.append(Color(22,i/8.0,1))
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
	air.custom_aabb = AABB(Vector3(50,0,-1550),Vector3(1150,400,1980))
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
	if cam == null:
		return
	street_distance = fposmod(street_distance + delta * 11.0, street.get_baked_length())
	if cam.global_position.distance_squared_to(global_position + Vector3(950,115,-1110)) < 2400.0 * 2400.0:
		_move_shuttles()
	var distance_sq := cam.global_position.distance_squared_to(global_position)
	if distance_sq >= 4000.0 * 4000.0:
		wake_elapsed = 1.0
		return
	var quality := int(get_node("/root/Save").settings.get("quality", 2))
	if quality != ambient_quality:
		_set_ambient_quality(quality)
	# Keep hulls smooth. The distant foam trail can update less often.
	wake_elapsed += delta
	var interval := 0.1 if distance_sq > 1400.0 * 1400.0 else 0.0
	if quality == 0:
		interval = maxf(interval, 0.05)
	_move_boats(wake_elapsed >= interval)


func _set_ambient_quality(quality: int) -> void:
	ambient_quality = quality
	water_mist.visible = quality > 0
	flock.visible = quality > 0
	snowfall.visible = quality > 0
	snowfall.multimesh.visible_instance_count = 768 if quality >= 2 else 256


func _move_boats(refresh_wash := true) -> void:
	var length := route.get_baked_length()
	for i in boats.size():
		var d := travelled + i * SPACING + 40.0
		boats[i].transform = route.sample_baked_with_rotation(fposmod(d, length), true)
	if not refresh_wash:
		return
	wake_elapsed = 0.0
	wash.clear_surfaces()
	for i in boats.size():
		var d := travelled + i * SPACING + 40.0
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
# The upper terrace rises gently inland. Both terrain layers and the road
# use this grade so that wheels stay on the street even at terrain LOD changes.
static func terrace(x: float) -> float:
	return 164.0 + (x - 760.0) * 0.045


static func terrace_weight(x: float, z: float) -> float:
	var edge := maxf(absf(x - 950.0) - 234.0, absf(z + 1110.0) - 456.0)
	return 1.0 - smoothstep(0.0, 94.0, edge)


func _shuttle(bus: bool) -> MeshInstance3D:
	var body := AirfieldKit.new()
	var paint := Color("bd593c") if bus else Color("367c80")
	var length := 10.0 if bus else 6.5
	body.box(Vector3(0,1.3,0), Vector3(3.6,1.55,length), paint)
	body.box(Vector3(0,4.4,0), Vector3(3.45,1.55,length-0.25), Color("ead5aa"))
	body.box(Vector3(0,7.5,0), Vector3(3.7,0.3,length), SNOW)
	body.box(Vector3(0,4.7,-length), Vector3(3,1.15,0.3), IRON, body.GLASS)
	for side in [-1,1]:
		for z in [-1,1]:
			body.box(Vector3(side*3.4,0,z*(length-2.6)), Vector3(0.6,1.3,1.5), IRON)
		body.box(Vector3(side*2.6,2.4,-length), Vector3(0.6,0.52,0.3), GOLD, body.LAMP)
		for j in (5 if bus else 1):
			body.box(Vector3(side*3.45,4.7,-length+2.45+j*3.75), Vector3(0.15,1.1,1.45), IRON, body.GLASS)
		if not bus:
			body.box(Vector3(side*3.6,3,2), Vector3(0.15,0.45,4), GOLD)
	return _add_mesh(body.commit(), "harbour", Vector3.ZERO, 0, 1750)


func _village_street() -> void:
	street.bake_interval = 2.0
	# Rounded corners outside the four rows of houses.
	for corner in 4:
		var centre := [Vector2(1080,-1460), Vector2(1080,-760),
			Vector2(820,-760), Vector2(820,-1460)][corner] as Vector2
		for j in 13:
			var p := centre + Vector2.RIGHT.rotated((corner-1+j/12.0)*PI/2) * 60.0
			street.add_point(Vector3(p.x, terrace(p.x)-ORIGIN.y+0.85, p.y))
	street.add_point(street.get_point_position(0))
	var length := street.get_baked_length()
	var steps := ceili(length/6.0)
	var last := street.sample_baked_with_rotation(0)
	last.basis = Basis.looking_at(-last.basis.z, Vector3(-0.045,1,0).normalized())
	for i in range(1,steps+1):
		var pose := street.sample_baked_with_rotation(length*i/steps)
		pose.basis = Basis.looking_at(-pose.basis.z, Vector3(-0.045,1,0).normalized())
		for side in [-1,1]:
			var edge: Vector3 = Vector3.RIGHT * side * 11.0
			k.quad(last.origin, last*edge, pose*edge, pose.origin, STONE, PACKED_SNOW,
				Vector2.ZERO, Vector2.RIGHT, Vector2.RIGHT, Vector2.ZERO)
			var bank := edge * 1.16 - Vector3.UP * 1.5
			k.quad(last*edge, last*bank, pose*bank, pose*edge, SNOW, k.PLAIN)
		if i % 23 == 0:
			_lamp(pose*Vector3(15,-2,0), 19)
		last = pose
	shuttles = [_shuttle(true), _shuttle(false)]
	_move_shuttles()


func _move_shuttles() -> void:
	var length := street.get_baked_length()
	for i in shuttles.size():
		var d := fposmod(street_distance + length * i * 0.5, length)
		var pose := street.sample_baked_with_rotation(d)
		# Use the same slope across the axles as along the road.
		var up := Vector3(-0.045,1,0).normalized()
		shuttles[i].transform = Transform3D(Basis.looking_at(-pose.basis.z, up), pose.origin)


func _village() -> void:
	var world := get_parent() as MountainWorld
	for i in 24:
		var x := 812.0 + 88.0 * (i % 4) + sin(i*4.0)*13.0
		var z := -1440.0 + 113.0 * (i / 4) + 22.0*(i % 4)
		var y := world.height(position.x+x, position.z+z) - position.y
		var p := Vector3(x,y,z)
		var eave := 20.0 + (i*7%5)*1.6
		var wall := [Color(0.39,0.34,0.42), STONE, Color(0.44,0.42,0.55), BRICK]
		_slab(p-Vector3.UP*16, Vector3(23,(eave+16)*0.5,28), wall[(i+i/4)%4])
		var ridge := p+Vector3((i%3-1)*3,eave+12+i%7,-31)
		var depth := Vector3(0,0,62)
		for side in [-1,1]:
			var a := p+Vector3(26*side,eave,-31)
			k.quad(a,ridge,ridge+depth,a+depth,SNOW,k.ROOF)
			k.tri(a+depth,ridge+depth,p+Vector3(0,eave,31),STONE,k.PLAIN)
			k.tri(a,ridge,p+Vector3(0,eave,-31),STONE,k.PLAIN)
			k.beam(a,a+depth,1.1,IRON)
			k.beam(a+depth,ridge+depth,1,IRON)
			k.beam(a,ridge,1,IRON)
			for j in [-1,0,1]:
				var w := p+Vector3(23*side,10,j*15)
				for edge in [-1,1]:
					k.panel(w+Vector3(0,3,edge*4.8),1.3,4,Color("34665e"),k.PLANK,side*PI/2)
				if (i+j)%3 == 0:
					k.box(w+Vector3(side*2,-2,0),Vector3(1,0.7,4),BRICK)
					k.box(w+Vector3(side*2,-0.6,0),Vector3(1,0.5,3),Color("e3544c"))
				k.box(w-Vector3.UP,Vector3(1,4,4),IRON)
				k.box(w+Vector3.RIGHT*side,Vector3(0.3,3,2.7),GOLD,k.GLASS if (i+j)%4 else k.PLAIN)
				k.box(w+Vector3(1.3*side,0,0),Vector3(0.3,3,0.38),IRON)
			for j in [-1,1]:
				k.box(p+Vector3(23*side,0,j*26),Vector3(1,eave/2,1),IRON)
				k.box(p+Vector3(j*11,10,28*side),Vector3(3,3,0.5),GOLD,k.GLASS)
		k.box(p+Vector3(12,eave+5,6),Vector3(3,7,3),IRON)
		k.box(p+Vector3(0,0,28),Vector3(3.5,6,0.7),IRON,k.PLANK)
		if i % 3 == 0:
			chimneys.append(p + Vector3(12,eave+19,6))
		if i == 12:
			var tower := p+Vector3(0,0,37)
			_slab(tower,Vector3(12,33,12),STONE)
			for h in [32,57,65]:
				_slab(tower+Vector3.UP*h, Vector3(13.5,1,13.5),IRON)
			k.cyl(tower+Vector3.UP*67,20,1,4,IRON,k.PLAIN,IRON,k.PLAIN,46)
			k.cyl(tower+Vector3.UP*113,0.8,8,5,GOLD)
			for side in [-1,1]:
				for j in [-4,4]:
					k.box(tower+Vector3(12*side,40,j),Vector3(1,6,1.6),GOLD,k.GLASS)
					k.box(tower+Vector3(j,40,12*side),Vector3(1.6,6,1),GOLD,k.GLASS)


func _ambient_batch(shape: Mesh, shader: Shader, samples: Array[Color], bounds: AABB) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = shape
	batch.instance_count = samples.size()
	for i in samples.size():
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, samples[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.custom_aabb = bounds
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material_override = mat
	add_child(node)
	return node


func _winter_air() -> void:
	var wings := ImmediateMesh.new()
	wings.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1, 1]:
		var elbow := Vector3(side * 0.86, 0.24, 0.12)
		var tail := Vector3(0, 0, -0.65)
		for point in [tail, Vector3(0, 0, 0.42), elbow, tail, elbow, Vector3(side * 1.8, 0, -0.38)]:
			wings.surface_add_vertex(point)
	wings.surface_end()
	var gulls: Array[Color] = []
	for i in 12:
		gulls.append(Color((i % 6) * 0.16 + (PI if i >= 6 else 0.0),
			0.15 if i < 6 else 0.12, 72.0 + (i * 13) % 37, 1.0))
	flock = _ambient_batch(wings, preload("res://shaders/harbour_flock.gdshader"), gulls,
		AABB(Vector3(-115,-8,-115), Vector3(230,16,230)))
	flock.position = Vector3(76, 52, -62)
	flock.visibility_range_end = 950
	var rng := RandomNumberGenerator.new()
	rng.seed = 702
	var flakes: Array[Color] = []
	for i in 768:
		flakes.append(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	snowfall = _ambient_batch(QuadMesh.new(), preload("res://shaders/harbour_snow.gdshader"), flakes,
		AABB(Vector3(-810,-32,-810), Vector3(1620,842,1620)))
	snowfall.visibility_range_end = 1250
	_set_ambient_quality(int(get_node("/root/Save").settings.get("quality", 2)))
