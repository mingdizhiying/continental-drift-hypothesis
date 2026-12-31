extends Node2D
## Only the presentation clock lives here. The city and turn belong to main.
var village
var stop = "dock"
var phase = ""
var hover = ""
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
	path.clear_points()
	for point in village.route(stop,destination):
		# A stop can coincide with the road junction on a foreshortened tile.
		if path.point_count == 0 or path.get_point_position(path.point_count-1).distance_to(point)>0.01:
			path.add_point(point)
	if path.point_count > 1 and path.get_baked_length() > 1.0:
		await play("walk",clampf(path.get_baked_length()/145.0,0.3,1.05))
	stop = destination
	queue_redraw()

func _draw() -> void:
	if not village:
		return
	var sailing = phase in ["depart","arrive"]
	var distance = (progress if phase == "depart" else 1.0-progress) if sailing else 0.0
	boat(village.berth+village.offshore*distance*72,distance)
	if sailing:
		return
	var p: Vector2 = village.stops[stop]
	var stride = 0.0
	if phase == "walk":
		var length = path.get_baked_length()
		p = path.sample_baked(progress*length)
		stride = sin(progress*length*0.52)
		for i in range(int(progress*length)+5,int(length),6):
			draw_circle(path.sample_baked(i),1.12,IVORY)
	if hover in village.sites or phase=="work":
		var key = stop if phase=="work" else hover
		var target: Vector2 = village.sites.get(key,village.pier)
		draw_set_transform(target,0,Vector2(1,0.56))
		draw_arc(Vector2.ZERO,11,0,TAU,40,INK,2.5,true)
		draw_arc(Vector2.ZERO,11,0,TAU,40,HONEY,1.5,true)
		draw_set_transform(Vector2.ZERO)
		if phase=="work":
			work(target)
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

func boat(p: Vector2, distance: float) -> void:
	var alpha = minf(1,(1-distance)*3)
	draw_set_transform(p)
	for i in 3:
		draw_arc(Vector2(0,-3)-village.offshore*i*5,11-i,0.48,2.66,24,Color(IVORY,alpha*0.55),1,true)
	draw_colored_polygon([Vector2(-13,-5),Vector2(14,-6),Vector2(6,2),Vector2(-8,2)],Color(INK,alpha))
	draw_line(Vector2(-11,-4),Vector2(12,-5),Color(HONEY,alpha),1.6,true)
	draw_line(Vector2(0,-5),Vector2(0,-24),Color(INK,alpha),1.3,true)
	draw_colored_polygon([Vector2(-1,-22),Vector2(-10,-8),Vector2(-1,-7)],Color(IVORY,alpha))
	draw_colored_polygon([Vector2(1,-20),Vector2(10,-8),Vector2(1,-8)],Color("e78a49",alpha))
	draw_colored_polygon([Vector2(0,-25),Vector2(8,-23),Vector2(0,-21)],Color(HONEY,alpha))
	draw_set_transform(Vector2.ZERO)
