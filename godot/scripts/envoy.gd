extends Node2D
## Only the presentation clock lives here. The city and turn belong to main.
var village
var stop = "dock"
var phase = ""
var hover = ""
var suggestion = ""
var path = Curve2D.new()
var progress = 0.0
var fast = false
const INK = Color("24364a")
const HONEY = Color("ffce56")
const IVORY = Color("fff1c4")

func arrive_at(view) -> void:
	if get_parent() != view:
		if get_parent():
			reparent(view,false)
		else:
			view.add_child(self)
		stop = "dock"
	village = view.relief.village
	z_index = 14
	queue_redraw()

func play(kind: String, seconds: float) -> void:
	phase = kind
	progress = 0
	while not fast and progress < 1.0:
		queue_redraw()
		await get_tree().process_frame
		progress += get_process_delta_time()/seconds
	phase = ""
	queue_redraw()

func walk(destination: String) -> void:
	if destination == stop:
		return
	path = village.road(stop,destination)
	if path.point_count > 1 and path.get_baked_length() > 1.0:
		await play("walk",clampf(path.get_baked_length()/145.0,0.3,1.05))
	stop = destination
	queue_redraw()

func _draw() -> void:
	if not village:
		return
	draw_ship(self,village.berth,village.offshore)
	var p: Vector2 = village.stops[stop]
	var stride = 0.0
	if phase == "walk":
		var length = path.get_baked_length()
		p = path.sample_baked(progress*length)
		stride = sin(progress*length*0.52)
		for i in range(int(progress*length)+5,int(length),6):
			draw_circle(path.sample_baked(i),1.12,IVORY)
	var key = hover if hover!="" else suggestion
	if phase=="work":
		key = stop
	if key in village.sites or key=="altar" or phase=="work":
		var target: Vector2 = village.sites.get(key,village.pier)
		if key=="altar":
			target = get_parent().relief.altar
		draw_set_transform(target,0,Vector2(1,0.56))
		draw_arc(Vector2.ZERO,11,0,TAU,40,INK,2.5,true)
		draw_arc(Vector2.ZERO,11,0,TAU,40,HONEY,1.5,true)
		draw_set_transform(Vector2.ZERO)
		if phase=="work":
			work(target)
		elif hover=="" and key==suggestion:
			var tip = target-Vector2(0,19)
			for width in [3.8,2.1]:
				draw_polyline([tip-Vector2(4,3),tip,tip+Vector2(4,-3)],INK if width>3 else HONEY,width,true)
	draw_set_transform(p,0,Vector2(1,0.4))
	draw_circle(Vector2.ZERO,5.2,Color("17294488"))
	draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		draw_line(p+Vector2(side,-4),p+Vector2(side*(1.5+stride),0),INK,2,true)
	p.y -= absf(stride)*1.4
	draw_colored_polygon([p+Vector2(-2,-10),p+Vector2(-6,-2),p+Vector2(4,-2),p+Vector2(2,-10)],INK)
	draw_colored_polygon([p+Vector2(-2,-10),p+Vector2(-4,-3),p+Vector2(3,-3),p+Vector2(1,-10)],Color("18b7c0"))
	draw_circle(p+Vector2(0,-12),5,INK)
	draw_circle(p+Vector2(0,-12),4.3,IVORY)
	draw_circle(p+Vector2(1,-11),3,INK)
	draw_circle(p+Vector2(1.8,-11.3),0.85,HONEY)
	draw_line(p+Vector2(-4,-8),p+Vector2(3,-8),HONEY,2,true)
	draw_line(p+Vector2(4,-1),p+Vector2(6,-12+stride),INK,1.2,true)
	draw_circle(p+Vector2(6,-12+stride),2,Color("fa872b"))
	draw_circle(p+Vector2(6,-12+stride),1.3,IVORY)

func work(p: Vector2) -> void:
	var tint = {"restore":Color("b3ff85"),"forest":Color("d09856"),"forge":Color("ff8c31"),"reveal":Color("abfaff"),"observe":IVORY}.get(stop,HONEY)
	var arc = sin(progress*PI)
	if stop == "forge" or stop == "forest":
		var hand = p+Vector2(7,-9)
		var head = hand+Vector2(-8,0).rotated(absf(sin(progress*TAU))*1.45)
		draw_line(hand,head,Color("794535"),2,true)
		draw_line(head-Vector2(0,3),head+Vector2(0,3),INK,4,true)
	for i in 10:
		var vector = Vector2.from_angle(i*TAU/10)
		var spot = p+vector*arc*12-Vector2(0,6+progress*16)
		draw_line(spot,spot+vector*3,Color(tint,arc),1.9,true)
		draw_circle(spot,arc*1.35,Color(IVORY,arc))

static func draw_ship(canvas: Node2D, p: Vector2, direction: Vector2, zoom: float = 1.0, roll: float = 0.0) -> void:
	canvas.draw_set_transform(p,roll,Vector2.ONE*zoom)
	for i in 3:
		canvas.draw_arc(Vector2(0,-3)-direction*i*5,11-i,0.48,2.66,24,Color(IVORY,0.55),1,true)
	canvas.draw_colored_polygon([Vector2(-13,-5),Vector2(14,-6),Vector2(6,2),Vector2(-8,2)],INK)
	canvas.draw_line(Vector2(-11,-4),Vector2(12,-5),HONEY,1.6,true)
	canvas.draw_line(Vector2(0,-5),Vector2(0,-24),INK,1.3,true)
	canvas.draw_colored_polygon([Vector2(-1,-22),Vector2(-10,-8),Vector2(-1,-7)],IVORY)
	canvas.draw_colored_polygon([Vector2(1,-20),Vector2(10,-8),Vector2(1,-8)],Color("e78a49"))
	canvas.draw_colored_polygon([Vector2(0,-25),Vector2(8,-23),Vector2(0,-21)],HONEY)
	canvas.draw_set_transform(Vector2.ZERO)
