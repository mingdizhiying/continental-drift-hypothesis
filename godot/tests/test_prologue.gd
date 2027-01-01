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

func key(code: Key) -> void:
	var press = InputEventKey.new()
	press.keycode = code
	press.pressed = true
	root.push_input(press,true)
	press.pressed = false
	root.push_input(press,true)

func run() -> void:
	root.size = Vector2i(1440,960)
	var game = load("res://scenes/main.tscn").instantiate()
	game.initial_seed = 123
	root.add_child(game)
	for i in 5:
		await process_frame
	var intro = game.get_node("%Prologue")
	var book = intro.get_node("Book")
	var icon = game.get_node("%BookIcon")
	var dialog = game.get_node("%RulesDialog")
	var initial = game.state.duplicate(true)
	check(intro.visible and game.busy and game.get_node("%WorldMap").locked,"Missing prologue lock")
	check(icon.self_modulate.a == 0 and not book.visible,"Book appeared too soon")
	key(KEY_SPACE)
	await capture("night")
	click(icon.get_global_rect().get_center())
	check(intro.paused and intro.step == 1 and not dialog.visible,"Pointer leaked into the game")
	key(KEY_LEFT)
	check(intro.step == 0,"Back did not return to first frame")
	key(KEY_RIGHT)
	click(intro.get_node("Controls/Next").get_global_rect().get_center())
	check(intro.step == 2 and book.visible and book.texture == icon.texture,"Wrong book at the mission")
	await capture("mission")
	key(KEY_ENTER)
	check(intro.step == 3,"Page turn failed")
	key(KEY_LEFT)
	check(intro.step == 2,"Back across pages failed")
	key(KEY_SPACE)
	for i in 168:
		intro._process(0.1)
	check(intro.step == 5 and not intro.flying,"Automatic advance failed")
	await capture("promise")
	for i in 70:
		if intro.flying:
			break
		intro._process(0.1)
	check(intro.flying,"Automatic departure failed")
	for i in 8:
		intro._process(0.1)
	await capture("book")
	for i in 5:
		intro._process(0.1)
	await capture("flight")
	for i in 10:
		if intro.visible:
			intro._process(0.1)
	check(not intro.visible and not game.busy and not game.get_node("%WorldMap").locked,"World locked after intro")
	check(icon.self_modulate.a == 1 and book.get_global_rect().get_center().distance_to(icon.get_global_rect().get_center())<1,"Book missed button")
	check(game.state == initial,"Opening changed the world")
	await capture("play")
	click(icon.get_global_rect().get_center())
	for i in 4:
		await process_frame
	check(dialog.visible and dialog.get_node("Content").text.contains("混沌与屏障"),"Missing glossary")
	await capture("guide")
	game.page_button.pressed.emit()
	check(dialog.get_node("Content").text.contains("街巷守望"),"Missing rules")
	game.page_button.pressed.emit()
	check(game.reading_index,"Failed to return to glossary")
	dialog.custom_action.emit("replay")
	await process_frame
	check(intro.visible and not dialog.visible and intro.step == 0,"Replay missing")
	key(KEY_ESCAPE)
	check(intro.flying,"Skip must keep the flight")
	for i in 22:
		if intro.visible:
			intro._process(0.1)
	check(not intro.visible and game.state == initial,"Replay or skip changed gameplay")
	game.reset_world()
	check(not intro.visible,"Reset should go straight to the map")
	game.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	print("Godot: prologue and codex ", "passed" if failures.is_empty() else "failed")
	quit(0 if failures.is_empty() else 1)
