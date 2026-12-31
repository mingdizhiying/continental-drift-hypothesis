extends Control
signal negotiate(id: String)
signal zoom_changed
signal camera_input
var replay = preload("res://scripts/epilogue.gd").new()
var passage = preload("res://scripts/passage.gd").new()
var traffic = preload("res://scripts/sea_routes.gd").new()
signal pointing(target: String)
var envoy = preload("res://scripts/envoy.gd").new()
var tips = {}
var locked = false
signal landmark_selected(target: String)
signal city_selected(id: String)
const CITY_SCENE = preload("res://scenes/city_view.tscn")
const Relief = preload("res://scripts/island.gd")
const MAX_ZOOM = 8.0
const MIN_ZOOM = 0.65
var state: Dictionary = {}
var views: Dictionary = {}
var world_scale = 1.0
var origin = Vector2.ZERO
var animation: Tween
var relations: Array = []
var vision: Dictionary = {}
var frame_area: Control
var center = Vector2.ZERO
var auto_fit = true
var pressed_at = Vector2.ZERO
var dragging = false
var held_button = 0
var overlap_layer: Node2D

func _ready() -> void:
	add_child(replay)
	replay.z_index = 37
	add_child(passage)
	add_child(traffic)
	traffic.z_index = 22
	overlap_layer = Node2D.new()
	overlap_layer.name = "OverlapRegions"
	overlap_layer.z_index = 10
	$World.add_child(overlap_layer)
	resized.connect(reframe)
	mouse_exited.connect(func(): point_at(""))

func frame_rect() -> Rect2:
	if frame_area and frame_area.size.y > 5:
		return Rect2(frame_area.global_position-global_position,frame_area.size)
	return Rect2(Vector2.ZERO,size)

func focus_home() -> void:
	if state.is_empty():
		return
	zoom_city(state.current)

func zoom_city(id: String) -> void:
	if not vision.full.has(id):
		return
	auto_fit = false
	world_scale = zoom_level(id)
	locate(id)
	zoom_changed.emit()

func zoom_level(id: String) -> float:
	var bounds = Rect2(Vector2.ZERO,Vector2.ZERO)
	for tile in views[id].plates:
		for point in tile.polygon:
			bounds = bounds.expand(point)
	var room = frame_rect().size
	return clampf(minf((room.x-60)/(bounds.size.x+12),(room.y-64)/(bounds.size.y+45)), MIN_ZOOM, 3.35)

func locate(id: String) -> void:
	if vision.full.has(id):
		auto_fit = false
		var city = WorldRules.city(state,id)
		center = Relief.project(Vector2(city.x,city.y))
		reframe()

func overview() -> void:
	auto_fit = true
	reframe()
	zoom_changed.emit()

func reframe() -> void:
	if not is_node_ready() or state.is_empty():
		return
	var area = frame_rect()
	if auto_fit:
		var bounds = Rect2()
		var first = true
		for id in vision.full + vision.centers:
			var c = WorldRules.city(state,id)
			var point = Relief.project(Vector2(c.x,c.y))
			if first:
				bounds.position = point
				first = false
			bounds = bounds.expand(point)
			if vision.full.has(id):
				for tile in views[id].plates:
					for p in tile.polygon:
						bounds = bounds.expand(point+p)
		center = bounds.get_center()
		world_scale = clampf(minf((area.size.x-160)/maxf(1,bounds.size.x),(area.size.y-138)/maxf(1,bounds.size.y)),MIN_ZOOM,3.35)
	origin = area.get_center() - center * world_scale
	$World.position = origin
	$World.scale = Vector2.ONE * world_scale
	var mat: ShaderMaterial = $Ocean.material
	mat.set_shader_parameter("viewport",size)
	mat.set_shader_parameter("origin",origin)
	mat.set_shader_parameter("magnification",world_scale)
	mat.set_shader_parameter("mist",not vision.global)
	_refresh_layers()

func _refresh_layers() -> void:
	var islands = PackedVector2Array()
	var occupied: Array[Rect2] = []
	var footprints = {}
	var area = frame_rect()
	if state.ended:
		area.size.y -= 52
	for id in vision.full + vision.centers:
		var view = views[id]
		var point: Vector2 = view.position*world_scale+origin
		var bounds = Rect2(point,Vector2.ZERO)
		if vision.full.has(id):
			if id == state.current and not state.ended:
				var boat = point+view.relief.village.berth*world_scale
				occupied.append(Rect2(boat-Vector2(15,26)*world_scale,Vector2(30,36)*world_scale))
			islands.append(view.position)
			for tile in view.plates:
				for p in tile.polygon:
					bounds = bounds.expand(point+p*world_scale)
			bounds = bounds.grow_individual(0,(32 if view.relief.shield else 12)*world_scale,0,10*world_scale)
		else:
			view.get_node("Marker").scale = Vector2.ONE*1.2/world_scale
			view.get_node("Halo").scale = Vector2.ONE/world_scale
			bounds = bounds.grow(10)
		footprints[id] = bounds
		occupied.append(bounds)
	for id in vision.full + vision.centers:
		var view = views[id]
		var point: Vector2 = view.position*world_scale+origin
		var badge = view.get_node("LabelRoot")
		badge.scale = Vector2.ONE/world_scale
		badge.hide()
		if not area.has_point(point):
			continue
		var coast: Rect2 = footprints[id]
		var candidates = [Vector2(point.x,coast.end.y+28),Vector2(point.x,coast.position.y-52)]
		for shift in [0,-68,68,-136,136]:
			candidates.append(Vector2(coast.end.x+85,point.y+shift))
			candidates.append(Vector2(coast.position.x-85,point.y+shift))
		for candidate in candidates:
			var box = Rect2(candidate-Vector2(72,20),Vector2(144,69))
			if not area.encloses(box) or occupied.any(func(other): return box.intersects(other)):
				continue
			occupied.append(box)
			badge.show()
			view.set_label_offset((candidate-point)/world_scale)
			break
	replay.queue_redraw()
	traffic.queue_redraw()
	var count = islands.size()
	islands.resize(6)
	$Ocean.material.set_shader_parameter("islands",islands)
	$Ocean.material.set_shader_parameter("island_count",count)
	queue_redraw()

func zoom_at(factor: float, pointer = null) -> void:
	var pivot: Vector2 = frame_rect().get_center() if pointer == null else pointer
	var position_before = (pivot-origin)/world_scale
	auto_fit = false
	world_scale = clampf(world_scale*factor,MIN_ZOOM,MAX_ZOOM)
	center = position_before-(pivot-frame_rect().get_center())/world_scale
	reframe()
	zoom_changed.emit()

func landmark_at(point: Vector2) -> String:
	if state.ended or not frame_rect().has_point(point):
		return ""
	var view = views[state.current]
	var where = (point-origin)/world_scale
	for id in vision.full:
		if views[id].z_index > view.z_index and views[id].contains_point(where-views[id].position):
			return ""
	return view.relief.landmark_at(where-view.position)

func point_at(mark: String) -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if mark != "" else Control.CURSOR_MOVE
	tooltip_text = tips.get(mark,{"altar":"誓约圣坛 · 查看守护与律法","barrier":"圣光基座 · 查看修复与备料"}.get(mark,""))
	if mark in tips and (world_scale < 1.2 or views[state.current].z_index != 3):
		tooltip_text = "点击靠近本城，不耗行动力。\n" + tooltip_text
	pointing.emit(mark)

func _gui_input(event: InputEvent) -> void:
	if state.is_empty() or locked:
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			camera_input.emit()
			zoom_at(1.16 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.16,event.position)
			accept_event()
		elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				point_at("")
				pressed_at = event.position
				held_button = event.button_index
				dragging = false
			elif event.button_index == held_button:
				held_button = 0
				if not dragging and event.button_index == MOUSE_BUTTON_LEFT:
					var badge = traffic.at(event.position)
					if not badge.is_empty():
						if badge.type=="冲突" and badge.target!="":
							negotiate.emit(badge.target)
						accept_event()
						return
					var mark = landmark_at(event.position)
					if not mark.is_empty():
						landmark_selected.emit(mark)
						accept_event()
						return
					var hit = ""
					for id in vision.full:
						var view = views[id]
						if view.contains_point((event.position-origin)/world_scale-view.position):
							if hit.is_empty() or view.z_index>views[hit].z_index:
								hit = id
					if not hit.is_empty():
						city_selected.emit(hit)
			accept_event()
	elif event is InputEventMouseMotion and held_button == 0:
		var badge = traffic.at(event.position)
		if not badge.is_empty():
			point_at("")
			tooltip_text = badge.text
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if badge.type=="冲突" and badge.target!="" else Control.CURSOR_HELP
		else:
			point_at(landmark_at(event.position))
	elif event is InputEventMouseMotion and held_button != 0:
		if dragging or pressed_at.distance_to(event.position)>5:
			camera_input.emit()
			dragging = true
			auto_fit = false
			center -= event.relative/world_scale
			center = center.clamp(Vector2(-440,-60),Vector2(730,720))
			reframe()
			accept_event()

func update_world(s: Dictionary, selected: String, config: WorldConfig, animate: bool = true) -> void:
	var previous = vision
	var moved_home = not state.is_empty() and s.current != state.current
	var old_state = state
	if s.ended != state.get("ended",false) or (s.ended and not is_same(s,state)):
		replay.load_history(s)
	if s.ended:
		replay.show_city(selected)
	state = s
	var phase = WorldRules.phase(mini(60,s.turn+1))
	$Ocean.material.set_shader_parameter("chaos",1.0 if s.ended else phase * 0.26)
	$Ocean.material.set_shader_parameter("dusk",WorldRules.remaining(s) == 1)
	vision = WorldVision.visibility(s,config.fog_enabled)
	relations = WorldRules.connections(s)
	if animation:
		animation.kill()
	animation = null
	for i in s.cities.size():
		var c = s.cities[i]
		if not views.has(c.id):
			var node = CITY_SCENE.instantiate()
			$World.add_child(node)
			node.selected.connect(func(id): city_selected.emit(id))
			views[c.id] = node
		var view = views[c.id]
		var level = WorldVision.level(vision,c.id)
		view.configure(c,config.cities[i],i,c.id == s.current,c.id == selected)
		var details = WorldVision.details_allowed(s,c.id,config.fog_enabled)
		view.apply_vision(level,details)
		view.relief.set_atmosphere(c,details,WorldRules.phase(s.turn) if config.erosion_loss > 0 else 0,s.ended)
		if s.ended:
			view.get_node("LabelRoot/Status").text = CityEconomy.outcome(c,true).title
			view.get_node("LabelRoot/Status").modulate = Color("ffe391") if c.barrier >= 6 else Color("d8bae8")
		if details and not old_state.is_empty():
			var prior = WorldRules.city(old_state,c.id)
			if not prior.is_empty() and (c.barrier > prior.barrier or (c.oath != null and c.oath != prior.oath)):
				view.relief.celebrate()
		var destination = Relief.project(Vector2(c.x,c.y))
		if animate and not previous.is_empty() and previous.full.has(c.id) and level == "full" and view.position != destination:
			if not animation:
				animation = create_tween().set_parallel(true)
			animation.tween_property(view,"position",destination,0.42).set_trans(Tween.TRANS_SINE)
		else:
			view.position = destination
		view.z_index = 3 if c.id == selected else 1
	envoy.arrive_at(views[s.current])
	envoy.visible = not s.ended
	if locked:
		held_button = 0
		dragging = false
		point_at("")
	for child in overlap_layer.get_children():
		child.hide()
		child.queue_free()
	for pair in relations:
		if s.ended or not WorldVision.pair_visible(s,vision,pair) or not vision.full.has(pair.a) or not vision.full.has(pair.b):
			continue
		for polygon in pair.overlaps:
			var region = Polygon2D.new()
			var shape = PackedVector2Array()
			for p in TerritoryRules.packed(polygon):
				shape.append(Relief.project(p))
			region.polygon = shape
			region.color = Color("ffce569c") if pair.type == "休战" else Color("d74332af")
			overlap_layer.add_child(region)
	overlap_layer.visible = animation == null
	traffic.visible = animation == null
	if animation:
		animation.finished.connect(func():
			overlap_layer.show()
			traffic.rebuild(self)
			traffic.show()
			_refresh_layers())
	else:
		traffic.rebuild(self)
	if not previous.is_empty() and vision.global and not previous.global:
		overview()
	elif moved_home or (not previous.is_empty() and previous.global and not vision.global):
		overview()
	else:
		reframe()

func _process(_delta: float) -> void:
	if animation and animation.is_running():
		_refresh_layers()

func _draw() -> void:
	if state.is_empty():
		return
	for pair in relations:
		if state.ended or pair.type in ["隔绝","贸易"] or not WorldVision.pair_visible(state,vision,pair):
			continue
		var a: Vector2 = views[pair.a].position * world_scale + origin
		var b: Vector2 = views[pair.b].position * world_scale + origin
		var color = Color("ee8270") if pair.type == "冲突" else (Color("f2d68b") if pair.type == "休战" else Color("91e1fa"))
		draw_dashed_line(a,b,color,2.2,7,true)
	for id in vision.full + vision.centers:
		var view = views[id]
		var point: Vector2 = view.position*world_scale+origin
		if vision.global and not state.ended:
			var c = WorldRules.city(state,id)
			var start = origin+Relief.project(Vector2(c.origin.x,c.origin.y))*world_scale
			draw_dashed_line(start,point,Color("f2e5bc77"),1.0,4.0)
			draw_circle(start,2.3,Color("f2e5bc99"))
		if view.get_node("LabelRoot").visible and absf(view.get_node("LabelRoot").position.x)>0.1:
			draw_line(point,point+view.get_node("LabelRoot").position*world_scale,Color("fff1bb8a"),1.1,true)
