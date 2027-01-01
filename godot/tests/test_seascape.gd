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
		await create_timer(0.45).timeout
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
	var drawer = game.get_node("%SidePanel")
	var saved = game.state.duplicate(true)
	check(drawer.visible and map.size == game.size,"Map should fill the opening view")
	await capture("01-coast")
	var pointer = map.frame_rect().get_center()+Vector2(82,40)
	var before = (pointer-map.origin)/map.world_scale
	var zoom = map.world_scale
	mouse(pointer,MOUSE_BUTTON_WHEEL_UP,true)
	mouse(pointer,MOUSE_BUTTON_WHEEL_UP,false)
	check(map.world_scale>zoom and before.distance_to((pointer-map.origin)/map.world_scale)<0.002,"Wheel should zoom toward pointer")
	var start = map.origin
	mouse(pointer,MOUSE_BUTTON_LEFT,true)
	mouse(pointer+Vector2(46,18),0,false,Vector2(46,18))
	mouse(pointer+Vector2(46,18),MOUSE_BUTTON_LEFT,false)
	check(drawer.visible and (map.origin-start).distance_to(Vector2(46,18))<0.05,"Drag should pan without opening a city")
	click(map.views.ember.global_position)
	await process_frame
	check(drawer.visible and game.selected=="ember","Island click should focus city after pan and zoom")
	check(game.state==saved,"Camera input changed simulation")
	await capture("02-govern")
	click(game.get_node("%BeaconButton").get_global_rect().get_center())
	await process_frame
	check(map.vision.global and map.auto_fit,"Lighting should reveal and frame all cities")
	game.select_city("grove")
	await process_frame
	click(game.get_node("%ReturnCity").get_global_rect().get_center())
	click(game.get_node("%Overview").get_global_rect().get_center())
	for i in 4:
		await process_frame
	check(drawer.visible and not game.get_node("%Report").visible and game.selected == "ember","Return to city should dismiss only the report")
	for id in map.vision.full:
		check(map.frame_rect().has_point(map.views[id].global_position),"Overview cropped city: "+id)
	await capture("03-archipelago")
	click(game.get_node("%FocusCity").get_global_rect().get_center())
	check(map.views.ember.global_position.distance_to(map.frame_rect().get_center())<1,"Home button did not recenter")
	await capture("04-beacon")
	game.initial_seed = 34
	game.reset_world()
	await capture("05-new")
	if failures.is_empty():
		print("PASS: full map, pointer zoom, drag, island hit testing, persistent governance, full vision framing and home.")
	else:
		for failure in failures:
			printerr(failure)
	quit(0 if failures.is_empty() else 1)
