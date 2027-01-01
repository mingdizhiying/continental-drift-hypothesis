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

func check_layout(game, view) -> void:
	view.relief.set_atmosphere(game.state.cities[0],true,0,false)
	var c = game.state.cities[0].duplicate(true)
	for shape in TerritoryRules.SHAPES:
		for angle in range(0,360,15):
			c.territory.shape = shape
			c.territory.angle = angle
			view.configure(c,game.config.cities[0],0,true,true)
			var island = view.relief
			var village = island.village
			check(island.landmark_at(island.altar-Vector2(0,7))=="altar","Covered altar")
			for base in island.bases:
				check(island.landmark_at(base-Vector2(0,5))=="barrier","Covered ward")
			for key in village.sites:
				check(island.landmark_at(village.hit(key))==key,"Covered site "+key)
				for start in village.stops:
					var points = village.route(start,key)
					for i in range(1,points.size()):
						for step in [0.0,0.23,0.48,0.75,1.0]:
							var point = points[i-1].lerp(points[i],step)
							if not island.tiles.any(func(tile): return Geometry2D.is_point_in_polygon(point,tile)):
								check(false,"Crossed water on "+shape+" to "+key)
								return

func run() -> void:
	root.size = Vector2i(1440,960)
	var game = load("res://scenes/main.tscn").instantiate()
	game.initial_seed = 123
	game.play_prologue = false
	root.add_child(game)
	for i in 5:
		await process_frame
	var map = game.get_node("%WorldMap")
	var view = map.views.ember
	var actor = map.envoy
	var dialog = game.get_node("%EchoDialog")
	var fast = game.get_node("%FastMode")
	await capture("opening")
	map.focus_home()
	await process_frame
	var site = view.to_global(actor.village.hit("forge"))
	mouse(site,0,false)
	await process_frame
	check(actor.hover == "forge" and map.tooltip_text.contains("铆合铜盾护屏"),"Hover did not identify city task")
	await capture("harbour")
	var expected = game.rules.advance(game.state,"forge")
	click(site)
	check(game.busy and game.state.turn==0 and actor.phase=="walk","Click did not start a walk")
	click(site)
	game.perform("farm")
	game.reset_world()
	var shots = {}
	while game.busy:
		await process_frame
		if actor.progress>0.40 and actor.phase!="" and not shots.has(actor.phase):
			shots[actor.phase] = true
			await capture(actor.phase)
	check(shots.has("work") and actor.stop=="forge" and dialog.visible,"Missing work or letter")
	check(game.state==expected and game.letters.size()==1,"Animation or second click altered settlement")
	dialog.hide()
	await process_frame
	game.state.cities[0].trade = 0
	game.render()
	site = view.to_global(actor.village.hit("forge"))
	click(site)
	check(not game.busy and game.state.turn==1 and not dialog.visible,"Unaffordable map order accepted")
	game.reset_world()
	await process_frame
	game.get_node("%Actions/Farm").pressed.emit()
	check(game.busy,"Card bypassed envoy")
	fast.button_pressed = true
	for i in 3:
		await process_frame
	check(game.state.turn==1 and dialog.visible and actor.stop=="farm","Skipping in flight lost task")
	dialog.hide()
	for i in 4:
		await game.perform("observe")
		dialog.hide()
	fast.button_pressed = false
	game.perform("observe")
	while game.busy:
		await process_frame
		if actor.phase=="crossing":
			check(game.state.turn==5 and game.state.current=="ember" and map.passage.visible and not actor.visible,"Premature destination")
		if actor.phase in ["depart","crossing","arrive"] and actor.progress>0.33 and not shots.has(actor.phase):
			shots[actor.phase] = true
			await capture(actor.phase)
	check(shots.has("depart") and shots.has("crossing") and shots.has("arrive") and not map.passage.visible and game.state.turn==6,"Missing change of port")
	check(actor.stop=="dock" and actor.get_parent()==map.views[game.state.current] and game.state.current!="ember","Ship failed to arrive")
	dialog.hide()
	await process_frame
	await capture("landfall")
	fast.button_pressed = true
	var port = map.views[game.state.current]
	click(port.to_global(actor.village.hit("reveal")))
	check(game.state.turn==7 and port.relief.opened and dialog.visible,"Treasure did not stay open")
	dialog.hide()
	await process_frame
	click(port.to_global(actor.village.hit("reveal")))
	check(game.state.turn==7 and not dialog.visible,"Treasure paid twice")
	map.zoom_at(0.2)
	click(port.to_global(actor.village.hit("farm")))
	check(map.world_scale>=1.2 and game.state.turn==7,"Distant click spent a turn")
	game.reset_world()
	check(actor.stop=="dock" and not view.relief.opened,"Reset retained an old visit")
	if output.is_empty():
		await check_voyage(game,map,dialog)
	check_layout(game,view)
	game.queue_free()
	await process_frame
	for failure in failures.slice(0,10):
		push_error(failure)
	if failures.is_empty():
		print("Envoy: 7 shapes, 168 layouts, walk, work, skip, blocked orders, duplicate clicks and sailing passed")
	quit(0 if failures.is_empty() else 1)

func check_voyage(game,map,dialog) -> void:
	# Keep the animation path active even when the other UI suites skip it.
	Engine.time_scale = 5.0
	game.initial_seed = 2
	game.reset_world()
	game.get_node("%FastMode").button_pressed = false
	var changes = 0
	for i in 60:
		var home = game.state.current
		var c = WorldRules.city(game.state,home)
		for key in ["forge","reveal","farm","restore","build","forest","investigate","observe"]:
			if CityEconomy.block(c,game.rules.action_spec(c,key)).is_empty():
				if i==11:
					game.perform(key)
					while game.busy and map.envoy.phase!="crossing":
						await process_frame
					game.get_node("%FastMode").button_pressed = true
					while game.busy:
						await process_frame
					check(not map.passage.visible and map.envoy.visible,"Skipping at sea left the boat hidden")
					game.get_node("%FastMode").button_pressed = false
				else:
					await game.perform(key)
				break
		check(dialog.visible and game.state.turn==i+1 and not game.busy,"Animated turn "+str(i+1))
		if home!=game.state.current:
			changes += 1
			check(map.envoy.get_parent()==map.views[game.state.current] and map.envoy.stop=="dock","Lost envoy")
		dialog.get_ok_button().pressed.emit()
		await process_frame
		await process_frame
	check(game.ending_revealed and changes==9 and game.state.visited.size()==6 and game.letters.size()==60,"Incomplete voyage")
	Engine.time_scale = 1.0
