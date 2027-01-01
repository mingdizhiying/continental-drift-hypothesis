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

func run() -> void:
	root.size = Vector2i(1440,960)
	var game = load("res://scenes/main.tscn").instantiate()
	game.initial_seed = 2
	game.play_prologue = false
	root.add_child(game)
	var map = game.get_node("%WorldMap")
	var play = game.get_node("%PlayTour")
	game.get_node("%FastMode").button_pressed = true
	for i in 60:
		await game.perform("forge" if i<2 else "observe")
		if game.state.turn!=i+1:
			check(false,"Failed to reach ending")
			quit(1)
			return
		game.get_node("%EchoDialog").get_ok_button().pressed.emit()
		await process_frame
	for i in 5:
		await process_frame
	var saved = game.state.duplicate(true)
	check(map.replay.traces.size()==6 and map.replay.traces.ember.first==1,"Missing voyage")
	for c in game.state.cities:
		var trail = map.replay.traces[c.id]
		check(trail.points.size()==61 and trail.points[-1].distance_to(map.views[c.id].position)<0.01,"Wrong end point")
	await capture("ending")
	play.pressed.emit()
	game._process(3.85)
	await process_frame
	play.pressed.emit()
	var t = map.replay.cursor
	await process_frame
	check(map.frame_rect().has_point(map.origin+map.replay.traces.ember.points[0]*map.world_scale),"Track origin outside frame")
	check(not game.touring and t==map.replay.cursor and t>0 and t<60,"Pause")
	check(game.get_node("%LocalHistory").text.contains("初抵那天"),"First letter missing")
	await capture("pause")
	play.pressed.emit()
	var seen = []
	for i in 6:
		seen.append(game.selected)
		game._process(6.6)
	check(seen==game.state.visited and not game.touring and map.auto_fit and game.state==saved,"Tour order or state")
	play.pressed.emit()
	game.select_city("grove")
	check(not game.touring and game.selected=="grove","Manual city override")
	play.pressed.emit()
	game.reset_world()
	check(not game.touring and map.replay.traces.is_empty() and not map.replay.visible,"Reset leaked previous timeline")
	game.queue_free()
	await process_frame
	for reason in failures:
		push_error(reason)
	if failures.is_empty():
		print("PASS: six historical traces, final letters, pause, tour order, manual camera, reset.")
	quit(0 if failures.is_empty() else 1)
