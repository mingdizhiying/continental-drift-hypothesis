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

func check_route(rules: WorldRules) -> void:
	# The closest city is already visited and overlaps home. The two nearest
	# unvisited candidates tie, so their stable IDs break the tie.
	var tied = rules.initial(123)
	tied.visited.append("grove")
	for i in tied.cities.size():
		tied.cities[i].x = [400,400,410,390,450,460][i]
		tied.cities[i].y = 300
	tied.cities[1].peace = 15
	check(WorldRules.destination(tied).id == "archive", "Tied unvisited candidates")
	check(WorldRules.event_matches("refugees",tied.cities[0],tied), "Migration priority changed local events")
	for seed_value in [0,2,123,4294967295]:
		var s = rules.initial(seed_value)
		var route = [s.current]
		for turn in range(1,61):
			var from_id = s.current
			s = rules.advance(s,"observe")
			if turn % 6 != 0 or turn == 60:
				check(s.current == from_id,"Unexpected mid-term or final migration")
				continue
			var from = WorldRules.city(s,from_id)
			var next = WorldRules.city(s,s.current)
			check(next.id != from.id, "Returned to the departure city")
			if turn <= 30:
				check(next.id not in route and next.visits == 1,"Repeated city before completing circuit")
			else:
				check(next.id in route and next.visits >= 2,"Missing return visit")
			for candidate in s.cities:
				if candidate.id == from_id or (turn <= 30 and candidate.id in route):
					continue
				check(WorldRules.distance(from,next) <= WorldRules.distance(from,candidate),"Skipped closer eligible destination")
			route.append(s.current)
			if turn == 30:
				check(s.visited == route and s.cities.all(func(c): return c.visits == 1),"First circuit incomplete")
			if turn == 36:
				check(s.cities.all(func(c): return c.barrierResults.size() == 1),"Missing full six-round tenure")
		check(s.visited == route.slice(0,6) and route.size() == 10 and s.ended,"Bad route history")
		check(s.history.filter(func(h): return h.kind == "迁城").size() == 9,"Wrong number of transfers")
		print("Route ",seed_value," · ",route)

func check_rules() -> void:
	var rules = WorldRules.new()
	check_route(rules)
	var s = rules.initial(2)
	for i in 7:
		for j in 6:
			var c = s.cities[j]
			c.barrier = 6 if j < i else 5
			c.food = 0 if j < i else 100
			c.peace = c.food
		var end = WorldRules.local_ending(s)
		check(end.title == ("长夜" if i == 0 else ("共誓" if i == 6 else "孤光")), "Wrong outcome for %d" % i)
		check(end.barriers.filter(func(c): return c.title == "已衰败").size() == 6-i, "Wrong ruin count")
	var due = []
	for i in range(1,61):
		if WorldRules.erosion_due(i):
			due.append(i)
	check(due == [16,19,22,25,28,31,33,35,37,39,41,43,45] + range(46,61), "Erosion cadence")
	s = rules.initial(2)
	s.turn = 15
	var warded = WorldRules.set_oath(s,WorldRules.parse_oath("守护生态"))
	var after = rules.advance(warded,"farm")
	check(after.cities[0].ecology == 67 and after.protectedAmount == 1, "Oath should only absorb erosion, not payment")
	check(after.erosion.size() == 6 and after.cities[5].ecology == 49, "Hidden city escaped erosion")
	check(WorldVision.history_for_player(after).filter(func(h): return h.kind == "混沌侵蚀").size() == 1, "Fog leaked remote losses")
	s.cities[0].barrier = 4
	after = rules.advance(s,"forge")
	check(not after.erosion.has("ember") and after.cities[0].ecology == 66, "Last base did not immediately protect city")
	s.turn = 59
	after = rules.advance(s,"forge")
	check(after.ending.title == "孤光" and after.ending.sheltered == 1 and WorldRules.remaining(after) == 0,"Last action must count")
	s = rules.initial(2)
	for i in 60:
		s = rules.advance(s,"observe")
	check(s.ending.title == "长夜" and s.ending.sheltered == 0,"No repairs should produce long night")

func run() -> void:
	check_rules()
	root.size = Vector2i(1440,960)
	var game = load("res://scenes/main.tscn").instantiate()
	game.initial_seed = 123
	game.play_prologue = false
	root.add_child(game)
	game.get_node("%FastMode").button_pressed = true
	for i in 5:
		await process_frame
	var map = game.get_node("%WorldMap")
	var view = map.views.ember
	var marks = view.relief
	await capture("opening")
	check(marks.bases.size()==6 and game.get_node("%Tenure").text.contains("6/6"),"Starting mission")
	click(view.to_global(marks.altar-Vector2(0,8)))
	await process_frame
	check(game.get_node("%Tabs").current_tab == 1 and game.state.turn == 0, "Altar click")
	click(game.get_node("%Protections").get_child(1).get_global_rect().get_center())
	await process_frame
	check(game.pending.get("type")=="food" and game.get_node("%OathPreview").text.contains("繁荣"), "Oath preview")
	await capture("altar")
	game.confirm_oath()
	check(marks.flame == 1 and game.state.turn == 0, "Free oath")
	click(view.to_global(marks.bases[0]-Vector2(0,4)))
	await process_frame
	check(game.get_node("%Tabs").current_tab == 0 and game.get_node("%Actions/Forge").has_focus() and game.state.turn == 0,"Base click must focus without spending")
	game.state.cities[0].trade = 12
	game.render(false)
	game.get_node("%BarrierStatus").pressed.emit()
	await process_frame
	check(game.guide_target == "build" and game.get_node("%Actions/Build").has_focus() and marks.flame == 2, "Missing supply shortcut or dormant flame")
	game.reset_world()
	game.get_node("%Guide").pressed.emit()
	check(game.state.turn == 0 and game.get_node("%Actions/Forge").has_focus(),"Advice executed a turn")
	check(map.envoy.suggestion=="forge" and game.get_node("%JourneyStatus").text.contains("金圈"),"Advice did not pin forge")
	var scenario = game.state.duplicate(true)
	var city = scenario.cities[0]
	scenario.turn = 5
	city.oath = WorldRules.parse_oath("城内不得燃火")
	var advice = game.Guidance.advice(game.rules,scenario,city)
	check(advice[0].contains("1/6"),"Fire oath last action forecast")
	city.barrier = 4
	advice = game.Guidance.advice(game.rules,scenario,city)
	check(advice[1]=="reveal" and advice[0].contains("合拢"),"Missed alternative on last action")
	city.revealed = true
	scenario.turn = 59
	advice = game.Guidance.advice(game.rules,scenario,city)
	check(advice[0].contains("5/6") and advice[0].contains("终潮"),"False final salvation")
	await game.perform("forge")
	check(game.letters[1].signs.size() > 0 and game.get_node("%Tenure").text.contains("5/6"),"Repair feedback or action loss")
	game.get_node("%EchoDialog").get_ok_button().pressed.emit()
	await process_frame
	await capture("repair")
	check(marks.bases.size()==6 and marks.progress==2, "Visible partial shield missing")
	check(game.guide_target == "altar" and map.envoy.suggestion=="altar", "New player not introduced to oath")
	game.state.cities[0].trade = 30
	game.preview_choice("守护粮食")
	game.confirm_oath()
	check(game.guide_target == "build", "Active oath nearing threshold missing warning")
	game.state.cities[0].trade = 29
	game.render(false)
	check(game.get_node("%Advice").text.contains("暂熄"),"Dormant oath missing guidance")
	# A real seed, no overrides to movement, resources or barrier levels.
	game.initial_seed = 2
	game.reset_world()
	for i in 60:
		if i in [0,12,30]:
			game.light_beacon()
			check(game.state.turn == i and game.state.fullVisionTurn == i,"Beacon should be free in time")
		var action = "observe"
		if i in [0,4,6,7,8,12,13,18,19,20,30,31,36,37,38]:
			action = "forge"
		elif i in [1,3]:
			action = "build"
		elif i in [2,14,32]:
			action = "reveal"
		await game.perform(action)
		check(game.state.turn == i+1, "Route failed at %d" % i)
		if game.state.turn != i+1:
			break
		game.get_node("%EchoDialog").get_ok_button().pressed.emit()
		await process_frame
		if i == 4:
			map.focus_home()
			await capture("dome")
		if i == 29:
			check(game.state.visited.size() == 6 and game.letters[30].first_visit, "Beacon route skipped a city")
			check(game.get_node("%Next").text.contains("就近回访"), "Return phase missing")
			await capture("first-circuit")
		if i == 35:
			check(not game.letters[36].first_visit, "Letter describes revisit as a first visit")
			map.focus_home()
			await capture("erosion")
		if i == 45:
			await capture("late")
	check(game.state.ended and game.state.ending.title=="共誓" and game.state.visited.size()==6,"Natural six-city route failed")
	check(game.state.history.filter(func(h):return h.kind=="屏障结果" and h.result.title in ["已庇护","待修复"]).size()==10,"World titles leaked into city history")
	check(map.vision.global and map.vision.full.size()==6 and map.auto_fit, "Epilogue did not reveal all islands")
	await capture("six")
	var seen = []
	var saved = game.state.duplicate(true)
	for i in 6:
		game.get_node("%Tour").pressed.emit()
		await process_frame
		check(game.get_node("%CityName").text == WorldRules.city(game.state,game.selected).name,"Wrong review city")
		if not seen.has(game.selected):
			seen.append(game.selected)
	check(seen.size() == 6 and saved == game.state,"Review lost a city or changed simulation")
	game.reset_world()
	check(not game.get_node("%Review").visible and game.get_node("%Tabs").visible and not map.vision.global,"Restart leaked the epilogue")
	if failures.is_empty():
		print("PASS: erosion, fog, oath floor, action guidance, mouse landmarks, all 7 completion counts and a playable six-city route in 60 actions.")
	else:
		for reason in failures:
			printerr(reason)
	quit(0 if failures.is_empty() else 1)
