extends Node3D
## MAP_SPEC 2. South approach along the market avenue, mills to the northeast.
const SITE := Vector2(3200,10240)
const STONE := Color("76768c")
const DARK := Color("34334b")
const SNOW := Color("dce3fb")
const GOLD := Color("ffbe61")
const BRICK := Color("9b5750")
const PLASTER := [Color("c2a087"), Color("a16c60"), Color("838397"), Color("c2b9ae"), Color("8a969d")]
var mass := AirfieldKit.new()
var detail := AirfieldKit.new()
var material: ShaderMaterial
var houses := 0
var yards: Array[Vector3] = []
var chimneys: Array[Vector3] = []
var triangles := 0


func _ready() -> void:
	position = Vector3(SITE.x,get_parent().height(SITE.x,SITE.y),SITE.y)
	material = AirfieldKit.material("capital",preload("res://shaders/airfield_kit.gdshader"))
	material.set_shader_parameter("port_lights",true)
	_town()
	_square()
	_groves()
	_mills()
	_batch(mass, 9000)
	_batch(detail, 3800)
	mass = null
	detail = null


func _batch(kit: AirfieldKit, limit: float) -> void:
	var node := MeshInstance3D.new()
	triangles += kit.tris()
	node.mesh = kit.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = limit
	add_child(node)


func _block(p: Vector3, half: Vector3, colour: Color) -> void:
	mass.box(p,half,colour,mass.PLAIN,0,SNOW,mass.ROOF)


func _house(p: Vector3, w: float, d: float, floors: int, colour: Color) -> void:
	houses += 1
	var height := 14.0*floors+4.0
	mass.box(p,Vector3(w,height/2,d),colour)
	var eave := p + Vector3.UP*height
	var apex := eave + Vector3.UP*minf(24,d*0.68)
	var span := Vector3.RIGHT*(w+2)
	for side in [-1,1]:
		var edge := eave + Vector3(0,0,(d+3)*side)
		mass.quad(edge-span,edge+span,apex+span,apex-span,SNOW,mass.ROOF)
		var end := eave + Vector3(w*side,0,0)
		mass.tri(end+Vector3.BACK*d,end-Vector3.BACK*d,end+apex-eave,colour,mass.PLAIN)
		detail.beam(edge-span,edge+span,0.9,DARK)
		for row in floors:
			for j in [-1,1]:
				detail.panel(p+Vector3(w*side,9+row*14,j*d*0.46),3,4,DARK,detail.GLASS if (houses+row)%3 else detail.PLAIN,side*PI/2)
		var cols := maxi(2,int(w/6))
		for row in floors:
			for j in cols:
				var x := w*((j+0.5)*2/cols-1)
				var win := p + Vector3(x,9+row*14,d*side)
				var lit := (houses+j+row*3)%5 > 1
				detail.panel(win,2.7,4.2,DARK,detail.GLASS if lit else detail.PLAIN,PI if side < 0 else 0.0)
	detail.panel(p+Vector3(0,6,d+0.4),4,6,DARK,detail.PLAIN)
	detail.box(eave+Vector3(w*0.61,0,-d*0.3),Vector3(3,12,3),BRICK)


func _tower(p: Vector3, h: float, r: float, clock: bool) -> void:
	_block(p,Vector3(r,h/2,r),Color("ae8970") if clock else STONE)
	var top := p+Vector3.UP*h
	for level in [h-48,h-8,h]:
		_block(p+Vector3.UP*level,Vector3(r+3,1.8,r+3),DARK)
	mass.cyl(top,r*1.52,6,4,DARK,mass.PLAIN,Color("3a495b"),mass.PLAIN,h*0.5)
	mass.cyl(top+Vector3.UP*(6+h*0.5),1.6,17,5,GOLD)
	for i in 4:
		var yaw := i*PI/2
		var b := Basis(Vector3.UP,yaw)
		var face := top + b*Vector3(0,-28,r+0.6)
		for j in [-1,1]:
			detail.panel(face+b*Vector3(j*r*0.43,-36,0),3,10,DARK,detail.GLASS,yaw)
		if clock:
			for j in 12:
				var a := j*TAU/12
				var c := (j+1)*TAU/12
				detail.tri(face,face+b*Vector3(cos(a)*14,sin(a)*14,0),face+b*Vector3(cos(c)*14,sin(c)*14,0),GOLD,detail.LAMP)
			var pin := face+b*Vector3(0,0,1.5)
			detail.beam(pin,pin+b*Vector3(0,11,0),1.2,DARK)
			detail.beam(pin,pin+b*Vector3(8,-4,0),1.2,DARK)
		else:
			detail.panel(face,5,11,DARK,detail.GLASS,yaw)


func _town() -> void:
	# Two stone terraces with a clear approach to the clock tower.
	_block(Vector3(0,-12,0),Vector3(490,21,393),STONE)
	_block(Vector3(0,30,-65),Vector3(257,23,160),STONE)
	for side in [-1,1]:
		_house(Vector3(side*99,76,-90),73,44,4,PLASTER[3])
		_house(Vector3(side*212,76,-90),33,47,3,PLASTER[0])
		_block(Vector3(side*486,30,0),Vector3(5,5,398),DARK)
		_block(Vector3(side*265,30,390),Vector3(225,5,5),DARK)
		for x in [45,265,482]:
			_block(Vector3(x*side,-6,391),Vector3(13,27,15),STONE)
		for x in [70,165,260,355,450]:
			for z in [-320,202,303]:
				_house(Vector3(side*x,30,z),34+sin(x+z)*5,29,2+(x+z)%2,PLASTER[houses%5])
		for x in [320,428]:
			for z in [-214,-109,-4,101]:
				_house(Vector3(side*x,30,z),39,32,3,PLASTER[houses%5])
		for z in range(125,390,48):
			var post := Vector3(side*24,30,z)
			detail.cyl(post,1,18,5,DARK)
			detail.box(post+Vector3.UP*18,Vector3(2,2,2),GOLD,detail.LAMP)
	_tower(Vector3(0,76,-44),152,29,true)
	_tower(Vector3(-425,30,151),114,15,false)
	_tower(Vector3(424,30,-266),94,14,false)
	for i in 15:
		_block(Vector3(0,30+i*3,151-i*4),Vector3(34,1.6,2.1),STONE)
	mass.box(Vector3(0,30,271),Vector3(19,0.3,117),STONE,mass.PLANK)
	for j in 12:
		_block(Vector3(0,3+j*2.25,486-j*8),Vector3(31,1.2,4.1),STONE)
	# Outlying cottages on individual footings beyond the old walls.
	for iz in range(-6,7):
		for ix in range(-7,8):
			if ix == 0 or iz == 0 or (abs(ix)<=4 and abs(iz)<=3):
				continue
			if ix>=3 and iz<=-4:
				continue
			var x := ix*115.0+sin(ix+iz*3)*8
			var z := iz*121.0+cos(iz+ix*5)*10
			if (ix*7+iz*3)%5 == 0:
				yards.append(Vector3(ix*115,0,iz*121))
				continue
			var y: float = get_parent().height(position.x+x,position.z+z)-position.y
			_house(Vector3(x,y-3,z),26+houses%11,24,2 if houses%3 else 1,PLASTER[houses%5])
	# Packed snow roads at the foot of the terraces.
	for side in [-1,1]:
		_road(Vector2(-894,431*side),Vector2(894,431*side),13)
		_road(Vector2(513*side,-431),Vector2(513*side,431),11)
		for z in [545,666]:
			_road(Vector2(-858,z*side),Vector2(318 if side < 0 else 858,z*side),8)
		for x in [633,748]:
			_road(Vector2(x*side,-431),Vector2(x*side,431),8)
	_road(Vector2(0,489),Vector2(0,955),15)


func _road(start: Vector2, end: Vector2, width: float) -> void:
	var world := get_parent() as MountainWorld
	var steps := ceili(start.distance_to(end)/24.0)
	var offset := start.direction_to(end).orthogonal()*width
	var previous: Array[Vector3] = []
	for i in range(steps+1):
		var row: Array[Vector3] = []
		for side in [-1,0,1]:
			var p: Vector2 = start.lerp(end,float(i)/steps) + offset*side
			var h := world.height(position.x+p.x,position.z+p.y)-position.y
			row.append(Vector3(p.x,h+0.65,p.y))
		if i > 0:
			for j in [0,2]:
				# Same wheel-track material as the harbour's village loop.
				mass.quad(previous[1],previous[j],row[j],row[1],STONE,0.84,
					Vector2.ZERO,Vector2.RIGHT,Vector2.RIGHT,Vector2.ZERO)
		previous = row


func _square() -> void:
	# A stepped plinth, colonnade and covered stalls either side of the stairs.
	_block(Vector3(0,76,44),Vector3(85,1,29),STONE)
	for side in [-1,1]:
		for i in 4:
			var x: int = side*(105+i*38)
			var stall := Vector3(x,76,38)
			detail.box(stall,Vector3(14,3,7),BRICK)
			for j in [-1,1]:
				detail.cyl(stall+Vector3(12*j,0,0),0.9,14,5,DARK)
			_block(stall+Vector3.UP*14,Vector3(16,1.8,10),BRICK if i%2 else DARK)
		for j in range(1,9):
			var x: int = side*(38+j*49)
			_block(Vector3(x,-4,398),Vector3(5,20,6),STONE)
		for j in 9:
			_block(Vector3(493*side,-4,-340+j*82),Vector3(6,20,5),STONE)
		for j in 5:
			var x: int = side*(49+j*27)
			detail.cyl(Vector3(x,76,-40),3,44,6,PLASTER[3])
		_block(Vector3(102*side,120,-40),Vector3(74,2,10),STONE)
	detail.panel(Vector3(0,91,-14),10,15,DARK,detail.PLANK)
	for x in [-15,15]:
		detail.box(Vector3(x,76,-13),Vector3(2,17,3),STONE)
	_block(Vector3(0,110,-12),Vector3(20,2,6),STONE)


func _groves() -> void:
	var world := get_parent() as MountainWorld
	var rng := RandomNumberGenerator.new()
	rng.seed = 5566
	var spots: Array[Vector3] = []
	for side in [-1,1]:
		for j in 11:
			spots.append(Vector3(46*side,0,510+j*39))
		for j in 8:
			spots.append(Vector3(side*(60+j*53),30,365))
		for j in 5:
			spots.append(Vector3(side*245,76,-22+j*21))
		for j in 6:
			spots.append(Vector3(side*270,30,-223+j*63))
		for j in 23:
			var centre := Vector2(side*rng.randf_range(930,1280),rng.randf_range(-800,840))
			for n in 9:
				var p := centre + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0,55)
				spots.append(Vector3(p.x,0,p.y))
	for yard in yards:
		for j in 5:
			spots.append(yard+Vector3(rng.randf_range(-28,28),0,rng.randf_range(-26,26)))
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_custom_data = true
	trees.mesh = world.forest.fir_far
	trees.instance_count = spots.size()
	for i in spots.size():
		var p := spots[i]
		var size := rng.randf_range(0.65,1.28)
		if p.y == 0:
			p.y = world.height(position.x+p.x,position.z+p.z)-position.y
		var b := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
		trees.set_instance_transform(i,Transform3D(b,p-Vector3.UP))
		trees.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),size,0))
	var grove := MultiMeshInstance3D.new()
	grove.multimesh = trees
	grove.material_override = world.forest.fir_mat
	grove.visibility_range_end = 4600
	grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grove)


func _mills() -> void:
	_block(Vector3(600,-8,-635),Vector3(268,10,176),STONE)
	for i in 4:
		var x := 409+i*126
		_house(Vector3(x,12,-571),53,72,3,BRICK)
		var stack := Vector3(x,12,-720)
		var height := 126+i%2*34
		mass.cyl(stack,13,height,10,BRICK)
		for h in [height-34,height-8]:
			mass.cyl(stack+Vector3.UP*h,14,5,10,STONE)
		chimneys.append(stack+Vector3.UP*height)
	var smoke := MultiMesh.new()
	smoke.transform_format = MultiMesh.TRANSFORM_3D
	smoke.use_custom_data = true
	smoke.mesh = QuadMesh.new()
	smoke.instance_count = 48
	for i in smoke.instance_count:
		smoke.set_instance_transform(i,Transform3D(Basis.IDENTITY,chimneys[i%4]))
		smoke.set_instance_custom_data(i,Color(80,i/48.0,1))
	var plume := MultiMeshInstance3D.new()
	plume.multimesh = smoke
	plume.custom_aabb = AABB(Vector3(200,100,-790),Vector3(700,260,220))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/harbour_air.gdshader")
	plume.material_override = mat
	plume.visibility_range_end = 4900
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plume)
