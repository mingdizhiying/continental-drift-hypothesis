extends Node2D
## Replay is read-only. Store one projected center per settled round, not
## one per record (an AI adjustment can add a second snapshot).
const Relief = preload("res://scripts/island.gd")
const GOLD = Color("ffe39c")
const SEA = Color("78decb")
const PURPLE = Color("d8b3f6")
const INK = Color("0c222df5")
var traces = {}
var active_id = ""
var cursor = 60.0

func load_history(state: Dictionary) -> void:
	traces.clear()
	active_id = ""
	visible = state.ended
	if not visible:
		return
	for c in state.cities:
		var points = PackedVector2Array()
		points.resize(state.turn+1)
		points[0] = Relief.project(Vector2(c.origin.x,c.origin.y))
		traces[c.id] = {"points":points,"first":0,"protected":0,"name":c.name,"lit":-1}
		if c.beacon!=null:
			traces[c.id].lit = c.beacon.litAt
	for entry in state.history:
		if entry.kind=="行动" and traces[entry.city].first==0:
			traces[entry.city].first = entry.turn
		if entry.kind in ["世界快照","AI后快照"]:
			for c in entry.cities:
				var trace = traces[c.id]
				trace.points[entry.turn] = Relief.project(Vector2(c.x,c.y))
				if trace.protected==0 and c.barrier>=6:
					trace.protected = entry.turn

func show_city(id: String, progress: float = 1.0) -> void:
	active_id = id
	cursor = progress*WorldRules.LIMIT
	queue_redraw()

func _draw() -> void:
	if not traces.has(active_id):
		return
	var map = get_parent()
	var trace = traces[active_id]
	var area = map.frame_rect()
	var points = trace.points
	var limit = mini(floori(cursor),points.size()-1)
	var tint = SEA if trace.protected>0 else PURPLE
	var head = points[limit].lerp(points[mini(limit+1,points.size()-1)],cursor-limit)
	var path = PackedVector2Array()
	for i in limit+1:
		var p = map.origin+points[i]*map.world_scale
		if path.is_empty() or p.distance_to(path[-1])>0.1:
			path.append(p)
	head = map.origin+head*map.world_scale
	if path[-1].distance_to(head)>0.1:
		path.append(head)
	var window = area.grow_individual(-4,-4,-4,-54)
	var corners = PackedVector2Array([window.position,Vector2(window.end.x,window.position.y),window.end,Vector2(window.position.x,window.end.y)])
	if path.size()>1:
		for visible_line in Geometry2D.intersect_polyline_with_polygon(path,corners):
			draw_polyline(visible_line,Color("112935cc"),4.5,true)
			draw_polyline(visible_line,GOLD,1.8,true)
	if window.has_point(path[0]):
		draw_arc(path[0],7,0,TAU,24,GOLD,2.2,true)
	if window.has_point(head):
		draw_circle(head,6,INK)
		draw_circle(head,4,GOLD)
	var x = area.position.x+16
	var y = area.end.y-13
	var width = area.size.x-32
	draw_rect(Rect2(x-12,y-37,width+24,50),INK)
	var title = "%s   ·   第 %02d 轮" % [trace.name,limit]
	var caption = "终潮衰败" if trace.protected==0 else "第 %d 轮屏障合拢" % trace.protected
	if trace.lit>=0:
		caption = "第 %d 轮点灯    ·    " % (trace.lit+1) + caption
	if trace.first:
		caption = "第 %d 轮初驻    ·    " % trace.first + caption
	draw_string(ThemeDB.fallback_font,Vector2(x,y-14),title,HORIZONTAL_ALIGNMENT_LEFT,width,15,GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(x,y-14),caption,HORIZONTAL_ALIGNMENT_RIGHT,width,15,tint)
	draw_line(Vector2(x,y),Vector2(x+width,y),Color("54737b"),2,true)
	draw_line(Vector2(x,y),Vector2(x+width*cursor/60,y),GOLD,2,true)
	for i in range(0,61,6):
		draw_circle(Vector2(x+width*i/60,y),2.5,Color("d7eada"))
	for turn in [trace.first,trace.protected]:
		if turn:
			draw_circle(Vector2(x+width*turn/60,y),4.5,SEA if turn==trace.protected else GOLD)
	draw_arc(Vector2(x+width*cursor/60,y),6,0,TAU,24,Color.WHITE,1.5,true)
