extends SceneTree
## Design study. Run godot --resolution 1280x720 --script tools/flight_styles.gd
## with an output directory after -- to export all three sample states.
## Otherwise switch with keys 1–3. No gameplay or saved settings are touched.

var panel := Study.new()

func _initialize():
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.get_cmdline_user_args().size():
		export_views.call_deferred()

func export_views():
	for i in 3:
		panel.style = i
		panel.queue_redraw()
		await RenderingServer.frame_post_draw
		var path := OS.get_cmdline_user_args()[0].path_join("flight-%d.png" % (i+1))
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
	quit()

class Study extends Control:
	const INK := Color("0d1925")
	const PAPER := Color("fff0cc")
	const COPPER := Color("e6ad64")
	const ICE := Color("8affe4")
	const SUN := Color("ffac4f")
	const WHITE := Color("f4faff")
	var style := 0
	var bg := ImageTexture.create_from_image(Image.load_from_file("res://docs/concepts/graphics/harbour.png"))
	var accent: Color

	func _input(event):
		if event is InputEventKey and event.pressed and event.keycode in [KEY_1,KEY_2,KEY_3]:
			style = event.keycode-KEY_1
			queue_redraw()

	func label(x,y,t,fs,col=WHITE,align=HORIZONTAL_ALIGNMENT_CENTER):
		var w := UI.width(t,fs)
		var offset := w/2 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0
		UI.text(self,Vector2(x-offset,y),t,fs,col,HORIZONTAL_ALIGNMENT_LEFT,-1,2 if style==1 else 0)

	func line(a,b,col,w=1):
		draw_line(a.round(),b.round(),col,w)

	func ring(p,r,col,w=1,from=0.0,to=TAU):
		draw_arc(p,r,from,to,96,col,w)

	func plate(x,y,w,h):
		var r := Rect2(x,y,w,h)
		if style==0:
			UI.panel(self,r,1,Color("221f20f5"),Color("96714b"))
			UI.frame(self,r.grow(-4),1,Color("675640"))
			for dx in [8,w-8]:
				for dy in [8,h-8]:
					var p := Vector2(x+dx,y+dy)
					draw_circle(p,2.4,COPPER)
					line(p-Vector2(1,1),p+Vector2(1,1),INK)
		elif style==1:
			draw_rect(r,Color("071f2ca8"))
			for p in [r.position,r.end]:
				var signum := 1 if p==r.position else -1
				line(p,p+Vector2(13,0)*signum,ICE,2)
				line(p,p+Vector2(0,9)*signum,ICE,2)
		else:
			draw_rect(r,Color("111e35f5"))
			draw_rect(Rect2(x,y,5,h),SUN)
			draw_rect(Rect2(x+5,y,w-5,2),Color("66748c"))

	func scope(p,r):
		if style==0:
			draw_circle(p,r+9,INK)
			ring(p,r+6,COPPER,3)
		draw_circle(p,r,Color("0a222ece") if style!=0 else Color("1f312d"))
		var grid := Color(accent,0.42)
		for f in [0.34,0.66,1.0]:
			ring(p,r*f,grid)
		for i in 36:
			var d := Vector2.RIGHT.rotated(TAU*i/36)
			line(p+d*r,p+d*(r-(7 if i%3==0 else 3)),accent)
			if i%9==0:
				line(p+d*15,p+d*r,grid)
		for i in 25:
			line(p,p+Vector2.RIGHT.rotated(-1.1-i*0.024)*r,Color(accent,0.23-i*0.009),2)
		UI.icon(self,p,0.92,"flight",WHITE)
		var waypoint: Vector2 = p+Vector2(0.38,-0.46)*r
		draw_polyline(PackedVector2Array([waypoint+Vector2(0,-6),waypoint+Vector2(6,0),waypoint+Vector2(0,6),waypoint+Vector2(-6,0),waypoint+Vector2(0,-6)]),SUN,2)
		draw_circle(p+Vector2(-0.49,0.28)*r,3,WHITE)
		draw_circle(p+Vector2(-0.35,0.43)*r,3,WHITE)

	func dial(p,value,unit,fraction):
		draw_circle(p,66,INK)
		ring(p,63,COPPER,3)
		ring(p,59,Color("806049"),2)
		draw_circle(p,56,Color("1c2529"))
		for i in 41:
			var d := Vector2.RIGHT.rotated(PI*(0.75+i*1.5/40))
			line(p+d*53,p+d*(42 if i%5==0 else 48),PAPER if i<36 else Color("ff6946"),2 if i%5==0 else 1)
		var needle := Vector2.RIGHT.rotated(PI*(0.75+fraction*1.5))
		line(p-needle*8,p+needle*46,Color("ff8253"),3)
		draw_circle(p,5,COPPER)
		label(p.x,p.y+27,value,22,PAPER)
		label(p.x,p.y+43,unit,11,COPPER)

	func radio(x,y):
		plate(x,y,342,72)
		draw_texture_rect(preload("res://assets/portraits/portrait_ded.png"),Rect2(x+13,y+8,56,56),false)
		label(x+81,y+26,"ДІД",14,accent,HORIZONTAL_ALIGNMENT_LEFT)
		for i in 18:
			var h := 2+absf(sin(i*1.27)*sin(i*0.37))*12
			draw_rect(Rect2(x+132+i*4,y+21-h/2,2,h),accent)
		label(x+81,y+51,"Бачу маяк. Тримай курс.",16,WHITE,HORIZONTAL_ALIGNMENT_LEFT)

	func hull(x,y,w):
		for i in 10:
			draw_rect(Rect2(x+i*w/10.0,y,w/10.0-3,9),accent if i<8 else Color("49505a"))

	func classic():
		plate(22,20,284,78)
		label(84,51,"КОРПУС",15,PAPER)
		hull(44,65,123)
		label(237,55,"02",26,COPPER)
		label(237,77,"ЗБИТО",12,PAPER)
		scope(Vector2(111,205),75)
		plate(432,18,416,66)
		label(640,45,"ПРОЛЕТІТИ НАД МАЯКОМ",19,PAPER)
		label(640,68,"1,8 КМ    •    02:14",15,COPPER)
		radio(469,98)
		plate(398,591,484,112)
		dial(Vector2(470,631),"482","КМ/Г",0.61)
		dial(Vector2(810,631),"320","М",0.36)
		label(640,622,"КУРС   045°",19,PAPER)
		line(Vector2(555,634),Vector2(725,634),COPPER)
		label(640,660,"1,2 G    •    82 %",17,COPPER)
		label(640,683,"ТЕПЛОВІ ПАСТКИ   3",12,PAPER)

	func glass():
		scope(Vector2(108,105),76)
		plate(25,206,171,54)
		label(109,230,"КОРПУС   80 %",15)
		hull(40,239,144)
		label(109,284,"ЗБИТО   02",15)
		for i in range(-16,17):
			var x := 640+i*15
			line(Vector2(x,26),Vector2(x,40 if i%5==0 else 32),ICE,2)
			if i%5==0:
				label(x,59,"%03d" % (45+i*2),14)
		draw_colored_polygon(PackedVector2Array([Vector2(631,12),Vector2(649,12),Vector2(640,23)]),SUN)
		label(640,95,"МАЯК   /   1,8 КМ   /   02:14",18)
		for side in [-1,1]:
			var x: int = 640+side*253
			for i in range(-10,11):
				line(Vector2(x,348+11*i),Vector2(x+side*(23 if i%5==0 else 10),348+11*i),Color(ICE,0.85),2)
			plate(x-53,325,106,46)
			label(x,357,"482" if side<0 else "320",27)
			label(x,309,"КМ/Г" if side<0 else "М",15,ICE)
			label(x,485,"1,2 G" if side<0 else "82 %",16)
		radio(469,622)
		label(644,606,"ПАСТКИ   3",14,ICE)

	func graphic():
		plate(22,21,330,92)
		draw_texture_rect(preload("res://assets/portraits/portrait_ded.png"),Rect2(36,31,72,72),false)
		label(123,53,"ДІД   /   02:14",15,SUN,HORIZONTAL_ALIGNMENT_LEFT)
		label(123,79,"Бачу маяк.",17,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		label(123,99,"Тримай курс.",17,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		plate(22,123,330,55)
		label(42,158,"КОРПУС",14,WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		hull(119,147,118)
		label(293,158,"02 ЗБИТО",14,SUN)
		for i in 2:
			var y := 202+77*i
			plate(22,y,151,68)
			UI.icon(self,Vector2(52,y+34),1.25,"speed" if i==0 else "alt",SUN)
			label(116,y+35,"482" if i==0 else "320",30)
			label(116,y+55,"КМ/Г" if i==0 else "М",13,SUN)
		plate(22,357,151,36)
		label(98,381,"1,2 G   /   82 %",15)
		draw_rect(Rect2(450,20,380,60),INK)
		draw_rect(Rect2(450,20,65,60),SUN)
		UI.icon(self,Vector2(482,50),1.45,"map",INK)
		label(660,46,"ПРОЛЕТІТИ НАД МАЯКОМ",18)
		label(660,68,"1,8 КМ    /    КУРС 045°",14,SUN)
		scope(Vector2(1124,182),76)
		plate(1027,272,169,38)
		label(1112,297,"ПАСТКИ    × 3",16)

	func _draw():
		draw_set_transform(Vector2.ZERO,0,size/Vector2(1280,720))
		draw_texture_rect(bg,Rect2(0,0,1280,720),false)
		accent = [COPPER,ICE,SUN][style]
		match style:
			0: classic()
			1: glass()
			2: graphic()
		controls()

	func controls():
		for i in 3:
			var x := 1070+68*i
			plate(x,20,55,50)
			UI.icon(self,Vector2(x+28,45),1.15,["map","view","pause"][i],accent)
		var stick := Vector2(130,582)
		draw_circle(stick,88,Color(INK,0.32))
		ring(stick,88,Color(accent,0.7),2)
		for i in 8:
			var d := Vector2.RIGHT.rotated(i*TAU/8)
			line(stick+d*86,stick+d*73,accent,2)
		var knob := stick+Vector2(14,-18)
		draw_circle(knob,35,Color(INK,0.7))
		ring(knob,33,accent,2)
		UI.icon(self,knob,1.3,"flight",WHITE)
		for i in 3:
			var p: Vector2 = [Vector2(974,619),Vector2(1085,511),Vector2(1148,411)][i]
			var r := 56 if i==0 else 44
			if style==2:
				plate(p.x-r,p.y-r,2*r,2*r)
			else:
				draw_circle(p,r,Color(INK,0.76 if style==0 else 0.41))
				ring(p,r,accent,2)
				if style==0:
					ring(p,r-5,Color(COPPER,0.5))
				else:
					ring(p,r-6,WHITE,3,-2.3,-0.85)
			if i==0:
				var c := p-Vector2(0,9)
				ring(c,18,WHITE,3)
				for j in 4:
					var d := Vector2.RIGHT.rotated(j*PI/2)
					line(c+d*11,c+d*27,WHITE,3)
				label(p.x,p.y+35,"300",18,accent)
			elif i==1:
				for dx in [-6,6]:
					var c := p+Vector2(dx,-9)
					line(c+Vector2(-8,9),c+Vector2(8,-9),WHITE,5)
				label(p.x,p.y+27,"04",17,accent)
			else:
				ring(p,18,WHITE,3,-0.4,4.7)
				line(p+Vector2(17,-7),p+Vector2(6,-6),WHITE,3)
				line(p+Vector2(17,-7),p+Vector2(21,3),WHITE,3)
		plate(1215,332,45,343)
		for i in 27:
			line(Vector2(1225,382+i*10),Vector2(1249 if i%5==0 else 1237,382+i*10),accent)
		label(1237,361,"82",17,accent)
		draw_rect(Rect2(1209,422,56,20),accent)
		line(Vector2(1218,432),Vector2(1256,432),INK,3)
