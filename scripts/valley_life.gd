extends Node3D
## Seeded hamlets on open grass between the authored sites. Each settlement
## is a single draw, plus one orchard batch. Terrain and physics untouched.
const ROOFS := [Color("be4228"),Color("d76d35"),Color("994432"),Color("356067")]
const WALLS := [Color("ffe8b9"),Color("ecd3a4"),Color("daebe3")]
const OAK := Color("673e30")
const SLATE := Color("254256")
## Pelmen's village (MAP_SPEC 3.0, point 19: 61, 43): north of the river,
## red roofs and the church; always built, before the seeded hamlets
const HOME := Vector2(7040.0, -4480.0)
## metres between the plots along a hamlet's street
const LOT_STEP := 24.0
var sites := PackedVector3Array()
var houses := PackedVector3Array()
var trees := ShaderMaterial.new()
var walls := ShaderMaterial.new()
var quad := QuadMesh.new()
var rng := RandomNumberGenerator.new()
var _home := false # building Pelmen's village

func build(mw: Node3D) -> void:
	walls.shader = preload("res://shaders/valley_life.gdshader")
	trees.shader = preload("res://shaders/alpine_grove.gdshader")
	trees.set_shader_parameter("crowns",preload("res://assets/style/alpine_trees.png"))
	rng.seed = 24314
	var reserved := PackedVector2Array()
	for item in MapGrid.points():
		reserved.append(MapGrid.to_world(item["grid"],32000.0))
	var candidates := [HOME,Vector2(8200,20400),Vector2(6250,21400),Vector2(10900,2600)]
	for row in range(-17,18):
		for column in range(-8,18):
			var pos := Vector2(column,row)*1750.0
			candidates.append(pos+Vector2(rng.randf_range(-670,670),rng.randf_range(-670,670)))
	# (a second, offset pass: the valley between the packed mountain belts
	# is narrow, the first grid's points alone fell short)
	for row in range(-17,18):
		for column in range(-8,18):
			var pos := Vector2(column+0.5,row+0.5)*1750.0
			candidates.append(pos+Vector2(rng.randf_range(-500,500),rng.randf_range(-500,500)))
	for p: Vector2 in candidates:
		_home = p == HOME
		if _home:
			pass # (its place is kept free of mountains: KEEP_CIRCLES)
		elif MountainWorld.PaintedMountains.near_site(p, 1800.0):
			continue # (a painted mountain stands there)
		var h: float = mw.height(p.x,p.y)
		if not _home and (h < 85. or h > 810. or mw.grove(p.x,p.y) > .42):
			continue
		if p.x>1160. and p.x<2210. and absf(p.y-10240.)<670.:
			continue # canal and ramp to the west gate
		if not _available(p,reserved):
			continue
		var angle := rng.randf_range(-.45,.45) + (PI/2. if rng.randf()>.48 else 0.)
		if _home:
			angle = 0.1 # its street along the river
		var east := Vector3(cos(angle),0,-sin(angle))
		var origin := Vector3(p.x,h,p.y)
		var lots: Array[Vector3] = []
		for j in range(-4,5):
			for side in [-1,1]:
				if rng.randf() < (.1 if _home else .25):
					continue
				var plot := _lane(mw,origin,east,j*LOT_STEP+rng.randf_range(-3.,3.),side*rng.randf_range(12,18))
				if _gentle(mw,plot):
					lots.append(plot)
		if lots.size() < 5:
			continue
		var valid := true
		for n in range(-19,20):
			var at := _lane(mw,origin,east,n*16.,0)
			if at.y < 82. or absf(at.y-h)>56. or mw.grove(at.x,at.z)>.6:
				valid = false
				break
		if valid or _home:
			sites.append(origin)
			_hamlet(mw,origin,east,angle,lots)

func _available(p: Vector2, reserved: PackedVector2Array) -> bool:
	for q in reserved:
		if p.distance_squared_to(q)<1300.*1300.:
			return false
	for q in sites:
		if p.distance_squared_to(Vector2(q.x,q.z))<1750.*1750.:
			return false
	return true

func _gentle(mw: Node3D, p: Vector3) -> bool:
	if _home: # Pelmen's village stands on the rolling ground as it is
		if mw.grove(p.x,p.z)>.35:
			return false # (but not in the woods)
		for dx in [-8,8]:
			for dz in [-6,6]:
				if absf(mw.height(p.x+float(dx),p.z+float(dz))-p.y)>7.5:
					return false
		return true
	if p.y<85. or p.y>810. or mw.grove(p.x,p.z)>.35:
		return false
	for dx in [-8,8]:
		for dz in [-6,6]:
			var x := p.x+float(dx)
			var z := p.z+float(dz)
			if absf(mw.height(x,z)-p.y)>3. or mw.grove(x,z)>.4:
				return false
	return true

func _lane(mw: Node3D, centre: Vector3, east: Vector3, x: float, z: float) -> Vector3:
	var v := centre+x*east+(z+6.*sin(x/45.))*east.cross(Vector3.UP)
	v.y = mw.height(v.x,v.z)
	return v

func _hamlet(mw: Node3D, o: Vector3, along: Vector3, angle: float, lots: Array[Vector3]) -> void:
	var k := AirfieldKit.new()
	var crowns := PackedVector3Array()
	var style := rng.randi_range(0,2)
	for lot in lots:
		houses.append(lot)
		var yaw := angle + rng.randf_range(-.1,.1)
		var paint: Color = ROOFS[style] if rng.randf()<.55 else ROOFS[rng.randi()%4]
		if _home:
			paint = ROOFS[0] if rng.randf()<.7 else ROOFS[2] # all red
		_cottage(k,lot-o,yaw,paint,(lots.size()>8 or _home) and lot==lots[lots.size()/2])
	for side in [-1,1]:
		for j in range(-12,13):
			if rng.randf()<.38:
				continue
			var t := _lane(mw,o,along,9.*j,side*rng.randf_range(30,42))
			if t.y>85. and absf(t.y-o.y)<20:
				crowns.append(t-o)
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	for i in range(-38,39):
		var a := _lane(mw,o,along,i*4.,-2.5)-o
		var b := _lane(mw,o,along,i*4.,2.5)-o
		if i > -38:
			k.quad(prev_a,prev_b,b,a,Color("d4b17b"),.22)
		prev_a = a
		prev_b = b
	var built := MeshInstance3D.new()
	built.mesh = k.commit()
	built.material_override = walls
	built.position = o
	built.visibility_range_end = 5700.
	built.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(built)
	if crowns.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = crowns.size()
	for i in crowns.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,crowns[i]))
		batch.set_instance_custom_data(i,Color(rng.randf_range(6,10),.25,rng.randf(),1))
	var orchard := MultiMeshInstance3D.new()
	orchard.multimesh = batch
	orchard.material_override = trees
	orchard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orchard.extra_cull_margin = 12.
	orchard.visibility_range_end = 3800.
	built.add_child(orchard)

## A cottage at real size (the planes are ~9.3 m long): 8-12 x 7-9 m,
## walls 3-4.5 m, the ridge 3.5-4.5 m over them; the church (Pelmen's
## village, the bigger hamlets): a 6 m tower 22 m high, the spire to ~34 m.
func _cottage(k: AirfieldKit, p: Vector3, yaw: float, paint: Color, tower: bool) -> void:
	var b := Basis(Vector3.UP,yaw)
	var wall: Color = WALLS[rng.randi()%3]
	var w := rng.randf_range(4.,6.) # half-length
	var d := rng.randf_range(3.5,4.5) # half-depth
	var h := rng.randf_range(3.,4.5) # eaves
	var rise := rng.randf_range(3.5,4.5) # the ridge over the eaves
	# (the plinth reaches 8 m down: a house on a slope stands on it, not in the air)
	k.box(p-Vector3.UP*8.,Vector3(w,(h+8.)*.5,d),wall,k.PLAIN,yaw)
	var ridge := p+Vector3.UP*(h+rise)
	for side in [-1,1]:
		var eave := p+b*Vector3(0,h-.3,side*(d+.6))
		var span := b.x*(w+.5)
		k.quad(eave-span,eave+span,ridge+span,ridge-span,paint,k.ROOF)
		var face := p+b*Vector3(side*w,h,0)
		k.tri(face-b.z*d,face+b.z*d,face+Vector3.UP*rise,wall,k.PLAIN)
		var front := p+b.z*float(side)*(d+.06)
		for x in [-.55,0.,.55]:
			var a := front+b.x*(float(x)*w-.5)+Vector3.UP*1.
			k.quad(a,a+b.x*1.,a+b.x*1.+Vector3.UP*1.3,a+Vector3.UP*1.3,SLATE,k.GLASS)
		k.beam(eave-span,eave+span,.15,OAK)
	if tower:
		k.box(p,Vector3(3,11,3),wall,k.PLAIN,yaw)
		for i in 4:
			var u := b*Vector3(3.4,22.,3.4).rotated(Vector3.UP,i*PI/2.)
			var v := b*Vector3(3.4,22.,3.4).rotated(Vector3.UP,(i+1)*PI/2.)
			k.tri(p+u,p+v,p+Vector3.UP*34.,SLATE,k.ROOF)
	else:
		k.box(p+b*Vector3(.46*w,h+rise*.5,d*.35),Vector3(.4,rise*.5+.6,.4),OAK,k.PLAIN,yaw)
