extends SceneTree
var failures: Array[String] = []
var output = ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			output = arg.trim_prefix("--screenshots=")
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures.append(reason)

func capture(name: String) -> void:
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(output)
		root.get_texture().get_image().save_png(output.path_join(name+".png"))

func mouse(point: Vector2, button: int, pressed: bool, delta = Vector2.ZERO) -> void:
	var move = InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	move.relative = delta
	root.push_input(move,true)
	if button:
		var event = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event,true)

func click(point: Vector2) -> void:
	mouse(point,MOUSE_BUTTON_LEFT,true)
	mouse(point,MOUSE_BUTTON_LEFT,false)

func run() -> void:
	root.size = Vector2i(1440,960)
	var game = load("res://scenes/main.tscn").instantiate()
	game.initial_seed = 123
	game.play_prologue = false
	root.add_child(game)
	for i in 5:
		await process_frame
	var map = game.get_node("%WorldMap")
	var sea = map.traffic
	var ports = [[350,300],[438,300],[186,300],[492,430],[900,460],[80,80]]
	for i in 6:
		var c = game.state.cities[i]
		c.x = float(ports[i][0])
		c.y = float(ports[i][1])
		c.territory = {"shape":"O","angle":0.0,"spin":0.0}
		c.vx = 0
		c.vy = 0
	game.render()
	map.overview()
	await process_frame
	var initial = game.state.duplicate(true)
	check(sea.signals.size()==1 and sea.signals[0].target=="grove","Conflict visibility")
	check(sea.lanes.size()==2 and sea.lanes.all(func(lane): return lane.a=="ember" and lane.b in ["tide","archive"]),"Trade through fog")
	var route = sea.lanes[0].path
	for point in route:
		for id in map.vision.full:
			var city = map.views[id]
			for plate in city.plates:
				check(not Geometry2D.is_point_in_polygon(point-city.position,plate.polygon),"Ship crossed visible land")
	await capture("conflict")
	var pos = sea.badge_at(sea.signals[0])
	mouse(pos,0,false)
	check(map.tooltip_text.contains("双方粮食−2"),"Wrong loss preview")
	click(pos)
	await process_frame
	var target = game.get_node("%DiplomacyTarget")
	check(game.state==initial and game.get_node("%Tabs").current_tab==2 and target.get_item_metadata(target.selected)=="grove","Marker did not preview diplomacy")
	game.get_node("%FastMode").button_pressed = true
	game.get_node("%MediateButton").pressed.emit()
	check(game.state.turn==1 and game.state.lastAction.cost.trade==8 and sea.signals[0].type=="休战","Truce not shown")
	var dialog = game.get_node("%EchoDialog")
	dialog.hide()
	await process_frame
	await capture("truce")
	for turn in range(2,5):
		await game.perform("observe")
		dialog.hide()
		await process_frame
		check(sea.signals[0].type==("休战" if turn<=3 else "冲突"),"Wrong ceasefire expiry")
	game.reset_world()
	check(sea.signals.is_empty(),"Old conflict retained")
	game.queue_free()
	await process_frame
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("PASS: sea lanes, fog, conflict forecast, direct diplomacy, expiry and reset.")
	quit(0 if failures.is_empty() else 1)
