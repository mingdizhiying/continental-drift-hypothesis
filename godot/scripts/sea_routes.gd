extends Node2D
## Draw in screen pixels so signals remain legible at archipelago scale.
const Relief = preload("res://scripts/island.gd")
const BLUE = Color("8ff4fd")
const RED = Color("ff8a65")
const GOLD = Color("ffd577")
const INK = Color("112b38")
var lanes = []
var signals = []
var time = 0.0
var elapsed = 0.0

func rebuild(map) -> void:
	lanes.clear()
	signals.clear()
	if not map.state.ended:
		var land = []
		for id in map.vision.full:
			var view = map.views[id]
			for plate in view.plates:
				var tile = PackedVector2Array()
				for p in plate.polygon:
					tile.append(view.position+p)
				land.append(tile)
		for pair in map.relations:
			if pair.type == "隔绝" or not WorldVision.pair_visible(map.state,map.vision,pair):
				continue
			var a = map.views[pair.a].position
			var b = map.views[pair.b].position
			if pair.type == "贸易":
				var path = shipping_lane(a,b,land)
				if path.size() > 1:
					lanes.append({"path":path,"a":pair.a,"b":pair.b})
				continue
			var anchor = (a+b)*0.5
			var largest = 0.0
			for polygon in pair.overlaps:
				var area = TerritoryRules.area(polygon)
				if area > largest:
					largest = area
					anchor = Vector2.ZERO
					for p in TerritoryRules.packed(polygon):
						anchor += Relief.project(p)/polygon.size()
			var target = ""
			if map.state.current in [pair.a,pair.b]:
				target = pair.b if pair.a==map.state.current else pair.a
			var text = WorldRules.city(map.state,pair.a).name+"与"+WorldRules.city(map.state,pair.b).name
			if pair.type == "冲突":
				var loss = WorldRules.conflict_loss(pair)
				text += "争夺物资\n按当前重叠，双方粮食−%d、安定−%d、繁荣−1。漂移后结算。" % [loss,loss]
				if target!="":
					text += "\n点击查看议和，尚不消耗行动力。"
			else:
				text += "休战至第%d轮（含），期间不争夺也不贸易。" % pair.truceUntil
			var row = 0
			for other in signals:
				if (anchor-other.point).length()*map.world_scale < 85:
					row = maxi(row,other.row+1)
			signals.append({"row":row,"type":pair.type,"target":target,"point":anchor,"text":text,"until":pair.get("truceUntil",0)})
	set_process(not (lanes.is_empty() and signals.is_empty()))
	queue_redraw()

# Search both sides of the two centers. Never consult a trade partner's
# undisclosed shoreline. Keep only the longest continuous stretch of water.
static func shipping_lane(a: Vector2,b: Vector2,land: Array) -> PackedVector2Array:
	var best = PackedVector2Array()
	var delta = b-a
	var normal = delta.orthogonal().normalized()
	for bend in [0,42,-42,84,-84,135,-135]:
		var run = PackedVector2Array()
		for i in 49:
			var t = i/48.0
			var p = a.lerp(b,t)+normal*(bend*4*t*(1-t))
			var dry = false
			for tile in land:
				if Geometry2D.is_point_in_polygon(p,tile):
					dry = true
					break
			if dry:
				run = PackedVector2Array()
				continue
			run.append(p)
			if run.size()>best.size():
				best = run
		if best.size()>=24 or (best.size()>5 and best[0].distance_to(best[-1])>64):
			break
	return best

func _process(delta: float) -> void:
	time += delta
	elapsed += delta
	if elapsed >= 1.0/30:
		elapsed = 0
		queue_redraw()

func position_of(point: Vector2) -> Vector2:
	return get_parent().origin+point*get_parent().world_scale

func badge_at(mark: Dictionary) -> Vector2:
	return position_of(mark.point)+Vector2(0,-33-25*mark.row)

func at(point: Vector2) -> Dictionary:
	if not visible or not get_parent().frame_rect().has_point(point):
		return {}
	for mark in signals:
		if get_parent().frame_rect().has_point(badge_at(mark)) and Rect2(badge_at(mark)-Vector2(42,12),Vector2(84,24)).has_point(point):
			return mark
	return {}

func _draw() -> void:
	var area = get_parent().frame_rect()
	for i in lanes.size():
		var path = lanes[i].path
		for j in range(0,path.size()-1,3):
			draw_line(position_of(path[j]),position_of(path[j+1]),Color("97efffc4"),1.9,true)
		var t = pingpong(time*0.16+0.32+i*0.43,1.0)
		var step = (0.12+t*0.76)*(path.size()-1)
		var n = floori(step)
		var p = position_of(path[n].lerp(path[n+1],step-n))
		var heading = (path[n+1]-path[n]).normalized()
		if fmod(time*0.16+0.32+i*0.43,2)>1:
			heading = -heading
		if area.has_point(p):
			skiff(p,heading)
	for mark in signals:
		var p = position_of(mark.point)
		var top = badge_at(mark)
		if not area.has_point(top):
			continue
		var peace = mark.type=="休战"
		var tint = GOLD if peace else RED
		var pulse = (sin(time*4)+1)*0.5
		draw_line(top,p,tint,1.3,true)
		draw_arc(p,10+pulse*6,0,TAU,32,Color(tint,0.9-pulse*0.55),2,true)
		draw_circle(p,10,INK)
		if peace:
			draw_line(p+Vector2(-3,6),p+Vector2(-3,-6),GOLD,1.6,true)
			draw_colored_polygon([p+Vector2(-3,-6),p+Vector2(6,-5+pulse*2),p+Vector2(5,1),p+Vector2(-3,0)],Color.WHITE)
		else:
			draw_rect(Rect2(p-Vector2(5,5),Vector2(10,10)),Color("b96438"))
			for side in [-1,1]:
				draw_line(p+Vector2(-4,4*side),p+Vector2(4,-4*side),GOLD,1.5,true)
				var q = p+Vector2(side*(13+4*pulse),0)
				draw_colored_polygon([q,q+Vector2(7*side,5),q+Vector2(7*side,-5)],RED)
		var caption = "休战至%d轮" % mark.until if peace else ("争夺 · 议和" if mark.target!="" else "争夺物资")
		draw_line(top-Vector2(31,0),top+Vector2(31,0),INK,24,true)
		for side in [-1,1]:
			draw_circle(top+Vector2(31*side,0),12,INK)
		draw_string(ThemeDB.fallback_font,top+Vector2(-43,5),caption,HORIZONTAL_ALIGNMENT_CENTER,86,14,tint)

func skiff(p: Vector2, heading: Vector2) -> void:
	p.y += sin(time*4)*1.3
	for i in 3:
		var q = p-heading*(10+i*5)
		var span = heading.orthogonal()*(3+i*2)
		draw_line(q-span,q+span,Color(BLUE,0.8-0.2*i),1.5,true)
	draw_colored_polygon([p+Vector2(-13,-4),p+Vector2(13,-4),p+Vector2(7,3),p+Vector2(-7,3)],INK)
	draw_line(p+Vector2(-11,-4),p+Vector2(11,-4),GOLD,2,true)
	draw_line(p+Vector2(0,-5),p+Vector2(0,-23),INK,2,true)
	draw_colored_polygon([p+Vector2(-1,-21),p+Vector2(-10,-6),p+Vector2(-1,-6)],Color("ffefca"))
	draw_colored_polygon([p+Vector2(1,-18),p+Vector2(9,-6),p+Vector2(1,-6)],BLUE)
