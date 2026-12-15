extends Node3D
## MAP_SPEC 2. South approach along the market avenue, mills to the northeast.
const SITE := Vector2(3200,10240)
const STONE := Color("76768c")
const DARK := Color("34334b")
const TRIM := Color("d9c799")
const TILE := [Color("ad4932"), Color("d8663a"), Color("448383"), Color("874638"), Color("c15734")]
const TURF := Color("89a842")
const GOLD := Color("ffbe61")
const BRICK := Color("9b5750")
const PLASTER := [Color("c2a087"), Color("a16c60"), Color("838397"), Color("c2b9ae"), Color("8a969d")]
var mass := AirfieldKit.new()
var detail := AirfieldKit.new()
var material: ShaderMaterial
var rng := RandomNumberGenerator.new()
var streets: Array[PackedVector2Array] = []
var lots: Array[Vector3] = []
var route := Curve3D.new()
var buses: MultiMesh
var walkers: MultiMesh
var elapsed := 0.0
var tick := 0.0
var houses := 0
var yards: Array[Vector3] = []
var chimneys: Array[Vector3] = []
var triangles := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position = Vector3(SITE.x,get_parent().height(SITE.x,SITE.y),SITE.y)
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/capital.gdshader")
	rng.seed = 556601
	_town()
	_chapel()
	_square()
	_park()
	_ramparts()
	for kit in [mass,detail]:
		for i in kit.v.size():
			kit.v[i] += Vector3.UP*LIFT
	for j in 24:
		_block(Vector3(0,1+j*3.13,493-j*4),Vector3(31,1.65,2.1),STONE)
	_suburbs()
	_outer_ward()
	_infill()
	_waterfront()
	_groves()
	_mills()
	_activity()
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
	mass.box(p,half,colour,mass.PLAIN,0,TRIM,mass.ROOF)


func _house(p: Vector3, w: float, d: float, floors: int, colour: Color, yaw := 0.0) -> void:
	var start := mass.v.size()
	var trim := detail.v.size()
	houses += 1
	var height := 14.0*floors+4.0
	mass.box(p,Vector3(w,height/2,d),colour)
	# Baked contact shade at the street and a cornice hiding the roof seam.
	var foot := p+Vector3(2,5.9 if p.y<15 else 0.55,3)
	var u := Vector3.RIGHT*(w+4)
	var v := Vector3.BACK*(d+5)
	mass.quad(foot-u-v,foot+u-v,foot+u+v,foot-u+v,Color("656987"),mass.PLAIN)
	detail.box(p+Vector3.UP*(height-1),Vector3(w+1,0.7,d+1),DARK)
	var eave := p + Vector3.UP*height
	var apex := eave + Vector3.UP*minf(26,d*(0.52+0.09*(houses%5)))
	var span := Vector3.RIGHT*(w+2)
	for side in [-1,1]:
		var edge := eave + Vector3(0,0,(d+3)*side)
		mass.quad(edge-span,edge+span,apex+span,apex-span,TILE[houses%TILE.size()],mass.ROOF)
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
				detail.panel(win,minf(4.6,w/cols-0.2),4.4,DARK,0.74 if lit else 0.71,PI if side < 0 else 0.0)
	detail.panel(p+Vector3(0,6,d+0.4),4,6,DARK,detail.PLAIN)
	detail.box(eave+Vector3(w*0.61,0,-d*0.3),Vector3(3,12,3),BRICK)

	if floors >= 3:
		for side in [-1,1]:
			var corner := p+Vector3((w-2)*side,0,d+0.5)
			detail.beam(corner,corner+Vector3.UP*height,1.25,PLASTER[3])
		detail.box(eave+Vector3(0,-3,d),Vector3(w,1.1,1.6),DARK)
	if houses%3 == 0 or w>50:
		for x in [-w*0.42,w*0.42]:
			var dormer := eave+Vector3(x,0,d*0.66)
			_block(dormer,Vector3(5,5,6),colour)
			detail.panel(dormer+Vector3(0,6,6),2.6,3,DARK,detail.GLASS)
	if yaw != 0.0:
		var rot := Basis(Vector3.UP,yaw)
		for i in range(start,mass.v.size()):
			mass.v[i] = p+rot*(mass.v[i]-p)
		for i in range(trim,detail.v.size()):
			detail.v[i] = p+rot*(detail.v[i]-p)


func _spire(p: Vector3, r: float, h: float) -> void:
	# Two swept pitches and a narrow lantern instead of a single cone.
	mass.cyl(p,r*1.52,4,8,DARK,mass.PLAIN,COPPER,mass.PLAIN,h*0.44)
	mass.cyl(p+Vector3.UP*h*0.28,r*0.66,h*0.22,8,COPPER,mass.PLAIN,COPPER,mass.PLAIN,h*0.61)
	mass.cyl(p+Vector3.UP*h*0.47,r*0.7,2,8,GOLD)
	mass.cyl(p+Vector3.UP*h,1.3,18,6,GOLD)


func _chapel() -> void:
	var p := Vector3(-376,30,151)
	_house(p,33,16,3,PLASTER[3])
	for side in [-1,1]:
		var base := p+Vector3(side*30,0,17)
		_block(base,Vector3(3,27,3),STONE)
		_spire(base+Vector3.UP*54,4,15)
	# Civic banners flank the central doorway.
	for side in [-1,1]:
		var base := Vector3(side*39,107,-36)
		detail.box(base,Vector3(5,14,1),Color("2f4a8f"))
		detail.box(base+Vector3.UP*3,Vector3(5,1.4,1.4),GOLD)
		var post := Vector3(side*26,76,-11)
		_block(post,Vector3(3,26,3),PLASTER[3])
		_spire(post+Vector3.UP*52,5,21)
	var peak := Vector3(0,157,-9)
	mass.tri(peak,Vector3(-29,127,-9),Vector3(29,127,-9),PLASTER[0],mass.PLAIN)
	for side in [-1,1]:
		mass.beam(peak,Vector3(31*side,125,-9),2.3,TRIM,mass.ROOF)


func _tower(p: Vector3, h: float, r: float, clock: bool) -> void:
	_block(p,Vector3(r,h/2,r),Color("ae8970") if clock else STONE)
	var top := p+Vector3.UP*h
	for level in [h-48,h-8,h]:
		_block(p+Vector3.UP*level,Vector3(r+3,1.8,r+3),DARK)
	if p.x > 0:
		mass.cyl(top,22,10,12,COPPER,mass.PLAIN,COPPER,mass.PLAIN,13)
		mass.cyl(top+Vector3.UP*15,14,7,12,COPPER,mass.PLAIN,COPPER,mass.PLAIN,12)
		mass.cyl(top+Vector3.UP*30,3,21,6,GOLD)
	else:
		_spire(top,r,h*0.48)
		for j in 4:
			var corner := top + Vector3(r,0,r).rotated(Vector3.UP,PI*j/2)
			mass.cyl(corner,4,9,4,STONE,mass.PLAIN,COPPER,mass.PLAIN,15)
			detail.beam(corner-Vector3.UP*h,corner,1.7,PLASTER[3])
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

	_block(Vector3(0,30,-65),Vector3(257,23,160),STONE)
	for side in [-1,1]:
		_house(Vector3(side*99,76,-90),73,44,4,PLASTER[3])
		_house(Vector3(side*212,76,-90),33,47,3,PLASTER[0])
		for x in [70,165,260,355,450]:
			for z in [-320,202,303]:
				if side < 0 and x in [165,260] and z > 0:
					continue
				var at := Vector3(side*(x-9)+rng.randf_range(-5,5),30,z+rng.randf_range(-11,11))
				_house(at,rng.randf_range(24,33),24,rng.randi_range(2,4),PLASTER[houses%5],rng.randf_range(-0.18,0.18))
		for x in [320,428]:
			for z in [-214,-109,-4,101]:
				_house(Vector3(side*x,30,z),33,27,rng.randi_range(2,4),PLASTER[houses%5],rng.randf_range(-0.13,0.13))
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


# The lower ward follows a rocky spur. Keep the two road approaches clear.
const LIFT := 46.0
const MASONRY := 0.94
const CLIFF := 0.91
const STREAM := 0.88
const COPPER := Color("385269")

const RIM := [Vector2(-485,-375),Vector2(-507,-96),
		Vector2(-502,188),Vector2(-484,344),Vector2(-402,390),Vector2(-263,413),
		Vector2(-135,393),Vector2(-37,402),Vector2(37,402),Vector2(159,381),
		Vector2(270,402),Vector2(401,382),Vector2(483,352),Vector2(510,264),
		Vector2(498,90),Vector2(518,-170),Vector2(478,-358),Vector2(311,-380),
		Vector2(101,-358),Vector2(-198,-389)]


# Join successive cross sections so the snow shelves wrap around corners.
# Work in pre-lift coordinates and leave the stair opening clear.
func _bluff(rim: PackedVector2Array) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 426
	var last: Array[Vector3] = []
	for k in rim.size()-1:
		var a := rim[(8+k)%rim.size()]
		var b := rim[(9+k)%rim.size()]
		var steps := ceili(a.distance_to(b)/21.0)
		for j in steps+1:
			if j == 0 and k > 0:
				continue
			var p := a.lerp(b,float(j)/steps)
			var outward := p.normalized()
			var reach := random.randf_range(31,56)
			# Narrow shelf between the north wall and the mill road.
			if p.y < -340 and p.x > 230:
				reach = 25.0
			var lip := p + outward*random.randf_range(8,19)
			var foot := p + outward*reach
			var y := 2+sin(k*2.7+j*0.43)*9+random.randf_range(-6,6)
			var row: Array[Vector3] = [
				Vector3(p.x,y+3,p.y),
				Vector3(lip.x,y,lip.y),
				Vector3(foot.x,-LIFT+random.randf_range(4,16),foot.y),
				_ground(foot+outward*12)-Vector3.UP*(LIFT+9)]
			if not last.is_empty():
				mass.quad(last[0],last[1],row[1],row[0],TURF,mass.PLAIN)
				mass.quad(last[1],last[2],row[2],row[1],STONE,CLIFF)
				mass.quad(last[2],last[3],row[3],row[2],TURF,mass.PLAIN)
			last = row


func _ramparts() -> void:
	var rim := PackedVector2Array(RIM)
	_bluff(rim)
	for i in rim.size():
		var a := Vector3(rim[i-1].x,30,rim[i-1].y)
		var b := Vector3(rim[i].x,30,rim[i].y)
		var down := Vector3.DOWN*(42+LIFT)
		mass.tri(a,b,Vector3.UP*30,TURF,mass.PLAIN)
		mass.quad(a,b,b+down,a+down,STONE,MASONRY)
		if i == 8:
			continue
		var up := Vector3.UP*5
		mass.beam(a+up,b+up,5,STONE,MASONRY)
		mass.beam(a+up*2,b+up*2,2,TRIM,mass.ROOF)
		var count := ceili(a.distance_to(b)/33)
		for j in count:
			var p := a.lerp(b,float(j)/count)
			mass.box(p+down,Vector3(5,22+LIFT/2,6),STONE,MASONRY)
			_block(p+up*2,Vector3(5,2,6),STONE)
		if i in [3,5,9,12,15]:
			mass.cyl(b+down,17,60+LIFT,8,STONE,MASONRY,TRIM,mass.ROOF)
			mass.cyl(b+Vector3.UP*18,19,3,8,DARK,mass.PLAIN,TRIM,mass.ROOF)
	# Arch bays in the upper retaining wall.
	for side in [-1,1]:
		for j in 6:
			var c := Vector3(side*(59+j*35),47,96)
			mass.box(c-Vector3.UP*17,Vector3(10,9,1),DARK)
			for k in 6:
				var a := c+Vector3.RIGHT.rotated(Vector3.BACK,k*PI/6)*10
				var b := c+Vector3.RIGHT.rotated(Vector3.BACK,(k+1)*PI/6)*10
				mass.tri(c,a,b,DARK,mass.PLAIN)
				detail.beam(a,b,2,PLASTER[3])
			_block(c+Vector3(17,-17,0),Vector3(3,24,4),STONE)
		for j in 5:
			var u := Vector3(side*(53+j*46),76,95)
			detail.box(u,Vector3(3,6,3),STONE)
			detail.box(u+Vector3.UP*12,Vector3(2,2,2),GOLD,detail.LAMP)


func _waterfront() -> void:
	# Shallow town channel. Follow the ground at each bank.
	var last: Array[Vector3] = []
	for i in 321:
		var t := float(i)/320
		var z := 1600.0-7800*t
		var x := -1440.0+sin(t*22)*206+sin(t*45)*79+smoothstep(0.39,1,t)*3050
		var width := 60+sin(t*35)*16
		var row: Array[Vector3] = []
		for j in range(-4,5):
			var p := _ground(Vector2(x+width*j/4.0,z))+Vector3.UP*1.6
			row.append(p)
			if i>0 and j>-4:
				var u := (j-1)/4.0
				var v := j/4.0
				mass.quad(last[j+3],last[j+4],row[j+4],row[j+3],STONE,STREAM,
					Vector2(u,0),Vector2(v,0),Vector2(v,1),Vector2(u,1))
		last = row
		if i%6 == 0:
			yards.append(Vector3(x+width+43,0,z))
		if i%7 == 0:
			yards.append(Vector3(x-width-51,0,z))


func _outer_ward() -> void:
	# Small uneven blocks behind the clock tower. Use the same setback
	# checks as the original cottages so the lanes stay navigable.
	var random := RandomNumberGenerator.new()
	random.seed = 902
	for i in 480:
		var p := Vector2(random.randf_range(-1000,970),random.randf_range(-1170,-402))
		var w := random.randf_range(15,27)
		var d := random.randf_range(14,24)
		var r := Vector2(w+2,d+3).length()
		if not _fits(p,r):
			continue
		lots.append(Vector3(p.x,r,p.y))
		_house(_ground(p)-Vector3.UP*5,w,d,random.randi_range(1,3),PLASTER[i%5],random.randf_range(-0.48,0.48))
	for side in [-1,1]:
		for j in 8:
			var p := Vector3(side*(53+j*26),30+LIFT,-253)
			_house(p,10,19,2+j%2,PLASTER[j%5])


# Fill gaps beside existing streets with narrow cottages in small groups.
func _infill() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 871
	var added := 0
	for attempt in 1300:
		var path := streets[random.randi_range(0,streets.size()-1)]
		var i := random.randi_range(1,path.size()-1)
		var along := path[i-1].direction_to(path[i])
		var centre := path[i].lerp(path[i-1],random.randf())
		var side := 1 if random.randf()<0.5 else -1
		centre += along.orthogonal()*side*random.randf_range(45,133)
		for j in 3:
			var p := centre+along*(j*53)+along.orthogonal()*random.randf_range(-9,9)
			var w := random.randf_range(12,18)
			var d := random.randf_range(11,16)
			var r := Vector2(w+2,d+3).length()
			if not _fits(p,r):
				continue
			lots.append(Vector3(p.x,r,p.y))
			var yaw := -along.angle()+random.randf_range(-0.25,0.25)
			_house(_ground(p)-Vector3.UP*5,w,d,random.randi_range(1,2),PLASTER[random.randi_range(0,4)],yaw)
			added += 1
			if added == 62:
				return


func _ground(p: Vector2) -> Vector3:
	var h: float = get_parent().height(position.x+p.x,position.z+p.y)
	return Vector3(p.x,h-position.y+0.85,p.y)


func _street(points: PackedVector2Array, loop: bool) -> void:
	var line := Curve2D.new()
	line.bake_interval = 15
	for i in points.size():
		var tangent := (points[(i+1)%points.size()]-points[i-1])/6
		if not loop and (i == 0 or i == points.size()-1):
			tangent = Vector2.ZERO
		line.add_point(points[i],-tangent,tangent)
	if loop:
		line.add_point(points[0],line.get_point_in(0))
	var path := line.get_baked_points()
	var width := 13.0 if loop else 8.0
	var last: Array[Vector3] = []
	for i in path.size():
		var before := path[i-1] if i > 0 else (path[-2] if loop else path[0])
		var after := path[i+1] if i+1 < path.size() else (path[1] if loop else path[i])
		var side := before.direction_to(after).orthogonal()*width
		var row: Array[Vector3] = []
		for j in [-1,0,1]:
			var p := _ground(path[i]+side*j)
			if loop:
				p.y += 0.32
			row.append(p)
		if loop:
			route.add_point(row[1])
		if i > 0:
			for j in [0,2]:
				mass.quad(last[1],last[j],row[j],row[1],STONE,0.84,
					Vector2.ZERO,Vector2.RIGHT,Vector2.RIGHT,Vector2.ZERO)
		last = row
	streets.append(path)


func _suburbs() -> void:
	_street([Vector2(0,564),Vector2(-320,644),Vector2(-625,490),Vector2(-735,190),
		Vector2(-623,-210),Vector2(-537,-564),Vector2(-230,-688),Vector2(180,-590),
		Vector2(294,-443),Vector2(403,-429),Vector2(557,-422),Vector2(610,-324),Vector2(686,32),Vector2(579,381),
		Vector2(404,571),Vector2(198,527)],true)
	_street([Vector2(-955,660),Vector2(-625,490),Vector2(-359,498),Vector2(-85,535),Vector2(0,564),Vector2(315,767),Vector2(807,664)],false)
	_street([Vector2(-916,-395),Vector2(-623,-210),Vector2(-597,95),Vector2(-625,490)],false)
	_street([Vector2(0,489),Vector2(0,564),Vector2(-105,794),Vector2(-180,945)],false)
	_street([Vector2(579,381),Vector2(820,229),Vector2(772,-177),Vector2(620,-455)],false)
	_street([Vector2(-537,-564),Vector2(-200,-472),Vector2(180,-590),Vector2(332,-609)],false)
	_street([Vector2(-537,-564),Vector2(-726,-703),Vector2(-941,-615)],false)
	_street([Vector2(807,664),Vector2(896,484),Vector2(820,229)],false)
	# Vary the frontage and setback along each lane. Reserve a circle
	# around each roof so rotation cannot put its eaves into another lot.
	for path in streets:
		for side in [-1,1]:
			var i := rng.randi_range(0,3)
			while i < path.size()-1:
				var along := path[i].direction_to(path[i+1])
				var p: Vector2 = path[i]+along.orthogonal()*side*rng.randf_range(55,95)
				i += rng.randi_range(4,7)
				var w := rng.randf_range(18,34)
				var d := rng.randf_range(16,26)
				var radius := Vector2(w+2,d+3).length()
				if not _fits(p,radius):
					continue
				lots.append(Vector3(p.x,radius,p.y))
				if rng.randf() < 0.13:
					yards.append(Vector3(p.x,0,p.y))
					continue
				var yaw := -along.angle()+rng.randf_range(-0.2,0.2)
				if rng.randf() < 0.25:
					yaw += PI/2
				_house(_ground(p)-Vector3.UP*5,w,d,rng.randi_range(1,3),PLASTER[rng.randi_range(0,4)],yaw)


func _fits(p: Vector2, r: float) -> bool:
	if absf(p.x)>948 or p.y>885 or p.y < -1180:
		return false
	if Rect2(-576,-459,1164,942).grow(r).has_point(p) or Rect2(330,-815,545,360).grow(r).has_point(p):
		return false
	if Rect2(-35,390,70,100).grow(r).has_point(p):
		return false
	for lot in lots:
		if p.distance_to(Vector2(lot.x,lot.z)) < r+lot.y+4:
			return false
	for path in streets:
		for i in range(1,path.size()):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,path[i-1],path[i])) < r+14:
				return false
	return true


func _park() -> void:
	var centre := Vector3(-205,30,248)
	mass.cyl(centre,59,1,12,STONE)
	# The pond: a stone rim, the water a little below it.
	var rim := centre+Vector3.UP*4
	for j in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/12)*44
		var b := Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/12)*44
		mass.quad(centre+a,centre+b,rim+b,rim+a,STONE,mass.PLAIN)
		mass.tri(rim+Vector3.DOWN*1.5,rim+a*0.96+Vector3.DOWN*1.5,rim+b*0.96+Vector3.DOWN*1.5,Color("4f8fae"),mass.PLAIN)
	for j in 10:
		var b := Basis(Vector3.UP,j*TAU/10)
		var p := centre+b*Vector3(0,0,72)
		if j%2 == 0:
			detail.box(p,Vector3(10,2,3),BRICK,detail.PLAIN,j*TAU/10)
			detail.box(p+b*Vector3(0,4,3),Vector3(10,2,0.8),BRICK,detail.PLAIN,j*TAU/10)
		else:
			yards.append(centre+b*Vector3(0,0,82))
	for x in [-78,78]:
		detail.cyl(Vector3(x,76,15),2,22,6,DARK)
		detail.box(Vector3(x,98,15),Vector3(3,3,3),GOLD,detail.LAMP)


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
	rng.seed = 5566
	var spots: Array[Vector3] = []
	for side in [-1,1]:
		for j in 8:
			spots.append(Vector3(side*(60+j*53),30,365))
		for j in 5:
			spots.append(Vector3(side*245,76,-22+j*21))
		for j in 6:
			spots.append(Vector3(side*270,30,-223+j*63))
		for j in 23:
			var centre := Vector2(side*rng.randf_range(1050,1095) if side < 0 else rng.randf_range(1070,1390),rng.randf_range(-800,840))
			for n in 9:
				var p := centre + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0,55)
				spots.append(Vector3(p.x,0,p.y))
	for yard in yards:
		for j in 5:
			spots.append(yard+Vector3(rng.randf_range(-12,12),0,rng.randf_range(-12,12)))
	# Broken hedgerows at the backs of the small lots.
	for lot in lots:
		var step := Vector2.from_angle(rng.randf()*TAU)
		var p := Vector2(lot.x,lot.z)+step*(lot.y+15)
		if _fits(p,9):
			spots.append(Vector3(p.x,0,p.y))
	# Irregular pockets along the two retaining walls and the approaches.
	for side in [-1,1]:
		for i in 30:
			spots.append(Vector3(side*rng.randf_range(42,435),30,rng.randf_range(355,369)))
		for i in 12:
			spots.append(Vector3(side*rng.randf_range(50,223),30,rng.randf_range(108,124)))
		for i in 16:
			var centre := Vector3(side*rng.randf_range(230,956),0,rng.randf_range(-1810,-1280))
			for j in 11:
				spots.append(centre+Vector3(rng.randf_range(-59,59),0,rng.randf_range(-42,42)))
	# Promenade access to the stone bridge and the eastern grass strip.
	spots = spots.filter(func(p: Vector3):
		return not ((absf(p.z)<418. and p.x>985. and p.x<1275.) or (p.x < -980. and absf(p.z-186.)<39.)))
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_custom_data = true
	trees.mesh = QuadMesh.new()
	trees.instance_count = spots.size()
	for i in spots.size():
		var p := spots[i]
		var size := rng.randf_range(0.61,1.16)
		if p.y > 0:
			p.y += LIFT
		if p.y == 0:
			p.y = world.height(position.x+p.x,position.z+p.z)-position.y
		var b := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
		trees.set_instance_transform(i,Transform3D(b,p-Vector3.UP))
		trees.set_instance_custom_data(i,Color(45*size, 0.8 if i%4==0 else 0.2, size*0.78, 1))
	var grove := MultiMeshInstance3D.new()
	grove.multimesh = trees
	var canopy := ShaderMaterial.new()
	canopy.shader = preload("res://shaders/alpine_grove.gdshader")
	canopy.set_shader_parameter("crowns",load("res://assets/style/alpine_trees.png"))
	grove.material_override = canopy
	grove.extra_cull_margin = 55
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


func _actors(kit: AirfieldKit, count: int, distance: float) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = kit.commit()
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = distance
	add_child(node)
	return batch


func _activity() -> void:
	var bus := AirfieldKit.new()
	bus.box(Vector3(0,1.4,0),Vector3(4,2,11),BRICK)
	bus.box(Vector3(0,5.4,0),Vector3(4,1.8,11),PLASTER[0])
	bus.box(Vector3(0,9,0),Vector3(4.3,0.5,11.3),TRIM)
	bus.panel(Vector3(0,7,-11),3.5,1.5,DARK,bus.GLASS,PI)
	for side in [-1,1]:
		bus.panel(Vector3(2.6*side,3,-11),0.7,0.7,GOLD,bus.LAMP,PI)
		for j in 5:
			bus.panel(Vector3(side*4,7,j*4-8),1.6,1.4,DARK,bus.GLASS,side*PI/2)
		for z in [-7,7]:
			bus.box(Vector3(side*4,0,z),Vector3(0.55,1.45,1.55),DARK)
	buses = _actors(bus,5,2750)
	# Chunky coat, boots, scarf and cap keep the silhouette readable from the air.
	var person := AirfieldKit.new()
	for side in [-1,1]:
		person.box(Vector3(side*0.52,0,side*0.4),Vector3(0.42,0.85,0.55),DARK)
	person.box(Vector3(0,1.4,0),Vector3(1.2,1.36,0.8),Color("24515b"))
	person.box(Vector3(0,3.8,0),Vector3(1,0.32,1),BRICK)
	person.box(Vector3(0,4.4,0),Vector3(0.77,0.6,0.77),PLASTER[0])
	person.box(Vector3(0,5.4,0),Vector3(0.91,0.4,0.91),DARK)
	walkers = _actors(person,24,1600)
	_move_actors()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(global_position) > 4000.0*4000.0:
		return
	tick += delta
	if tick >= 1.0/30.0:
		tick = fmod(tick,1.0/30.0)
		_move_actors()


func _move_actors() -> void:
	for i in buses.instance_count:
		buses.set_instance_transform(i,_bus_pose(i,elapsed))
	for i in walkers.instance_count:
		walkers.set_instance_transform(i,_walker_pose(i,elapsed))


func _bus_pose(i: int, time: float) -> Transform3D:
	var length := route.get_baked_length()
	var s := fposmod(time*15.0+length*i/buses.instance_count,length)
	var a := route.sample_baked(fposmod(s-6,length))
	var b := route.sample_baked(fposmod(s+6,length))
	return Transform3D(Basis.looking_at(b-a),route.sample_baked(s))


func _walker_pose(i: int, time: float) -> Transform3D:
	var phase := time*(0.045+i%5*0.006)+i*2.4
	var side := 1.0 if i%2 else -1.0
	# Keep each walker on a separate lane outside the entrance plinth.
	var p := Vector3(side*(159+sin(phase)*61),76,55+floori(i/2.0)*5)
	var yaw := -side*signf(cos(phase))*PI/2
	if i >= 16:
		# Strollers circle the pond in the western park.
		phase = time*(0.14+0.035*(i%3))+(i-16)*TAU/8+sin(i*7.0)*0.22
		var radius := 22.0+7.0*(i%3)
		p = Vector3(-205+cos(phase)*radius,34,248+sin(phase)*radius*0.83)
		yaw = PI-phase
	else:
		p.y += absf(sin(time*5+i))*0.36
	return Transform3D(Basis(Vector3.UP,yaw),p+Vector3.UP*LIFT)
