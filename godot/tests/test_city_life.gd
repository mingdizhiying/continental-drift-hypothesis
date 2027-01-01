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

const Life = preload("res://scripts/city_life.gd")

func run() -> void:
	root.size = Vector2i(1440,960)
	var game = load("res://scenes/main.tscn").instantiate()
	game.initial_seed = 123
	game.play_prologue = false
	root.add_child(game)
	for i in 4:
		await process_frame
	var map = game.get_node("%WorldMap")
	var island = map.views.ember.relief
	var life = island.life
	var home = game.state.cities[0]
	map.focus_home()
	var original = game.state.duplicate(true)
	var clock = life.time
	var positions = island.village.sites.duplicate()
	for i in 5:
		await process_frame
	check(clock < life.time and original==game.state,"Ambient motion changed simulation or stalled")
	await capture("opening")
	for key in Life.LIMITS:
		var low = Life.LIMITS[key][0]
		var high = Life.LIMITS[key][1]
		check(Life.band(key,low-1)==0 and Life.band(key,low)==1 and Life.band(key,high-1)==1 and Life.band(key,high)==2,"Bad band "+key)
		home[key] = high
	game.render()
	check(life.festival and life.routes.size()==6 and life.cracks.is_empty(),"Prosperity")
	check(game.get_node("%Food/Title").text.contains("仓廪充盈"),"Missing food cue")
	await process_frame
	await capture("harvest")
	var snapshot = life.routes[0].sample_baked(2)
	check(snapshot.is_finite(),"Invalid resident path")
	for i in 6:
		game.state.current = game.state.cities[i].id
		game.selected = game.state.current
		game.render()
		check(map.views[game.selected].relief.life.visible,"New city has no residents")
		await process_frame
	game.state.current = "ember"
	game.selected = "ember"
	game.render()
	map.focus_home()
	for key in Life.LIMITS:
		home[key] = 12
	game.render()
	check(not life.festival and life.routes.size()==1 and life.bands.values().max()==0,"Shortages")
	await process_frame
	await capture("shortage")
	home.oath = WorldRules.parse_oath("城内不得燃火")
	home.peace = 35
	game.render()
	check(life.cold_forge,"Fire oath ignored")
	home.peace = 34
	game.render()
	check(not life.cold_forge,"Dormant fire oath")
	home.oath = null
	home.barrier = 4
	for t in [15,16,31,46]:
		game.state.turn = t
		game.render()
		check(life.stage==WorldRules.phase(t),"Wrong invasion stage")
		check(life.cracks.is_empty()==(t==15),"Cracks before first invasion or no cracks")
		for line in life.cracks:
			for point in line.slice(1):
				check(island.tiles.any(func(tile): return Geometry2D.is_point_in_polygon(point,tile)),"Fissure outside island")
	await process_frame
	await capture("chaos")
	home.barrier = 6
	game.render()
	check(life.cracks.is_empty() and island.damage==0.0 and life.bands.ecology==0,"Ward restored ecology or did not repel chaos")
	check(island.village.sites==positions,"Scenery moved the action sites")
	await process_frame
	await capture("shield")
	home.barrier = 5
	game.state.ended = true
	map.update_world(game.state,game.state.current,game.config,false)
	check(not life.visible and not life.is_processing() and life.routes.is_empty() and island.damage==1,"Ruins still active")
	game.reset_world()
	game.get_node("%FastMode").button_pressed = true
	game.state.cities[0].trade = 59
	await game.perform("build")
	check(life.bands.trade==2 and game.letters[1].signs.has("码头上堆起了货箱，商贩们挂起了彩旗。"),"Street news disagrees with map")
	await process_frame
	await capture("letter")
	game.get_node("%EchoDialog").hide()
	game.reset_world()
	game.light_beacon()
	check(life.bands.trade==0 and game.state.turn==0,"Beacon payment not reflected immediately")
	check(map.views.values().all(func(v): return v.relief.life.visible),"Missing visible neighbors")
	check(map.views.grain.relief.life.windmill,"No working windmill")
	await game.perform("observe")
	for view in map.views.values():
		if view.city_id!=game.state.current:
			var other = view.relief.life
			check(not other.visible and other.supplies.is_empty() and other.routes.is_empty() and not other.is_processing(),"Fog retained a city cue")
	game.queue_free()
	await process_frame
	for message in failures:
		push_error(message)
	if failures.is_empty():
		print("PASS: landscape, settlement thresholds, walkers, fire oath, chaos, shield, ruins, beacon payment and fog.")
	quit(0 if failures.is_empty() else 1)
