extends Node3D
## Painted scenery at the named MAP_SPEC sites. All positions are anchored
## to map_points.json. Static, batched by place, no per-frame script work.
## The four existing campaign crossings and their damage states are separate.
const PLASTER := Color("ffe5ae")
const TILE := Color("e45622")
const STONE := Color("a78f79")
const HONEY := Color("d9bd91")
const COPPER := Color("347579")
const GLASS := Color("214057")
const OAK := Color("71503c")
const GOLD := Color("ffc244")
const GRASS := Color("8ec447")
const IRON := Color("304455")
const ASPHALT := Color("536369")
const WHEAT := Color("d3ac78")
const BATCHES := ["krota","vels","transport_field","factory","convoy","stone_tooth",
		"citadel","harbour","capital","airfield","wolf_ravine"]
var origins := {}
var runways := {}
var batches := {}
var triangles := 0
var mw: Node3D
var centre: Vector3
var k: AirfieldKit
var mats := ShaderMaterial.new()
var river := ShaderMaterial.new()
## painted tree crowns of the current batch (alpine_grove, like the capital's)
var tree_spots: Array[Vector3] = []

func build(world: Node3D) -> void:
	mw = world
	mats.shader = preload("res://shaders/valley_life.gdshader")
	river.shader = preload("res://shaders/alpine_rill.gdshader")
	for item in MapGrid.points():
		var p := MapGrid.to_world(item.grid,32000.)
		origins[item.id] = Vector3(p.x,0.,p.y)
	for id: String in BATCHES:
		centre = origins[id]
		k = AirfieldKit.new()
		match id:
			"krota": _field(id,4,488.,COPPER)
			"vels": _field(id,3,530.,TILE)
			"transport_field": _field(id,2,440.,Color("dc7132"))
			"factory": _mill()
			"convoy": _posthouse()
			"stone_tooth": _observatory()
			"citadel": _lanterns()
			"harbour": _fish_market()
			"capital": _canal()
			"airfield": _aeroclub()
			"wolf_ravine": _gully_road()
		_finish(id,mats,7200. if id in ["citadel","factory","wolf_ravine"] else 5200.)

	_siver_arch()

func _finish(id: String, material: Material, limit: float) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = id
	mesh.mesh = k.commit()
	mesh.position = centre
	mesh.material_override = material
	mesh.visibility_range_end = limit
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	triangles += k.tris()
	batches[id] = mesh
	if not tree_spots.is_empty():
		_grove(id, limit)
	tree_spots.clear()

func _grove(id: String, limit: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = tree_spots.size()
	for i in tree_spots.size():
		var size := rng.randf_range(0.6,1.1)
		var b := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
		mm.set_instance_transform(i,Transform3D(b,tree_spots[i]-Vector3.UP))
		mm.set_instance_custom_data(i,Color(45*size, 0.8 if i%4==0 else 0.2, size*0.78, 1))
	var grove := MultiMeshInstance3D.new()
	grove.name = id + "_trees"
	grove.multimesh = mm
	var canopy := ShaderMaterial.new()
	canopy.shader = preload("res://shaders/alpine_grove.gdshader")
	canopy.set_shader_parameter("crowns",load("res://assets/style/alpine_trees.png"))
	grove.material_override = canopy
	grove.position = centre
	grove.extra_cull_margin = 55
	grove.visibility_range_end = minf(limit, 4600.)
	grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grove)

func _pt(x: float,z: float,h := 0.) -> Vector3:
	return Vector3(x,mw.height(x+centre.x,z+centre.z)+h,z)

# Draped roads, grass strips and wheel ruts. Sample across the width too,
# so the surface follows the baked terrain through changes of grade.
func _strip(a: Vector2,b: Vector2,w: float,c: Color,lift := 1.05) -> void:
	var across := (b-a).normalized().orthogonal()*w
	var steps := maxi(1,ceili(a.distance_to(b)/18.))
	var lanes := maxi(1,ceili(w/11.))
	var prev := PackedVector3Array()
	for i in range(steps+1):
		var row := PackedVector3Array()
		for j in range(lanes+1):
			var v := a.lerp(b,float(i)/steps)+across*(2.*j/lanes-1.)
			row.append(_pt(v.x,v.y,lift))
			if j>0 and i>0:
				k.quad(prev[j-1],prev[j],row[j],row[j-1],c,.69)
		prev = row

func _flag(p: Vector3,col: Color) -> void:
	k.beam(p,p+Vector3.UP*35.,.56,IRON)
	for i in 5:
		var a := p+Vector3(i*4.,34.-.25*i,2.*sin(i*1.55))
		var b := p+Vector3((i+1)*4.,34.-.25*(i+1),2.*sin((i+1)*1.55))
		k.quad(a,b,b-Vector3.UP*9.,a-Vector3.UP*9.,col,k.PLAIN)

# Round corrugated roof with cream ribs, folding doors and roof lights.
func _shed(p: Vector3,roof: Color,opened: bool) -> void:
	k.box(p-Vector3.UP*6,Vector3(42,12,44),PLASTER)
	var o := p+Vector3.UP*18.
	for j in 14:
		var a := o+Vector3(cos(j*PI/14.)*43,sin(j*PI/14.)*29,0)
		var b := o+Vector3(cos((j+1)*PI/14.)*43,sin((j+1)*PI/14.)*29,0)
		var span := Vector3.BACK*46.
		k.quad(a-span,b-span,b+span,a+span,roof if j%2 else roof.lightened(.065),k.ROOF)
		for z in [-44.,44.]:
			var v := Vector3.BACK*float(z)
			k.tri(o+v,a+v,b+v,PLASTER,k.PLAIN)
		for z in [-46.,0.,46.]:
			var v := Vector3.BACK*float(z)
			k.beam(a+v,b+v,.84,PLASTER if z else STONE)
	k.box(p+Vector3(0,0,44.3),Vector3(34,14,1),IRON if opened else COPPER)
	for x in [-33.,33.]:
		k.box(p+Vector3(x,0,46),Vector3(4,14,.6),OAK)
	for i in range(-3,4):
		k.box(p+Vector3(i*7.5,30,44.8),Vector3(3.2,2.7,.45),GLASS,k.GLASS)
	if not opened:
		for i in range(-4,5):
			k.box(p+Vector3(6*i,0,45.5),Vector3(.36,14,.45),HONEY)

func _field(id: String,count: int,span: float,roof: Color) -> void:
	runways[id] = span
	var a := Vector2(-span,0.)
	var b := Vector2(span,0.)
	_strip(a,b,43.,GRASS)
	for side in [-1.,1.]:
		var off := Vector2(0.,float(side)*11.)
		_strip(a+off,b+off,3.3,Color("afba67"),1.73)
		for j in range(-4,5):
			var t := _pt(span*j/4.,float(side)*46.)
			k.box(t,Vector3(3,1.4,1.6),PLASTER,k.LAMP)
		for j in range(-2,3):
			var p := Vector2((span-29.)*float(side),j*13.)
			_strip(p-Vector2(15,0),p+Vector2(15,0),3.5,PLASTER,2.)
	_strip(Vector2(-300,-105),Vector2(310,-105),28.,WHEAT)
	for i in count:
		var x := (i-(count-1)*.5)*112.-65.
		_shed(_pt(x,-182.),roof if i else TILE,i%2==0)
		_strip(Vector2(x,-120),Vector2(x,-41),16.,WHEAT,1.37)
	var base := _pt(236.,-178.)
	k.box(base-Vector3.UP*5.,Vector3(22,20,23),PLASTER)
	k.box(base+Vector3.UP*35.,Vector3(26,2,27),IRON)
	k.box(base+Vector3.UP*39.,Vector3(21,6,21),GLASS,k.GLASS)
	k.box(base+Vector3.UP*51.,Vector3(24,2,24),roof,k.ROOF)
	_flag(base+Vector3.UP*55.,TILE)
	for i in 6:
		var x := -340.+i*125.
		var p := _pt(x,-276.)
		k.box(p-Vector3.UP*4.,Vector3(33,9,15),HONEY)
		k.box(p+Vector3.UP*14.,Vector3(35,1.5,16),COPPER,k.ROOF)

	if id != "transport_field":
		_borough(id=="krota")

# A small town on a winding street south of the field: houses of varied
# size and colour turned to the street, gardens with round trees between
# them; the clock tower (Krota) or customs tower (Vels) on the little square.
const WALLS := [Color("ffe5ae"), Color("f3d9b8"), Color("e8c9a0"), Color("d9cfc0"), Color("c9b49a")]
const ROOFS := [Color("e45622"), Color("c8643c"), Color("a8483a"), Color("347579"), Color("8a5a44"), Color("d27a3a")]

func _street_z(x: float) -> float:
	return 226. + 38.*sin(x/170.) + 14.*sin(x/61.+1.3)

func _borough(clock: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401 if clock else 7713
	var x := -430.
	var prev := Vector2(x,_street_z(x))
	while x < 430.:
		x += 30.
		var q := Vector2(x,_street_z(x))
		_strip(prev,q,8.,WHEAT)
		prev = q
	for side in [-1.,1.]:
		x = -410. + rng.randf_range(0.,30.)
		while x < 410.:
			var w := rng.randf_range(14.,23.)
			if absf(x) < 40.:
				x += 60.
				continue
			var tan := Vector2(1.,(_street_z(x+5.)-_street_z(x-5.))/10.).normalized()
			var yaw := -tan.angle()
			var off := rng.randf_range(36.,52.)
			var at := Vector2(x,_street_z(x)) + tan.orthogonal()*off*float(side)
			if rng.randf() < 0.22:
				_garden(at, rng)
			else:
				_cottage(at, yaw + (PI if side > 0. else 0.), w, rng.randf_range(11.,16.), rng.randf_range(15.,26.), WALLS[rng.randi()%WALLS.size()], ROOFS[rng.randi()%ROOFS.size()], rng)
				if rng.randf() < 0.55:
					_tree(at + tan.orthogonal()*float(side)*rng.randf_range(34.,48.) + tan*rng.randf_range(-20.,20.), rng)
			x += w*2. + rng.randf_range(14.,34.)
	# a few farmsteads further out among the fields
	for n in 7:
		var a := Vector2(rng.randf_range(-420.,420.), rng.randf_range(330.,470.))
		_cottage(a, rng.randf_range(-PI,PI), rng.randf_range(16.,22.), rng.randf_range(12.,15.), rng.randf_range(14.,19.), WALLS[rng.randi()%WALLS.size()], ROOFS[rng.randi()%ROOFS.size()], rng)
		for t in 2 + rng.randi()%3:
			_tree(a + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(35.,60.), rng)
	_square_tower(clock)

# One house: walls, a gable roof with eaves, windows, a door and a chimney,
# built along +x and turned to `yaw` about its centre.
func _cottage(at: Vector2, yaw: float, w: float, d: float, h: float, wall: Color, roof: Color, rng: RandomNumberGenerator) -> void:
	var start := k.v.size()
	var p := _pt(at.x,at.y)
	k.box(p-Vector3.UP*8.,Vector3(w,(h+8.)*.5,d),wall)
	var eave := p+Vector3.UP*h
	var apex := eave+Vector3.UP*(d*rng.randf_range(.7,1.05))
	var span := Vector3.RIGHT*(w+2.5)
	for sd in [-1.,1.]:
		var edge: Vector3 = eave+Vector3(0,-1.5,(d+3.5)*sd)
		k.quad(edge-span,edge+span,apex+span,apex-span,roof if sd < 0. else roof.darkened(.06),k.ROOF)
		var end: Vector3 = Vector3.RIGHT*w*sd
		k.tri(eave+end+Vector3.BACK*d,eave+end-Vector3.BACK*d,apex+end,wall,k.PLAIN)
		var cols := maxi(2,int(w/7.))
		for c in cols:
			var wx := w*((c+.5)*2./cols-1.)
			var wpos: Vector3 = p+Vector3(wx,h*.55,(d+.3)*sd)
			k.quad(wpos+Vector3(-2.6,-3.4,0),wpos+Vector3(2.6,-3.4,0),wpos+Vector3(2.6,3.4,0),wpos+Vector3(-2.6,3.4,0),GLASS,k.GLASS)
			k.box(wpos+Vector3(0,-4.2,.4*sd),Vector3(3.4,.5,.9),OAK)
	k.box(p+Vector3(w*.3,-2.,d+.4),Vector3(3.2,6.,.5),OAK)
	k.box(apex+Vector3(w*.45,-2.,d*.25),Vector3(2.2,7.,2.2),Color("9b5750"))
	var rot := Basis(Vector3.UP,yaw)
	for i in range(start,k.v.size()):
		k.v[i] = p+rot*(k.v[i]-p)

func _tree(at: Vector2, _rng: RandomNumberGenerator) -> void:
	tree_spots.append(_pt(at.x,at.y))

func _garden(at: Vector2, rng: RandomNumberGenerator) -> void:
	for t in 2 + rng.randi()%2:
		_tree(at + Vector2(rng.randf_range(-22.,22.),rng.randf_range(-18.,18.)), rng)

func _square_tower(clock: bool) -> void:
	var centrepiece := _pt(0.,_street_z(0.)+52.)
	k.box(centrepiece,Vector3(12.,41.,12.),HONEY)
	k.cyl(centrepiece+Vector3.UP*82.,18.,4.,8,IRON,k.PLAIN,COPPER,k.ROOF,45. if clock else 12.)
	if clock:
		var dial := centrepiece+Vector3(0,67,12.2)
		for i in 12:
			var a := Vector2.from_angle(i*TAU/12.)*8.
			var b := Vector2.from_angle((i+1)*TAU/12.)*8.
			k.tri(dial,dial+Vector3(a.x,a.y,0),dial+Vector3(b.x,b.y,0),PLASTER,k.PLAIN)
		k.beam(dial+Vector3.BACK,dial+Vector3(0,7,1),.65,IRON)
		k.beam(dial+Vector3.BACK,dial+Vector3(-4,2,1),.65,IRON)

# A terraced brick works, north-light roofs and tall banded chimneys.
func _mill() -> void:
	_strip(Vector2(-350,0),Vector2(360,0),18.,WHEAT)
	for col in range(-2,3):
		var x := col*137.
		for side in [-1.,1.]:
			var p := _pt(x,155.*float(side))
			k.box(p-Vector3.UP*19.,Vector3(56,31,112),Color("994e39"))
			for j in range(-3,4):
				var a := p+Vector3(0,43,j*32.+16.)
				var b := a+Vector3(0,16,-29)
				var v := Vector3.RIGHT*57.
				k.quad(a-v,a+v,b+v,b-v,[Color("a8483a"),Color("8a5a44"),Color("4f8584")][posmod(col,3)],k.ROOF)
				k.quad(b-v,b+v,b+v-Vector3.UP*16.,b-v-Vector3.UP*16.,Color("5d7a86"),k.GLASS)
				for sign_x in [-1.,1.]:
					var d := v*float(sign_x)
					k.tri(a+d,b+d,b+d-Vector3.UP*16.,HONEY,k.PLAIN)
					k.box(a+d+Vector3(0,-22,-16),Vector3(1.,7,10.),GLASS,k.GLASS)
			for j in range(-3,4):
				k.box(p+Vector3(14*j,19,-112*side),Vector3(5,8,1),GLASS,k.GLASS)
		if col%2 == 0:
			var foot := _pt(x,-318.,-8.)
			var high := 160. if col else 215.
			k.cyl(foot,24,31,12,STONE)
			k.cyl(foot,14,high,12,Color("a54930"))
			for j in 3:
				k.cyl(foot+Vector3.UP*(high-62.+j*23.),14.7,10,12,PLASTER)
			k.cyl(foot+Vector3.UP*high,16,5,12,IRON)
		else:
			for j in 3:
				k.cyl(_pt(x+(j-1)*44.,-321.,-10.),19.,62.,12,HONEY,k.PLAIN,COPPER,k.ROOF,12.)
	# stores along the yard: small gabled sheds, trees at the fence
	var rng := RandomNumberGenerator.new()
	rng.seed = 9061
	for i in 8:
		_cottage(Vector2(-245.+68*i,370.),PI*.5,rng.randf_range(13.,16.),rng.randf_range(22.,28.),rng.randf_range(12.,16.),[STONE,HONEY,Color("c9b49a")][i%3],ROOFS[(i*2+1)%ROOFS.size()],rng)
	for i in 10:
		_tree(Vector2(-330.+i*75.+rng.randf_range(-15.,15.),430.+rng.randf_range(-10.,10.)),rng)

func _posthouse() -> void:
	_strip(Vector2(-318.,0.),Vector2(250.,0.),15.,WHEAT)
	for i in range(-2,3):
		var p := _pt(i*81.,-78.)
		k.box(p-Vector3.UP*3.,Vector3(31,15,21),PLASTER)
		for side in [-1.,1.]:
			var a := p+Vector3(0,26,24.*float(side))
			var b := p+Vector3.UP*39.
			var w := Vector3.RIGHT*34.
			k.quad(a-w,a+w,b+w,b-w,TILE,k.ROOF)
			var end := Vector3.RIGHT*31.*float(side)
			k.tri(p+end+Vector3(0,26,-24),p+end+Vector3(0,26,24),b+end,HONEY,k.PLAIN)
		for j in [-17.,0.,17.]:
			k.box(p+Vector3(j,6,21),Vector3(5,6,1),GLASS,k.GLASS)
	for i in range(-2,3):
		k.cyl(_pt(i*52.,77.,-4.),19,46,10,STONE,k.PLAIN,COPPER,k.ROOF,10.)

func _observatory() -> void:
	# A copper dome and a cream gallery on Stone Tooth's summit.
	var p := _pt(0.,0.)
	k.cyl(p-Vector3.UP*475.,43,482,12,STONE)
	k.cyl(p+Vector3.UP*7.,46,5,12,IRON)
	k.cyl(p+Vector3.UP*12.,32,28,16,PLASTER)
	k.cyl(p+Vector3.UP*40.,35,8,16,COPPER,k.PLAIN,COPPER,k.ROOF,21.)
	for i in 12:
		var a := i*TAU/12.
		k.box(p+Vector3(cos(a)*32.,19.,sin(a)*32.),Vector3(1,6,4),GLASS,k.GLASS,-a)
	_flag(p+Vector3(38,12,0),TILE)

# Windward towers, steep copper roofs, a pair of fluted gate lanterns
# and brass pendants. The bench and its runway stay completely clear.
func _lanterns() -> void:
	for tower: Vector4 in [Vector4(-196,670,-409,24),Vector4(-58,670,-409,21),
			Vector4(96,694,-409,26),Vector4(263,670,-409,24),Vector4(24,742,-495,39)]:
		var p := Vector3(tower.x,tower.y,tower.z)
		var r := tower.w
		k.cyl(p,r,32,8,HONEY)
		for i in 8:
			var a := TAU*i/8.
			k.box(p+Vector3(cos(a)*r,5,sin(a)*r),Vector3(1,10,r*.15),GLASS,k.GLASS,-a)
		k.cyl(p+Vector3.UP*32.,r+5,4,8,IRON,k.PLAIN,COPPER,k.ROOF,2.25*r)
		if r<30.:
			k.cyl(p+Vector3.UP*(33.+2.25*r),2.6,8.,6,GOLD)
	for side in [-1.,1.]:
		var p := Vector3(76.*float(side),422.,-285.)
		k.cyl(p,14,104,8,STONE)
		k.cyl(p+Vector3.UP*104.,16,5,8,IRON)
		k.cyl(p+Vector3.UP*109.,11,17,8,GOLD,k.GLASS)
		k.cyl(p+Vector3.UP*126.,16,3,8,COPPER,k.PLAIN,COPPER,k.ROOF,21.)
		for i in 8:
			var a := i*TAU/8.
			k.cyl(p+Vector3(cos(a)*11,109,sin(a)*11),.9,17,4,IRON)
		var q := p+Vector3(0,89,15)
		k.box(q-Vector3.UP*56.,Vector3(7,28,.8),TILE)
		k.tri(q+Vector3(-7,-56,0),q+Vector3(7,-56,0),q-Vector3.UP*65.,TILE,k.PLAIN)
		k.box(q-Vector3.UP*9.+Vector3.BACK,Vector3(7,1,.4),GOLD)

func _fish_market() -> void:
	# North of the existing pier, away from the moving harbour lighters.
	for j in 6:
		var p := Vector3(219+j*36.,76.,-440.)
		var cloth: Color = [TILE,COPPER,Color("e2a12d")][j%3]
		for x in [-13.,13.]:
			for z in [-7.,7.]:
				k.box(p+Vector3(x,0,z),Vector3(.68,7,.68),OAK)
		for i in 7:
			var a := p+Vector3(i*4.-14.,16,-9.)
			var b := a+Vector3(0,-4.,19.)
			var u := Vector3.RIGHT*4.
			k.quad(a,a+u,b+u,b,PLASTER if i%2 else cloth,k.PLAIN)
			k.quad(b,b+u,b+u-Vector3.UP*2.,b-Vector3.UP*2.,PLASTER if i%2 else cloth,k.PLAIN)
		k.box(p,Vector3(13,2.4,6),OAK)
		for i in 4:
			k.box(p+Vector3(i*6.-9.,4.8,0),Vector3(2.7,1.4,4),HONEY if i%2 else GOLD)
	for i in 4:
		var p := Vector3(227.+54.*i,58.,-496.-(i%2)*7.)
		var paint := TILE if i%2 else COPPER
		k.box(p,Vector3(10,4,23),paint,k.PLAIN,0,HONEY)
		k.box(p+Vector3(0,8,10),Vector3(7,4,8),PLASTER)
		k.box(p+Vector3(0,16,10),Vector3(8,1,9),paint)
		k.box(p+Vector3(0,11,1),Vector3(5,1.8,.35),GLASS,k.GLASS)
		var mast := p+Vector3(0,8,-5)
		k.beam(mast,mast+Vector3.UP*54.,.7,OAK)
		k.tri(mast+Vector3.UP*52.,mast+Vector3(0,8,-17.),mast+Vector3.UP*6.,PLASTER,k.PLAIN)
		k.tri(mast+Vector3.UP*46.,mast+Vector3(14,18,21),mast+Vector3.UP*14.,paint,k.PLAIN)
		for sign_x in [-1.,1.]:
			var corner := p+Vector3(float(sign_x)*10,8,-23)
			var tip := p+Vector3(0,9,-36)
			k.tri(p+Vector3(0,8,-23),corner,tip,HONEY,k.PLAIN)
			k.tri(corner,tip,p+Vector3(0,0,-23),paint,k.PLAIN)
			k.beam(p+Vector3(float(sign_x)*9,8,23),Vector3(p.x+sign_x*15.,77.,-452),.35,OAK)

# A solid barrel vault with separate light and dark voussoirs and a
# walkable-looking parapet. Axis X; +Z faces the valley approach.
func _arch(deck: Vector3,r: float,rise: float,depth: float,rim: float) -> void:
	var v := Vector3.BACK*depth
	var top := deck-Vector3.UP*rim
	for i in 24:
		var a := PI*i/24.
		var b := PI*(i+1)/24.
		var p := top+Vector3(cos(a)*r,(sin(a)-1.)*rise,0)
		var q := top+Vector3(cos(b)*r,(sin(b)-1.)*rise,0)
		k.quad(p-v,p+v,q+v,q-v,STONE,k.PLAIN)
		for side in [-1.,1.]:
			var d := v*float(side)
			k.quad(p+d,q+d,Vector3(q.x,deck.y,q.z)+d,Vector3(p.x,deck.y,p.z)+d,HONEY,.94)
			d *= 1.04
			var pa := Vector3(cos(a),sin(a),0)*rim*.58
			var pb := Vector3(cos(b),sin(b),0)*rim*.58
			k.quad(p+d,q+d,q+d+pb,p+d+pa,HONEY.lightened(.13) if i%2 else STONE,k.PLAIN)
	k.box(deck-Vector3.UP*2.,Vector3(r+rim,1.2,depth+1.),STONE,k.PLAIN,0,WHEAT)
	for side in [-1.,1.]:
		var end := deck+Vector3(float(side)*(r+.5*rim),0,0)
		k.box(end-Vector3.UP*(rise+rim+40.),Vector3(rim*.54,(rise+rim+40.)*.5,depth+1.),STONE,.94)
		var at := deck+Vector3(0,0,float(side)*depth)
		var span := Vector3.RIGHT*(r+rim)
		k.beam(at-span+Vector3.UP*4.,at+span+Vector3.UP*4.,.8,IRON)
		for i in range(-6,7):
			k.box(at+span*i/6.,Vector3(.78,2.3,.78),STONE)

func _canal() -> void:
	# Local transport field on the clear eastern terrace. Its north-south
	# alignment leaves the suburb and the promenade to the west.
	_strip(Vector2(1050,-385),Vector2(1050,385),37.,GRASS)
	for side in [-1.,1.]:
		var x := 1050.+11.*float(side)
		_strip(Vector2(x,-381),Vector2(x,381),2.8,WHEAT,1.65)
		for j in range(-5,6):
			k.box(_pt(1050.+41.*float(side),j*74.),Vector3(1.6,1.3,3.),PLASTER,k.LAMP)
		var pad := _pt(1195.,float(side)*77.)
		var first := k.v.size()
		_shed(pad,TILE,true)
		for v in range(first,k.v.size()):
			k.v[v] = pad+(k.v[v]-pad).rotated(Vector3.UP,-PI/2.)
		_strip(Vector2(1088.,side*77.),Vector2(1154.,side*77.),16.,WHEAT)
	_flag(_pt(1174.,167.),TILE)
	# Capital._waterfront's channel, just downstream of the old town.
	var t := 58./320.
	var z := 1600.-7800.*t
	var x := -1440.+sin(t*22.)*206.+sin(t*45.)*79.
	_strip(Vector2(x+346.,z),Vector2(-1050.,193.),10.,WHEAT)
	_strip(Vector2(-1050.,193.),Vector2(-745.,187.),10.,WHEAT)
	_strip(Vector2(x-346.,z),Vector2(-2221.,456.),10.,WHEAT)
	var deck := _pt(x,z,37.)
	for i in range(-2,3):
		_arch(deck+Vector3.RIGHT*(i*68.),31.,22.,12.,3.)
	for side in [-1.,1.]:
		var p := deck+Vector3(float(side)*170.,0,0)
		var q := _pt(x+float(side)*346.,z,1.7)
		var w := Vector3.BACK*12.
		k.quad(p-w,p+w,q+w,q-w,WHEAT,k.PLAIN)
		for sign_z in [-1.,1.]:
			var d := w*float(sign_z)
			k.quad(p+d,q+d,q+d-Vector3.UP*9.,p+d-Vector3.UP*50.,STONE,.94)
			var foot := p+d*1.6
			k.cyl(foot-Vector3.UP*54.,10.,92.,8,HONEY)
			k.cyl(foot+Vector3.UP*38.,12.,2.,8,STONE,k.PLAIN,TILE,k.ROOF,23.)
			k.box(foot+Vector3(0,18,10),Vector3(2,5,.5),GLASS,k.GLASS)

func _aeroclub() -> void:
	# Follow the southern edge of the meadow, outside the existing runway,
	# taxiway, apron and vehicle circuit.
	var prev := _pt(-555.,307.)
	for i in range(1,65):
		var x := -555.+18.*i
		var p := _pt(x,307.+9.*sin(i*.18))
		if i%17 != 0:
			k.box(p-Vector3.UP*1.,Vector3(.66,3.5,.66),OAK)
			for y in [2.,4.6]:
				var up := Vector3.UP*float(y)
				k.beam(prev+up,p+up,.43,HONEY)
		prev = p
	for i in range(-2,3):
		var p := _pt(-273.+i*83.,443.+28.*sin(i*2.),-4.)
		k.box(p,Vector3(32,12,16),PLASTER)
		k.box(p+Vector3.UP*24.,Vector3(34,2,18),TILE,k.ROOF)
		for j in [-22.,-10.,10.,22.]:
			k.box(p+Vector3(j,10,-16),Vector3(3,4,.5),GLASS,k.GLASS)
	_strip(Vector2(-570,378),Vector2(300,398),8.,WHEAT)
	_flag(_pt(125.,397.),TILE)
	var stream := AirfieldKit.new()
	for i in range(-53,72):
		var x := float(i)*11.
		var p := Vector2(x,590.+53.*sin(x*.007)+.096*x)
		var q := Vector2(x+11.,590.+53.*sin((x+11.)*.007)+.096*(x+11.))
		var taper := smoothstep(-54.,-45.,i)*(1.-smoothstep(62.,73.,i))
		_rill(stream,p,q,(21.+5.*sin(x*.016))*taper,float(i)*11.,0.)
	var build := k
	k = stream
	_finish("alpine_brook",river,4200.)
	k = build
	for x in [-408.,216.]:
		var z := 590.+53.*sin(float(x)*.007)+.096*float(x)
		var p := _pt(x,z,5.)
		k.box(p,Vector3(8,1.35,42),OAK)
		for side in [-1.,1.]:
			for off in [-27.,27.]:
				k.box(p+Vector3(side*7.,-19.,off),Vector3(1.1,13.,1.1),OAK)
			var bar := p+Vector3(side*7.,7,0)
			k.beam(bar-Vector3.BACK*42.,bar+Vector3.BACK*42.,.6,HONEY)

func _rill(mesh: AirfieldKit,a: Vector2,b: Vector2,width: float,v: float,fall: float) -> void:
	# The same cross section on either side of each joint avoids slits
	# when a brook bends sharply.
	var across := Vector2.DOWN if absf(b.x-a.x)>absf(b.y-a.y) else Vector2.RIGHT
	for j in range(-4,4):
		var u := j/4.
		var w := (j+1)/4.
		var p := a+across*width*u
		var q := a+across*width*w
		var r := b+across*width*w
		var s := b+across*width*u
		var flow := v+a.distance_to(b)
		mesh.quad(_pt(p.x,p.y,1.65),_pt(q.x,q.y,1.65),_pt(r.x,r.y,1.65),_pt(s.x,s.y,1.65),
				Color(fall,0,0),mesh.PLAIN,Vector2(u,v),Vector2(w,v),Vector2(w,flow),Vector2(u,flow))

func _gully_road() -> void:
	# MAP_SPEC 10: the Wolf Ravine is dry. A winding track and a return
	# over the stone arch; the river arches belong farther east.
	for i in range(-25,21):
		var z := i*15.
		var x := 100.*smoothstep(-36.,277.,-z)
		_strip(Vector2(x,z),Vector2(100.*smoothstep(-36.,277.,-z-15.),z+15.),10.,WHEAT,2.)

	# The stone arch spans the ravine from wall to wall. The old ranges are
	# gone for now (tools/soften_ridges.gd): the gully is shallow, so the
	# arch waits for the new gorge (mountains stage: rocks and gorges).
	var deck := maxf(_pt(-158.,0.).y,_pt(158.,0.).y)+15.
	if deck-_pt(0.,0.).y < 140.:
		return
	_arch(Vector3(0,deck,0),138.,112.,18.,21.)
	for side in [-1.,1.]:
		var p := Vector3(158.*float(side),deck,0)
		var q := _pt(332.*float(side),0.,1.5)
		var d := Vector3.BACK*18.
		k.quad(p+d,p-d,q-d,q+d,WHEAT,k.PLAIN)
		for s in [-1.,1.]:
			var off := d*float(s)
			k.quad(p+off,q+off,q+off-Vector3.UP*67.,p+off-Vector3.UP*90.,STONE,.94)

func _siver_arch() -> void:
	# Beyond the three scenario bridges, where the Siver narrows between
	# the eastern cliffs. Keep a 990 m clear opening over the channel.
	centre = Vector3(28800.,0.,830.)
	k = AirfieldKit.new()
	var deck := Vector3(0.,410.,0.)
	_arch(deck,495.,287.,27.,46.)
	for side in [-1.,1.]:
		var abutment := deck+Vector3(541.*float(side),0,0)
		var v := Vector3.BACK*27.
		var end := deck+Vector3(1020.*float(side),0,0)
		k.quad(abutment-v,abutment+v,end+v,end-v,WHEAT,k.PLAIN)
		for sign_z in [-1.,1.]:
			var off := v*float(sign_z)
			k.quad(abutment+off,end+off,end+off-Vector3.UP*365.,abutment+off-Vector3.UP*365.,STONE,.94)
			k.beam(abutment+off+Vector3.UP*5.,end+off+Vector3.UP*5.,1.7,IRON)
		for j in 10:
			var p := abutment+Vector3(j*48.*float(side),0,0)
			k.box(p-Vector3.UP*360.,Vector3(6.,180.,31.),HONEY,.94)
			k.box(p,Vector3(7,3,30.),STONE)
		var lantern := abutment-Vector3.RIGHT*17.*float(side)
		for sign_z in [-1.,1.]:
			var p := lantern+Vector3.BACK*(26.*float(sign_z))
			k.cyl(p,9,31,8,HONEY)
			k.cyl(p+Vector3.UP*31.,7,10,8,GOLD,k.GLASS)
			k.cyl(p+Vector3.UP*41.,11,3,8,IRON,k.PLAIN,COPPER,k.ROOF,16.)
	# Slender second span, visible through the arch on the eastbound pass.
	var span := Vector3(3.,222.,-1510.)
	k.box(span,Vector3(960.,5.,13.),ASPHALT)
	for i in range(-3,4):
		var pier := span+Vector3(295.*i,-215.,0)
		k.box(pier,Vector3(14,108,17),STONE,.94)
		k.box(pier+Vector3.UP*202.,Vector3(22,6,20),HONEY)
	for side in [-1.,1.]:
		var off := span+Vector3(0,9,14.*float(side))
		k.beam(off+Vector3(-885,55,0),off+Vector3(885,55,0),3.5,IRON)
		for i in range(-15,15):
			var p := off+Vector3(i*59,0,0)
			k.beam(p,p+Vector3.UP*55.,2.6,IRON)
			k.beam(p+Vector3(0,(i&1)*55,0),p+Vector3(59,(1-(i&1))*55,0),2.3,COPPER)
	# Broken ledges and two turf shelves around the spring lines. In
	# bridge space, negative Z is the steep approach from upstream.
	for side in [-1.,1.]:
		for j in range(12):
			var p := Vector3(float(side)*(586.+39.*sin(j*2.)),42.,37.+j*29.)
			var rise := 39.+38.*(.5+.5*cos(j*2.1))
			if j in [5,6,7]:
				rise += 88.+13.*float(side)
			var slate := Color("54617a") if j%2 else Color("728089")
			k.cyl(p,54.+9.*cos(j),rise,7,slate,k.PLAIN,Color("5a9234"),k.PLAIN,9.)
			for i in 3:
				var foothold := p+Vector3(float(side)*(i*17.-77.),0.,sin(i*7.+j)*19.)
				k.cyl(foothold,21.,21.+12.*sin(i*4.+j),6,slate,k.PLAIN,STONE,k.PLAIN,6.)
	_finish("siver_gates",mats,9500.)
	batches["siver_gates"].rotation.y = -PI/2.
	k = AirfieldKit.new()
	for side in [-1.,1.]:
		for i in range(53):
			var z := (1020.-i*8.)*float(side)
			var a := Vector2(-211.+13.*sin(z*.025),z)
			var b := Vector2(-211.+13.*sin((z-8.*float(side))*.025),z-8.*float(side))
			_rill(k,a,b,27.,i*8.,1.)
		# Down the rock apron in staggered, widening ribbons, dissolving
		# into a foam tongue just above the summer water.
		for lane in [-1.,0.,1.]:
			var x := -211.+float(lane)*18.
			var h := 206.+float(side)*13.-absf(lane)*15.
			var start := Vector3(x,h,588.*float(side))
			for i in 18:
				var t := float(i+1)/18.
				var end := Vector3(x+sin(t*4.),lerpf(h,62.,t*t),float(side)*(588.-108.*t))
				var w := Vector3.RIGHT*(8.+4.*t)
				k.quad(start-w,start+w,end+w,end-w,Color.RED,k.PLAIN,
					Vector2(-1,i*9),Vector2(1,i*9),Vector2(1,i*9+9),Vector2(-1,i*9+9))
				start = end
			var tail := start-Vector3(0,1.,84.*float(side))
			k.quad(start-Vector3.RIGHT*11.,start+Vector3.RIGHT*11.,tail+Vector3.RIGHT*19.,tail-Vector3.RIGHT*19.,
				Color(1.,1.,0.),k.PLAIN,Vector2(-1,0),Vector2(1,0),Vector2(1,84),Vector2(-1,84))
	_finish("siver_falls",river,5100.)
