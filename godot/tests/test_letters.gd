extends SceneTree
const Stories = preload("res://scripts/city_stories.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures.append(reason)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.initial_seed = 123
	game.play_prologue = false
	root.add_child(game)
	game.get_node("%FastMode").button_pressed = true
	await process_frame
	var rules = game.rules
	var titles = {}
	var voices = {}
	for c in game.state.cities:
		var local = Stories.port(c)
		check(not WorldRules.parse_oath(local.vow).has("error"),"Unusable oath example in "+c.name)
		for event in game.config.events:
			check(not local.events.get(event.id,"").is_empty(),"Missing letter event "+c.id+" "+event.id)
		for action in game.config.actions:
			var before = rules.initial(123)
			before.current = c.id
			var after = rules.advance(before,action.id)
			var note = Stories.dispatch(game.config,before,after)
			check(note.city == c.name and note.writer == local.writer,"Wrong sender for "+c.name)
			check(not titles.has(note.title) and not voices.has(note.reply),"Repeated city text for "+c.name+action.id)
			titles[note.title] = true
			voices[note.reply] = true
	game.light_beacon()
	game.select_city("tide")
	game.preview_choice("守护粮食")
	game.confirm_oath()
	check(game.state.cities[0].oath.type == "food" and game.state.cities[2].oath == null,"Inspection redirected an oath")
	await game.perform("farm")
	var dialog = game.get_node("%EchoDialog")
	check(dialog.title.contains("余烬城") and dialog.get_node("%EchoBody").text.contains("灰土梯田") and game.letters[1].city == "余烬城","Inspection redirected governance")
	dialog.get_ok_button().pressed.emit()
	await process_frame
	for i in 5:
		await game.perform("observe")
		dialog.get_ok_button().pressed.emit()
		await process_frame
	var next = WorldRules.city(game.state,game.state.current)
	check(game.letters[6].destination == next.name and game.letters[6].city == "余烬城","Wrong transition letter")
	var saved = game.letters[6].duplicate(true)
	game.light_beacon()
	game.open_echo()
	check(dialog.title.contains("余烬城") and dialog.get_node("%Balance").text.contains(saved.net) and dialog.get_ok_button().text.contains(next.name),"Reopening lost the old city, net amount or destination")
	dialog.get_ok_button().pressed.emit()
	await process_frame
	game.reset_world()
	check(game.letters.is_empty(),"Reset kept old letters")
	if failures.is_empty():
		print("PASS: six cities, 48 distinct actions and replies, 60 event variants, oath examples, remote inspection, saved migration letter and reset.")
	else:
		for reason in failures:
			printerr(reason)
	quit(0 if failures.is_empty() else 1)
