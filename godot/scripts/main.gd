extends PanelContainer
const CityLife = preload("res://scripts/city_life.gd")
const Stories = preload("res://scripts/city_stories.gd")
const Guidance = preload("res://scripts/guidance.gd")
var guide_target = ""
var letters: Dictionary = {}
@export var config: WorldConfig
## -1 generates a new seed. Set an integer to replay the same initial territories.
@export var initial_seed: int = -1
## 在编辑器中可关闭自动播放，仍可通过誓典重看。
@export var play_prologue = true
var reading_index = true
var page_button: Button
var rules: WorldRules
var state: Dictionary
var selected: String
var pending: Dictionary = {}
var busy = false
var site_labels = {}
var site_hints = {}
var city_buttons: Dictionary = {}
var ending_revealed = false
const STOP_SECONDS = 6.5
var touring = false
var tour_index = -1
var tour_time = 0.0
var tour_from = Vector2.ZERO
var tour_zoom = 1.0
var trace_center = Vector2.ZERO
var trace_zoom = 1.0
var last_turn_status = "本轮使用本地规则模拟。"

func _ready() -> void:
	get_window().title = "大陆漂移假说 · 漂流群岛"
	rules = WorldRules.new(config)
	%Tabs.set_tab_title(0, "治理")
	%Tabs.set_tab_title(1, "誓约")
	%Tabs.set_tab_title(2, "领地外交")
	for i in config.actions.size():
		var action = config.actions[i]
		var button: Button = %Actions.get_child(i)
		button.set_meta("action_id", action.id)
		button.pressed.connect(perform.bind(action.id))
		button.mouse_entered.connect(highlight.bind(action.id))
		button.mouse_exited.connect(highlight.bind(""))
	var samples = {"anchor":"固定位置","food":"守护粮食","peace":"守护安定","trade":"守护繁荣","ecology":"守护生态"}
	for key in samples:
		var choice = Button.new()
		choice.text = Guidance.NAMES[key] + "之誓"
		choice.tooltip_text = WorldRules.OATH_TYPES[key] + " · " + WorldRules.OATH_RULES[key][2]
		choice.pressed.connect(preview_choice.bind(samples[key]))
		%Protections.add_child(choice)
	for i in CityEconomy.LEGACY_LAWS.size():
		var key = CityEconomy.LEGACY_LAWS.keys()[i]
		var law = CityEconomy.LEGACY_LAWS[key]
		%LegacyLaws.get_child(i).tooltip_text = law.detail + "与其他誓约共用唯一槽，预览后确认。"
		%LegacyLaws.get_child(i).pressed.connect(func():
			%OathInput.text = law.text
			clear_pending()
			judge_oath(true))
	for c in config.cities:
		var button = Button.new()
		button.text = c.city_name
		button.toggle_mode = true
		button.custom_minimum_size.x = 104
		button.pressed.connect(select_city.bind(c.id))
		%CityTabs.add_child(button)
		city_buttons[c.id] = button
	%WorldMap.city_selected.connect(select_city)
	%WorldMap.landmark_selected.connect(visit)
	%WorldMap.pointing.connect(highlight)
	%WorldMap.zoom_changed.connect(func(): highlight(""))
	%WorldMap.negotiate.connect(func(id):
		if busy or state.ended or %EchoDialog.visible:
			return
		follow("diplomacy")
		for i in %DiplomacyTarget.item_count:
			if %DiplomacyTarget.get_item_metadata(i)==id:
				%DiplomacyTarget.select(i)
				%Footer.text = "已选中%s。送出休战书才会消耗 8 繁荣和 1 行动力。" % WorldRules.city(state,id).name
				break)
	%FastMode.toggled.connect(func(on): %WorldMap.envoy.fast = on)
	%Guide.pressed.connect(func(): follow(guide_target))
	%BarrierStatus.pressed.connect(follow.bind("barrier"))
	%Altar.pressed.connect(follow.bind("altar"))
	%ReturnCity.pressed.connect(func(): select_city(state.current))
	%FocusCity.pressed.connect(func():
		if state.ended:
			stop_tour()
			%WorldMap.zoom_city(selected)
		else:
			select_city(state.current)
			%WorldMap.focus_home())
	%Overview.pressed.connect(func(): %WorldMap.overview())
	%PlayTour.pressed.connect(toggle_tour)
	%WorldMap.camera_input.connect(stop_tour)
	for control in [%FocusCity,%Overview,%ZoomIn,%ZoomOut,%Tour]:
		control.button_down.connect(stop_tour)
	for control in [%RulesButton,%ExportButton,%EndingButton,%FullEndingButton,%OpenEchoButton,%HistoryToggle]:
		control.button_down.connect(pause_tour)
	%Tour.pressed.connect(func():
		if not state.ended:
			return
		var route = tour_route()
		var id = route[(route.find(selected)+1)%route.size()]
		select_city(id)
		%WorldMap.zoom_city(id))
	%ZoomIn.pressed.connect(func(): %WorldMap.zoom_at(1.22))
	%ZoomOut.pressed.connect(func(): %WorldMap.zoom_at(1.0/1.22))
	%WorldMap.frame_area = $Margin/Layout/Body/MapColumn/MapPanel/MapLayout/SeaSpace
	%WorldMap.frame_area.resized.connect(%WorldMap.reframe)
	%WorldMap.frame_area.item_rect_changed.connect(%WorldMap.reframe)
	%BeaconButton.pressed.connect(light_beacon)
	%MediateButton.pressed.connect(func():
		var index = %DiplomacyTarget.selected
		if index >= 0 and not %DiplomacyTarget.disabled:
			perform("mediate", str(%DiplomacyTarget.get_item_metadata(index))))
	%JudgeButton.pressed.connect(judge_oath)
	%ConfirmButton.pressed.connect(confirm_oath)
	%OathInput.text_changed.connect(clear_pending)
	%AIEnabled.toggled.connect(func(enabled):
		clear_pending()
		%AIStatus.text = "真实 AI 模式：请求失败时明确回退本地模拟。" if enabled else "本地模拟：关键词判定誓约、规则演化世界。"
		get_node("Margin/Layout/Header/Mode").text = "真实 AI · 失败时回退" if enabled else "本地模拟")
	%ResetButton.pressed.connect(reset_world)
	%ExportButton.pressed.connect(func():
		%ExportDialog.current_file = "大陆漂移假说-第%d轮.json" % state.turn
		%ExportDialog.popup_centered(Vector2i(900, 600)))
	%ExportDialog.file_selected.connect(export_history)
	%RulesButton.pressed.connect(show_rules)
	%EndingButton.pressed.connect(show_ending)
	%FullEndingButton.pressed.connect(show_ending)
	%OpenEchoButton.pressed.connect(open_echo)
	%EchoDialog.confirmed.connect(_on_echo_closed)
	%EchoDialog.canceled.connect(_on_echo_closed)
	%EchoDialog.visibility_changed.connect(func():
		$Margin.modulate = Color(0.48, 0.48, 0.48) if %EchoDialog.visible else Color.WHITE)
	%HistoryToggle.toggled.connect(func(expanded):
		%History.visible = expanded
		%HistoryToggle.text = "使者航记  ▾" if expanded else "使者航记  ▸")
	%EchoDialog.theme = theme
	%EndingDialog.theme = theme
	%RulesDialog.theme = theme
	page_button = %RulesDialog.add_button("完整规则",true,"page")
	%RulesDialog.add_button("重温序章",true,"replay")
	%RulesDialog.custom_action.connect(book_action)
	%Prologue.finished.connect(finish_prologue)
	reset_world()
	if play_prologue:
		start_prologue()

func start_prologue() -> void:
	if busy:
		return
	pause_tour()
	busy = true
	%WorldMap.locked = true
	%Prologue.begin(%BookIcon)

func finish_prologue() -> void:
	busy = false
	%WorldMap.locked = false

static func escape_bb(text: String) -> String:
	return text.replace("[", "[lb]")

func preview_choice(wording: String) -> void:
	if busy or state.ended:
		return
	var example = Stories.port(WorldRules.city(state,state.current)).vow
	%OathInput.text = example if WorldRules.parse_oath(example).get("type") == WorldRules.parse_oath(wording).get("type") else wording
	judge_oath(true)

func clear_pending() -> void:
	pending = {}
	%OathPreview.text = ""
	%ConfirmButton.hide()

func reset_world() -> void:
	if busy:
		return
	stop_tour()
	letters.clear()
	%WorldMap.envoy.stop = "dock"
	state = rules.initial(initial_seed)
	ending_revealed = false
	last_turn_status = "本轮使用本地规则模拟。"
	%EchoDialog.hide()
	%HistoryToggle.set_pressed_no_signal(false)
	%HistoryToggle.text = "使者航记  ▸"
	%History.hide()
	%Tabs.current_tab = 0
	for tab in %Tabs.get_children():
		tab.scroll_vertical = 0
	%Footer.text = "每城驻守六轮。点亮全部六座基座才能抵御混沌。灯塔只能驱雾和固定岛屿，不能替代屏障。"
	selected = state.current
	clear_pending()
	%OathInput.text = ""
	%EndingDialog.hide()
	%AIStatus.text = "新世界已生成。" + ("真实 AI 模式；请求失败时回退本地模拟。" if %AIEnabled.button_pressed else "当前使用本地模拟。")
	render(false)
	%WorldMap.overview()
	highlight("")

func highlight(key: String) -> void:
	if is_queued_for_deletion() or not is_inside_tree() or busy or state.is_empty() or state.ended:
		return
	%WorldMap.envoy.hover = key
	%WorldMap.envoy.queue_redraw()
	var hint = "悬停查看代价 · 点击建筑派遣使者"
	var pin = %WorldMap.envoy.suggestion
	if key=="barrier":
		hint = "岸边基座 · 点击查看修复方案，不耗行动力"
	elif pin=="altar" or key=="altar":
		hint = "圣坛 · 先预览再立誓，不耗行动力"
	elif pin in site_labels:
		hint = "金圈 · " + site_labels[pin] + "\n点击建筑或行动卡执行，消耗 1 行动力"
	if selected!=state.current:
		hint = "正在查看邻城 · 行动仍由本城执行"
	elif %WorldMap.world_scale<1.2 and key=="":
		hint = "点击「定位本城」看清建筑，不耗行动力"
	if site_hints.has(key) and (selected!=state.current or %WorldMap.world_scale<1.2):
		hint = site_labels[key]+" · 点地图先靠近本城"
		%JourneyStatus.text = hint
	else:
		%JourneyStatus.text = site_hints.get(key,hint)

func pin_location(key: String) -> void:
	%WorldMap.envoy.suggestion = key
	%WorldMap.focus_home()
	highlight("")

func visit(key: String) -> void:
	if busy or state.ended or %EchoDialog.visible:
		return
	if not site_labels.has(key):
		follow(key)
		return
	# Small silhouettes in the full archipelago view are for navigation.
	if %WorldMap.world_scale < 1.2 or selected != state.current:
		select_city(state.current)
		%WorldMap.focus_home()
		%Footer.text = "已靠近本城。点击建筑派遣使者，每次花费 1 行动力。"
		return
	var c = WorldRules.city(state,state.current)
	var reason = CityEconomy.block(c,rules.action_spec(c,key))
	if not reason.is_empty():
		%Footer.text = site_labels[key] + " · " + reason
		return
	perform(key)

func select_city(id: String) -> void:
	if busy or %EchoDialog.visible:
		return
	if WorldVision.level(WorldVision.visibility(state, config.fog_enabled), id) != "full":
		return
	stop_tour()
	selected = id
	render(false)
	%WorldMap.locate(id)

func follow(target: String) -> void:
	if busy or state.ended or %EchoDialog.visible:
		return
	var home = WorldRules.city(state,state.current)
	if selected != home.id:
		select_city(home.id)
	if target == "altar":
		pin_location("altar")
		%Tabs.current_tab = 1
		%Tabs.get_child(1).scroll_vertical = 0
		%Protections.get_child(0).grab_focus()
		%Footer.text = "圣坛只容得下一条誓言。选一条预览，或写下自己的誓词。离任后仍会保留。"
		return
	if target == "diplomacy":
		%WorldMap.envoy.suggestion = ""
		highlight("")
		%Tabs.current_tab = 2
		if not %DiplomacyTarget.disabled:
			%DiplomacyTarget.grab_focus()
			%Tabs.get_child(2).ensure_control_visible.call_deferred(%MediateButton)
		return
	if target == "barrier":
		var plan = Guidance.repair(rules,home)
		%Advice.text = plan[0]
		if home.barrier>=6:
			%WorldMap.envoy.suggestion = ""
			highlight("")
			%Footer.text = "六座基座已经合拢。接下来可以补充物资，或到圣坛留下誓约。"
		set_guide(home,plan[1])
		target = plan[1]
		if target == "altar":
			follow("altar")
			return
	%Tabs.current_tab = 0
	for card in %Actions.get_children():
		if card.get_meta("action_id") == target and not card.disabled:
			pin_location(target)
			card.grab_focus()
			%Tabs.get_child(0).ensure_control_visible.call_deferred(card)
			%Footer.text = "已定位到「%s」。点击行动卡或岛上对应建筑会消耗 1 行动力。" % card.get_node("Margin/Content/Title").text
			return

func set_guide(c: Dictionary, target: String) -> void:
	guide_target = target
	%Guide.visible = not target.is_empty()
	%Guide.disabled = busy or state.ended
	if not target.is_empty():
		var label = {"altar":"前往圣坛","diplomacy":"前往议和"}.get(target,"")
		if label.is_empty():
			label = Stories.action(c,rules.action_spec(c,target)).name
		%Guide.text = ("定位 · " if target in site_labels else "") + label + "  ›"
		%Guide.tooltip_text = "定位到相应选项，不消耗行动力。"

func render_mission(c: Dictionary) -> void:
	var left = WorldRules.remaining(state)
	var turn = mini(60, state.turn + 1)
	var phase = WorldRules.phase(turn)
	%Clock.text = "第 %02d 轮  ·  %s  ·  余 %d 轮" % [turn,WorldRules.PHASES[phase],60-state.turn] if not state.ended else "第 60 轮  ·  终潮已至"
	%Clock.tooltip_text = "第60轮结算，混沌将吞没没有完整屏障的城市。"
	var count = WorldRules.sheltered(state)
	%Current.text = "已守护  %d / %d 城   " % [count,state.cities.size()] + "◆".repeat(count) + "◇".repeat(state.cities.size()-count)
	%Current.modulate = Color("ffda89")
	%Current.tooltip_text = "零城为长夜，部分城市为孤光，全部城市为共誓。"
	%Tenure.text = "行动力  " + "◆".repeat(left) + "◇".repeat(6-left) + "   %d/6" % left
	%Tenure.modulate = Color("ffab78") if left == 1 else Color("9be4d4")
	%Tenure.tooltip_text = "一次行动推进一轮，每六轮迁城。点灯、立誓和查看不耗行动力。"
	%Next.tooltip_text = "前六次驻守各到一城，之后就近回访。航向按当前距离预估，启航时按漂移后的距离确定。"
	if state.ended:
		%Next.text = "航程结束"
	elif state.turn >= WorldRules.LIMIT - WorldRules.TENURE:
		%Next.text = "最后一次行动后迎来终潮" if left == 1 else "最后一任  ·  本城迎接终潮"
	else:
		var exploring = state.visited.size() < state.cities.size()
		var route = "已访 %d/%d 城" % [state.visited.size(), state.cities.size()] if exploring else "六城已访"
		var hint = "下一站启航时揭晓" if exploring else "就近回访"
		if WorldVision.full_view(state,config.fog_enabled):
			hint = ("预计初访" if exploring else "预计回访") + WorldRules.destination(state).name
		%Next.text = "最后一次行动后启航" if left == 1 else route + "  ·  " + hint
	var status = "已庇护" if c.barrier >= 6 else ("已衰败" if state.ended else "还差%d座" % (6-c.barrier))
	%BarrierStatus.text = "屏障  %d/6  ·  %s  ›" % [c.barrier,status]
	%BarrierStatus.tooltip_text = "六座基座全部点亮才能抵御混沌。离任时保留进度。点击定位修复或备料。"
	%BarrierStatus.disabled = state.ended or busy
	%Altar.visible = not state.ended
	%BarrierStatus.visible = not state.ended
	%Tabs.visible = not state.ended
	%CityRole.text = "第%d次驻守  ·  %s" % [c.visits,Stories.port(c).writer]
	%Altar.text = "圣坛 · 立誓不耗行动力  ›" if c.oath == null else "%s之誓 · %s  ›" % [Guidance.NAMES[c.oath.type],"生效" if WorldRules.oath_active(c) else "休眠"]
	%Altar.disabled = state.ended or busy
	%Altar.tooltip_text = "每城一条，离任保留。立誓与替换不耗行动力。" if c.oath == null else Guidance.describe(c,c.oath)
	%Counsel.visible = not state.ended
	if not state.ended:
		var advice = Guidance.advice(rules,state,c)
		%Advice.text = "「%s」" % advice[0]
		set_guide(c,advice[1])
	var warning = "完整屏障可抵御混沌，仍需应对争夺与日常消耗。"
	if c.barrier < 6:
		warning = "混沌将在第 16 轮开始侵蚀无屏障的土地。"
		if phase > 0:
			var due = turn
			while due <= 60 and not WorldRules.erosion_due(due):
				due += 1
			warning = "混沌侵蚀  ·  第 %d 轮生态−%d，屏障合拢可抵御。" % [due,config.erosion_loss]
	if config.erosion_loss == 0 and not state.ended:
		warning = "侵蚀损耗已关闭。终潮仍会吞没没有完整屏障的城市。"
	if state.ended:
		warning = "终潮已过  ·  %d 城获救，%d 城衰败" % [count,state.cities.size()-count]
	%Stock.text = warning
	%Stock.modulate = Color("e4c4fc") if phase > 0 and c.barrier < 6 else Color.WHITE

func tour_route() -> Array:
	var route = state.visited.duplicate()
	for c in state.cities:
		if not route.has(c.id):
			route.append(c.id)
	return route

func pause_tour() -> void:
	if touring:
		touring = false
		%PlayTour.text = "继续巡览"

func stop_tour() -> void:
	touring = false
	tour_index = -1
	%PlayTour.text = "沿初访航线巡览六城"
	if not state.is_empty() and state.ended:
		%WorldMap.replay.show_city(selected)

func toggle_tour() -> void:
	if not state.ended or not ending_revealed or %EchoDialog.visible:
		return
	if touring:
		pause_tour()
		return
	touring = true
	%PlayTour.text = "暂停巡览"
	if tour_index < 0:
		%WorldMap.overview()
		visit_stop(0)

func visit_stop(index: int) -> void:
	var map = %WorldMap
	tour_time = 0.0
	tour_index = index
	tour_from = map.center
	tour_zoom = map.world_scale
	selected = tour_route()[index]
	map.auto_fit = false
	render()
	map.replay.show_city(selected,0.0)
	var points = map.replay.traces[selected].points
	var bounds = Rect2(points[0],Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	for plate in map.views[selected].plates:
		for vertex in plate.polygon:
			bounds = bounds.expand(points[-1]+vertex)
	var room = map.frame_rect().size-Vector2(96,138)
	trace_center = bounds.get_center()
	trace_zoom = clampf(minf(room.x/maxf(1,bounds.size.x),room.y/maxf(1,bounds.size.y)),0.35,2.3)

func _process(delta: float) -> void:
	if not touring:
		return
	var map = %WorldMap
	tour_time += delta
	var trace = map.replay.traces[selected]
	var point = trace.points[-1]
	var pull = smoothstep(0,1.25,tour_time)
	var close_up = smoothstep(4.6,5.9,tour_time)
	map.center = tour_from.lerp(trace_center,pull).lerp(point,close_up)
	map.world_scale = lerpf(lerpf(tour_zoom,trace_zoom,pull),map.zoom_level(selected)*0.83,close_up)
	map.center.y += 22.0*pull/map.world_scale
	map.replay.show_city(selected,clampf((tour_time-0.9)/3.7,0,1))
	map.reframe()
	if tour_time >= STOP_SECONDS:
		if tour_index+1 < tour_route().size():
			visit_stop(tour_index+1)
		else:
			stop_tour()
			map.overview()
			%PlayTour.text = "再看一次六城巡览"

func render_review(c: Dictionary) -> void:
	var fate = CityEconomy.outcome(c,true)
	var local = Stories.port(c)
	var route = tour_route()
	var index = route.find(c.id)
	var next = WorldRules.city(state,route[(index+1)%route.size()])
	%Tour.text = "回访下一城  ·  " + next.name + "  ›"
	%CityRole.text = "终潮巡览  ·  %d / %d" % [index+1,route.size()]
	%CityDescription.text = "屏障  %d / 6   ·   %s   ·   驻守 %d 次" % [c.barrier,fate.title,c.visits]
	var text = "[color=#%s][font_size=18]%s的最后一封信[/font_size][/color]\n\n" % [local.color,local.writer]
	if c.visits > 0:
		text += Stories.fate(c,fate.title)
	else:
		text = "[color=#e5c48b]未曾靠岸[/color]\n\n" + fate.text
	var record = %WorldMap.replay.traces.get(c.id,{})
	if not record.is_empty() and record.first>0 and letters.has(record.first):
		var letter = letters[record.first]
		text += "\n\n[color=#e5c48b]初抵那天  ·  第 %d 轮[/color]\n%s\n%s" % [record.first,escape_bb(letter.title),escape_bb(letter.reply)]
	text += "\n\n[color=#e5c48b]留下的誓言[/color]\n"
	text += ("「%s」" % escape_bb(c.oath.text)) if c.oath != null else "圣坛上没有刻字。"
	text += "\n\n[color=#e5c48b]航程记录[/color]\n"
	if c.beacon != null:
		text += "第 %d 轮点亮%s。\n" % [c.beacon.litAt+1,local.tower]
	for result in c.barrierResults:
		text += "第 %d 轮    屏障 %d/6    粮食 %d    安定 %d\n" % [result.turn,result.barrier,result.food,result.peace]
	if c.barrierResults.is_empty():
		text += "航记里只留下了这座岛的名字。"
	%LocalHistory.text = text
	%LocalHistory.scroll_to_line(0)

func render(animate: bool = false) -> void:
	var vision = WorldVision.visibility(state, config.fog_enabled)
	%CityTabs.visible = vision.full.size() + vision.centers.size() > 1
	if WorldVision.level(vision, selected) != "full":
		selected = state.current
	var c = WorldRules.city(state, selected if state.ended else state.current)
	var local = Stories.port(c)
	var can_act: bool = not busy and not state.ended
	%Review.visible = state.ended
	%Legend.text = "金环标出起点  ·  时间轴每格六轮  ·  拖动地图或手动选城可结束巡览" if state.ended else "滚轮缩放   /   按住拖动   /   点基座查看修复  ·  点圣坛立誓       点红标议和  ·  金旗休战  ·  蓝帆贸易"
	%Report.visible = not state.ended and selected != state.current
	%ReportText.text = ""
	if %Report.visible:
		var other = WorldRules.city(state,selected)
		var report = "%s  ·  %s 型领土  ·  中心 (%d, %d)" % [other.name,other.territory.shape,round(other.x),round(other.y)]
		if WorldVision.details_allowed(state,selected,config.fog_enabled):
			report += "\n%s　粮食 %d　安定 %d　繁荣 %d　生态 %d　屏障 %d/6" % [other.lore,other.food,other.peace,other.trade,other.ecology,other.barrier]
			report += "\n" + ("誓约「%s」%s" % [other.oath.text,"生效" if WorldRules.oath_active(other) else "休眠"] if other.oath != null else "尚未立誓")
			if other.get("beacon") != null:
				report += "　·　灯塔长明"
		else:
			report += "\n两城的岸线相接，雾中看不清城内的情形。"
		var link = TerritoryRules.relation(c,other)
		var truce = WorldRules.truce_for(state,c.id,other.id)
		if not truce.is_empty():
			report += "\n与%s休战至第%d轮。" % [c.name,truce.until]
		elif link.type == "冲突":
			report += "\n正与%s争夺物资，可在右侧「领地外交」送出休战书。" % c.name
		elif link.type == "贸易":
			report += "\n商船正往返于%s和%s之间。" % [c.name,other.name]
		%ReportText.text = report
		%ReturnCity.text = "回到" + c.name
	%CityName.text = c.name
	%CityName.add_theme_color_override("font_color",Color(local.color))
	%CityDescription.text = local.arrival if c.visits == 1 else local.get("return")
	if c.visits > 1 and c.beacon == null and c.barrier >= 6:
		%CityDescription.text = "又见面了。点灯能固定这座岛，或许能让下一次航程改道。"
	%CityDescription.tooltip_text = "%s · %s · 中心 (%d, %d)" % [local.place,c.lore,round(c.x),round(c.y)]
	%OathHeading.text = local.place + " · 留给" + c.name + "的誓言"
	%OathInput.placeholder_text = local.vow
	%DiplomacyTitle.text = c.name + " · 邻岸与航路"
	%FogStatus.text = "迷雾：仅本城与接壤领土；贸易城市只可见中心点。"
	if vision.global:
		%FogStatus.text = "灯塔照耀：本轮全图可见，下一次成功行动后恢复迷雾。" if config.fog_enabled else "海雾已散，六城尽在眼前。"
	if state.ended:
		%FogStatus.text = "航程结束，六城全图已展开。点选各城查看最后的情形。"
	render_diplomacy(c, can_act)
	var metric_nodes = {"food": %Food, "peace": %Peace, "trade": %Trade, "ecology": %Ecology}
	for key in metric_nodes:
		var meter = metric_nodes[key]
		var title = meter.get_node("Title")
		var band = CityLife.band(key,c[key])
		title.text = "%s  %d / 100" % [WorldRules.METRICS[key],c[key]]
		title.modulate = Color.WHITE
		meter.tooltip_text = ""
		if not state.ended or c.barrier >= 6:
			title.text += "  ·  " + CityLife.NAMES[key][band]
			title.modulate = [Color("ffab8c"),Color.WHITE,Color("a9efd0")][band]
			meter.tooltip_text = CityLife.HINTS[key]
		meter.get_node("Bar").value = c[key]
	for button in %Actions.get_children():
		var spec = rules.action_spec(c, button.get_meta("action_id"))
		var blocked = CityEconomy.block(c, spec)
		spec.progress = c.barrier
		var local_action = Stories.action(c,spec)
		button.configure(local_action, blocked, can_act)
		site_labels[spec.id] = local_action.name
		var cost = CityEconomy.describe(spec.cost,"−") if not spec.cost.is_empty() else "无需物资"
		site_hints[spec.id] = local_action.name + " · " + ("行动力−1\n" + cost if blocked.is_empty() else blocked.split("，")[0])
		%WorldMap.tips[spec.id] = local_action.name + " · " + button.tooltip_text
	for button in %LegacyLaws.get_children() + %Protections.get_children():
		button.disabled = not can_act
	render_mission(c)
	var beacon_blocked = rules.beacon_block(state)
	var lit = c.get("beacon") != null
	%BeaconButton.disabled = not can_act or not beacon_blocked.is_empty()
	%BeaconButton.text = local.tower + " · 长明" if lit else "点亮" + local.tower + "  ·  不耗行动力"
	%BeaconButton.tooltip_text = "点亮后永久固定中心与朝向，可能改变后续航线。只能驱散迷雾，无法抵挡混沌。"
	%BeaconCost.text = "岛岸与朝向已永久固定。" if lit else "%s  ·  永久固定岛屿，照亮全图一轮" % (CityEconomy.describe(config.beacon_cost, "−") if not config.beacon_cost.is_empty() else "免费")
	if not state.ended and not lit and not beacon_blocked.is_empty():
		%BeaconCost.text += "\n" + beacon_blocked
	%JudgeButton.disabled = not can_act
	%ConfirmButton.disabled = not can_act
	%ConfirmButton.visible = not pending.is_empty()
	%OathInput.editable = can_act
	%AIEnabled.disabled = busy or state.ended
	%ResetButton.disabled = busy
	%ExportButton.disabled = busy
	for id in city_buttons:
		var level = WorldVision.level(vision, id)
		city_buttons[id].visible = level != "hidden"
		city_buttons[id].set_pressed_no_signal(id == selected)
		city_buttons[id].disabled = busy or level != "full"
		city_buttons[id].tooltip_text = "只可见贸易城市中心" if level == "center" else "查看可见领土"
	if c.oath != null:
		%OathState.text = "「%s」\n%s" % [c.oath.text, Guidance.describe(c,c.oath)]
	else:
		%OathState.text = "%s还在等你的誓词。每座城只能留下一条，离任后依然保留。" % local.writer
	%OpenEchoButton.disabled = busy or state.turn == 0
	%OpenEchoButton.text = "第%d轮来信" % state.turn if state.turn > 0 else "尚无来信"
	var history = WorldVision.history_for_player(state, config.fog_enabled).slice(-30)
	history.reverse()
	var log_lines: Array[String] = []
	for h in history:
		log_lines.append("[color=#a7bdb5]第%02d轮 · %s[/color]  %s" % [h.turn, escape_bb(h.kind), escape_bb(Stories.history_line(h,letters))])
	%History.text = "\n".join(log_lines)
	%History.scroll_to_line(0)
	%EndingButton.visible = state.ended
	%EndingPanel.visible = state.ended and ending_revealed
	if state.ended:
		render_review(c)
		%EndingHeading.text = "群岛终章  ·  " + state.ending.title + ("    〔附 AI 航记〕" if state.ending.has("commentary") else "    〔本地模拟〕")
		%EndingSummary.text = state.ending.text
		var summaries: Array[String] = []
		for entry in state.ending.get("barriers", []):
			summaries.append("%s：%s（%d/6）" % [entry.city, entry.title, entry.barrier])
		%EndingCities.text = "  ·  ".join(summaries)
	%WorldMap.locked = busy
	%WorldMap.envoy.hover = ""
	%WorldMap.envoy.suggestion = ""
	if can_act and selected==state.current and state.turn<WorldRules.TENURE and guide_target!="diplomacy":
		%WorldMap.envoy.suggestion = guide_target
	%FastMode.visible = not state.ended
	for control in [%RulesButton,%ZoomOut,%ZoomIn,%Overview,%FocusCity,%ReturnCity]:
		control.disabled = busy
	%JourneyStatus.text = "金线显示所选岛屿的漂移轨迹" if state.ended else ""
	%WorldMap.update_world(state, selected, config, animate)
	if state.ended:
		%FocusCity.text = "定位选城"
	else:
		%FocusCity.text = "定位本城"
	highlight("")

func light_beacon() -> void:
	if busy or state.ended or %EchoDialog.visible:
		return
	var next = rules.light_beacon(state)
	if next.has("error"):
		%Footer.text = WorldRules.city(state,state.current).name + " · " + next.error
		return
	state = next
	clear_pending()
	%Footer.text = Stories.port(WorldRules.city(state,state.current)).beacon
	render()

func judge_oath(preset: bool = false) -> void:
	if busy or state.ended or %EchoDialog.visible:
		return
	clear_pending()
	var raw = %OathInput.text.strip_edges()
	if raw.is_empty() or raw.length() > 160:
		%OathPreview.text = "请填写1–160字的誓约。"
		return
	busy = true
	render()
	var result: Dictionary
	if %AIEnabled.button_pressed and not preset:
		%AIStatus.text = "正在请求 AI 判定誓约……"
		var data: Dictionary = await %AIClient.request("oath", {"state": state, "text": raw})
		if data.get("accepted") is bool and not data.accepted:
			%OathPreview.text = str(data.get("reason", "AI 拒绝了这个誓约。"))
			%AIStatus.text = "AI 已明确拒绝，未改用本地判定。"
			busy = false
			render()
			return
		if data.get("accepted") == true and data.get("oath") is Dictionary:
			result = data.oath.duplicate(true)
			result.text = raw
			result.source = "真实AI"
			if not result.get("explanation") is String or result.explanation.length() > 500 or WorldRules.set_oath(state, result).has("error"):
				data = {"error": "AI 誓约格式无效"}
			else:
				%AIStatus.text = "誓约条件由真实 AI 判定。"
		else:
			data = {"error": data.get("error", "AI 誓约格式无效")}
		if data.has("error"):
			%AIStatus.text = "AI 未生效：%s。改用本地模拟。" % data.error
			result = WorldRules.parse_oath(raw)
	else:
		result = WorldRules.parse_oath(raw)
	if result.has("error"):
		%OathPreview.text = result.error
	else:
		pending = result
		var c = WorldRules.city(state, state.current)
		%OathPreview.text = "%s\n%s · %s，离任保留。" % [Guidance.describe(c,result),result.source, "将替换"+c.name+"原誓" if c.oath != null else "将为"+c.name+"立誓"]
		%Tabs.get_child(1).ensure_control_visible.call_deferred(%ConfirmButton)
	busy = false
	render()

func confirm_oath() -> void:
	if pending.is_empty() or busy or state.ended or %EchoDialog.visible:
		return
	var next = WorldRules.set_oath(state, pending)
	if next.has("error"):
		%OathPreview.text = next.error
		return
	state = next
	var local = Stories.port(WorldRules.city(state,state.current))
	%Tabs.get_child(1).scroll_vertical = 0
	%Footer.text = "%s　「%s」" % [local.writer,local.pledge]
	clear_pending()
	%OathInput.text = ""
	render()

func dispatch_envoy(action: String, leaving: bool) -> void:
	var map = %WorldMap
	var actor = map.envoy
	if not actor.fast:
		map.focus_home()
	var label = site_labels.get(action,"送出休战书")
	var place = actor.village.FIELDS[state.current] if action=="farm" else actor.village.NAMES[action]
	%JourneyStatus.text = "使者前往" + place + " · " + label
	await actor.walk(action)
	%JourneyStatus.text = label + " · " + actor.village.WORK[action]
	await actor.play("work",0.56)
	if leaving:
		%JourneyStatus.text = "任期已满 · 使者返回码头"
		await actor.walk("dock")
		%JourneyStatus.text = "解缆启航"
		if not actor.fast:
			await map.passage.sail("depart",0.62)
			if not actor.fast:
				%JourneyStatus.text = "穿过雾海 · 顺风前行"
				await map.passage.sail("crossing",1.36)

func perform(action: String, target_id: String = "") -> void:
	if busy or state.ended or %EchoDialog.visible:
		return
	busy = true
	selected = state.current
	clear_pending()
	render()
	var before = state
	var next = rules.advance(state, action, target_id)
	if next.has("error"):
		%AIStatus.text = next.error
		%Footer.text = WorldRules.city(state,state.current).name + " · " + next.error
		busy = false
		render()
		return
	var resolution_notes: Array[String] = []
	if %AIEnabled.button_pressed:
		%AIStatus.text = "正在请求本轮 AI 世界影响……"
		var data: Dictionary = await %AIClient.request("turn", {"before": before, "state": next, "action": action})
		var applied = data if data.has("error") else WorldRules.apply_ai_turn(next, data, before)
		if applied.has("error"):
			%AIStatus.text = "AI 未生效：%s；本轮使用本地规则。" % applied.error
		else:
			next = applied
			%AIStatus.text = "本轮真实 AI 已判定城市影响；每指标限制为 ±3。"
		resolution_notes.append(%AIStatus.text)
		if next.ended:
			%AIStatus.text = "正在请求 AI 终章航记……"
			var ending: Dictionary = await %AIClient.request("ending", {"state": next})
			if valid_ending(ending):
				next.ending.source = "真实AI"
				next.ending.commentary = ending.text
				next.ending.aiEvidence = ending.evidence
				%AIStatus.text = "真实 AI 航记已生成；历史证据可导出核对。"
			else:
				%AIStatus.text = "最终 AI 结算未生效：%s；显示本地历史结算。" % ending.get("error", "结局格式无效")
			resolution_notes.append(%AIStatus.text)
		%AIStatus.text = "\n".join(resolution_notes)
	last_turn_status = "\n".join(resolution_notes) if not resolution_notes.is_empty() else "本轮使用本地规则模拟。"
	var leaving = next.current != before.current
	await dispatch_envoy(action,leaving)
	%Footer.text = last_turn_status.replace("\n", " ") if %AIEnabled.button_pressed else "第%d轮的来信已收进航记。" % next.turn
	letters[next.turn] = Stories.dispatch(config,before,next)
	if leaving:
		%OathInput.text = ""
		%Tabs.current_tab = 0
		%Tabs.get_child(0).scroll_vertical = 0
	state = next
	selected = state.current
	if not %WorldMap.envoy.fast:
		render(not leaving)
		if leaving:
			%WorldMap.focus_home()
			%JourneyStatus.text = "靠岸 · " + WorldRules.city(state,state.current).name
			await %WorldMap.passage.sail("arrive",0.72)
		else:
			await %WorldMap.envoy.play("settle",0.44)
	busy = false
	render()
	open_echo()

func open_echo() -> void:
	if busy or state.turn == 0 or %EchoDialog.visible:
		return
	%EchoDialog.present(state, get_viewport_rect().size, last_turn_status, config.fog_enabled, letters[state.turn])

func _on_echo_closed() -> void:
	call_deferred("_after_echo_closed")

func _after_echo_closed() -> void:
	if state.ended:
		ending_revealed = true
		render()
		%WorldMap.overview()
		%EndingHeading.grab_focus()
	elif state.turn > 0:
		%OpenEchoButton.grab_focus()

func render_diplomacy(c: Dictionary, can_act: bool) -> void:
	%TerritoryStatus.text = "%s 型 · 朝向 %.1f° · %s %.2f°/轮\n世界种子 %d" % [c.territory.shape, c.territory.angle, "顺时针" if c.territory.spin > 0 else "逆时针", abs(c.territory.spin), state.seed]
	var vision = WorldVision.visibility(state, config.fog_enabled)
	if config.fog_enabled and not vision.global:
		%TerritoryStatus.text = "%s 型 · 朝向 %.1f° · %s %.2f°/轮" % [c.territory.shape, c.territory.angle, "顺时针" if c.territory.spin > 0 else "逆时针", abs(c.territory.spin)]
	if c.get("beacon") != null:
		%TerritoryStatus.text = "%s 型 · 朝向 %.1f°\n灯塔永久点亮：中心与旋转固定" % [c.territory.shape, c.territory.angle]
	var lines: Array[String] = []
	for pair in WorldRules.connections(state):
		if pair.a != c.id and pair.b != c.id:
			continue
		if not WorldVision.pair_visible(state, vision, pair):
			continue
		var other = WorldRules.city(state, pair.b if pair.a == c.id else pair.a)
		if WorldVision.level(vision, other.id) == "center":
			lines.append("%s：贸易 · 只可见城市中心" % other.name)
			continue
		var routes = {"贸易":"商船往来","休战":"暂时停战","冲突":"争夺物资","隔绝":"航程过远"}
		var line = "%s　%s · 间距 %.2f 格" % [other.name, routes.get(pair.type,pair.type), pair.gap / TerritoryRules.CELL]
		if pair.overlapArea > 0:
			var percentage: float = pair.overlapRatio * 100
			line += " · 重叠 " + ("<0.1%" if percentage < 0.1 else "%.1f%%" % percentage)
		if pair.type == "冲突":
			var loss = WorldRules.conflict_loss(pair)
			line += "\n按当前重叠，双方粮食−%d、安定−%d、繁荣−1，漂移后结算。" % [loss,loss]
		if pair.has("truceUntil"):
			line += " · 休战至第%d轮" % pair.truceUntil
		lines.append(line)
	%Relations.text = "\n".join(lines)
	if lines.is_empty():
		%Relations.text = "迷雾中没有可观察的邻接领土或贸易城市。"
	var old_target = ""
	if %DiplomacyTarget.selected >= 0:
		old_target = str(%DiplomacyTarget.get_item_metadata(%DiplomacyTarget.selected))
	%DiplomacyTarget.clear()
	var targets = WorldRules.diplomacy_targets(state)
	for target in targets:
		var index = %DiplomacyTarget.item_count
		%DiplomacyTarget.add_item("%s　↔　%s" % [c.name,target.name])
		%DiplomacyTarget.set_item_metadata(index, target.id)
		if target.id == old_target:
			%DiplomacyTarget.select(index)
	if targets.is_empty():
		%DiplomacyTarget.add_item("当前没有可调停的领地冲突")
	%DiplomacyTarget.disabled = not can_act or targets.is_empty()
	%MediateButton.disabled = not can_act or targets.is_empty() or c.trade < WorldRules.DIPLOMACY_COST
	if targets.is_empty():
		%DiplomacyHint.text = "当前没有需要调停的冲突。"
		for pact in state.truces:
			if c.id in [pact.a,pact.b] and pact.until >= state.turn:
				%DiplomacyHint.text = "休战期间，签约双方暂停争夺与通商。与其他城的往来照常。"
				break
	elif c.trade < WorldRules.DIPLOMACY_COST:
		%DiplomacyHint.text = "还缺 %d 繁荣。可先在集市交易，或采伐换取物资。" % (WorldRules.DIPLOMACY_COST-c.trade)
	else:
		%DiplomacyHint.text = "从本轮起，两城暂停争夺与通商三轮。与其他城的往来照常。"

static func valid_ending(data: Dictionary) -> bool:
	if not data.get("title") is String or data.title.length() > 100 or not data.get("text") is String or data.text.length() > 6000 or not data.get("evidence") is Array or data.evidence.size() > 20:
		return false
	for e in data.evidence:
		if not e is String or e.length() > 1000:
			return false
	return true

func export_history(path: String) -> bool:
	var file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		%Footer.text = "导出失败：无法写入所选位置。"
		return false
	var archive = state.duplicate()
	archive.letters = letters.values()
	file.store_string(JSON.stringify(archive, "  "))
	var success = file.get_error() == OK
	file.close()
	%Footer.text = "完整历史已导出：" + path if success else "导出失败：文件写入未完成。"
	return success

func show_ending() -> void:
	if not state.ended:
		return
	var ending = state.ending
	var text = "[color=#e2bd79][font_size=28]%s[/font_size][/color]\n%s\n\n%s\n\n[color=#e2bd79]六城留声[/color]\n" % [escape_bb(ending.title), escape_bb(ending.source), escape_bb(ending.text)]
	for city in state.cities:
		var local = Stories.port(city)
		var fate = CityEconomy.outcome(city,true).title
		text += "\n[color=#%s]%s · %s[/color]　屏障 %d/6　安定 %d　粮食 %d\n" % [local.color,escape_bb(city.name),fate,city.barrier,city.peace,city.food]
		text += "%s写道，%s\n" % [local.writer,Stories.fate(city,fate)] if city.visits > 0 else "使者的船从未在这里靠岸。\n"
	text += "\n[color=#e2bd79]航记摘录[/color]\n"
	if ending.has("commentary"):
		text += "AI 补记\n" + escape_bb(ending.commentary) + "\n"
		for claim in ending.aiEvidence:
			text += escape_bb(claim) + "\n"
		text += "\n本地记录\n"
	for evidence in ending.evidence:
		var excerpt = evidence
		for turn in letters:
			if excerpt.begins_with("第%d轮：你在" % turn):
				var note = letters[turn]
				excerpt = "第%d轮 · %s　%s　%s" % [turn,note.city,note.title,note.net]
				break
		text += "\n" + escape_bb(excerpt) + "\n"
	%EndingDialog.get_node("Content").text = text
	var bounds = get_viewport_rect().size
	%EndingDialog.popup_centered(Vector2i(minf(800, bounds.x - 48), minf(720, bounds.y - 48)))

func book_action(action: StringName) -> void:
	match action:
		"page":
			open_page(not reading_index)
		"replay":
			%RulesDialog.hide()
			start_prologue()

func show_rules() -> void:
	if busy:
		return
	open_page(true)
	var bounds = get_viewport_rect().size
	%RulesDialog.popup_centered(Vector2i(minf(780, bounds.x - 48), minf(720, bounds.y - 48)))

func open_page(index: bool) -> void:
	reading_index = index
	page_button.text = "完整规则" if index else "名词索引"
	%RulesDialog.title = "群岛誓典 · " + ("名词索引" if index else "完整规则")
	var page: RichTextLabel = %RulesDialog.get_node("Content")
	page.text = glossary() if index else rule_text()
	page.scroll_to_line(0)

func glossary() -> String:
	var text = "[color=#e2bd79][font_size=24]致巡行六城的神使[/font_size][/color]\n每到一城，先与城民立誓，再经营城池、筑起屏障。终潮时，只有屏障完整的城市能留下来。\n"
	var entries = [
		["驻守与行动力", "每城驻守六轮。治理或调停一次花 1 点行动力，推进一轮。用尽后自动启航，优先前往最近的未访城市。查看、立誓和点灯都不耗行动力。"],
		["誓约与圣坛", "点圣坛，选一句誓词或亲手写下，查验后确认。每城只留一誓，离任后仍在。轮初不满足条件时，誓约暂时休眠。"],
		["混沌与屏障", "第 16 轮起，混沌逐渐侵蚀未受庇护城市的生态。点选基座查看修筑条件，修满六座才能合拢屏障。离任不会丢失进度。"],
		["迷雾与灯塔", "雾中可见本城、接壤或重叠的领土和通商城中心。点灯%s，全图亮至下次行动结算。岛屿永久停止漂移和旋转。灯塔无法抵挡混沌。" % ("消耗" + CityEconomy.describe(config.beacon_cost," ") if not config.beacon_cost.is_empty() else "免费")],
		["争夺与休战", "岛屿可以相互穿过，重叠时双方损失粮食、安定和繁荣。在「领地外交」选择对方，花 %d 繁荣调停，双方从本轮起休战三轮。" % WorldRules.DIPLOMACY_COST],
		["终潮", "第 60 轮，六城皆失守为「长夜」，部分获救为「孤光」，六城皆受庇护为「共誓」。"]
	]
	for entry in entries:
		text += "\n[color=#e2bd79][b]%s[/b][/color]\n%s\n" % entry
	return text + "\n[color=#e2bd79]翻到「完整规则」，可查阅%s的行动收支、誓约条件与市民事件。[/color]" % escape_bb(WorldRules.city(state,state.current).name)

func rule_text() -> String:
	var text = "[color=#e2bd79][font_size=24]城市终将远行，你留下什么不变？[/font_size][/color]\n\n点击本城建筑或右侧行动卡派遣使者。缩至远景时先点建筑靠近，再点一次执行。快速模式可跳过演出。每次有效行动推进一轮，未被固定的城市继续漂移与旋转；查看和立誓不消耗轮次。每六轮启航，先去最近的未驻守城市。第30轮结束抵达第六城，第36轮起就近回访其他城市。第60轮结算，不再迁城。每局随机四格板块、朝向和旋转速度，允许重叠穿过，不阻挡或合并。\n\n"
	text += "[color=#e2bd79]看懂岛上的变化[/color]\n田边的粮袋、港口的货箱、议事厅的旗帜和林间花草会随城况变化。悬停右侧四项指标可查看对应关系。粮食达到65且安定达到60时，议事厅挂起节灯。海岸的紫色裂隙代表混沌入侵，屏障合拢后消退。\n\n"
	text += "[color=#e2bd79]抵御混沌[/color]\n1–15轮初潮，16–30轮每三轮侵蚀一次，31–45轮每两轮一次，46–60轮每轮一次。每期首轮开始，未完成屏障的城市每次损失%d生态。生态誓约可以抑制损失，灯塔只能驱散迷雾。\n第60轮只看屏障达到6/6的城市数。无城获救为长夜，部分获救为孤光，全部获救为共誓。所有未受庇护的城市都将衰败。\n\n" % config.erosion_loss
	var home = WorldRules.city(state,state.current)
	text += "[color=#e2bd79]城市治理[/color]\n%s · 当前誓约下的收支\n" % escape_bb(home.name)
	for action in config.actions:
		var spec = Stories.action(home,rules.action_spec(home,action.id))
		text += "%s（%s）　支付%s，获得%s。\n" % [escape_bb(spec.name),escape_bb(action.title),CityEconomy.describe(spec.cost,"−") if not spec.cost.is_empty() else "无",CityEconomy.describe(spec.gain,"+") if not spec.gain.is_empty() else "无直接收益"]
	text += "\n所有行动先完整支付，资源不足、重复公开秘密或屏障已完成时不耗回合。每轮基础粮食消耗2。每项治理和调停消耗1行动力，六次后迁城。已修好的基座永久保留。禁火、禁谎、偿债与五种守护共用唯一誓约槽，按轮初条件生效。守护不返还主动支付的成本。\n"
	text += "\n[color=#e2bd79]誓约圣坛[/color]\n点预设可直接预览。也可写下誓词，查验后再确认。每城只保留一条，替换与查看不推进时间；离任后保留。\n本地支持五种守护和三种旧城法则，每次只能选择一项。实行条件按轮初状态判断；数值保护以轮初值减主动支付成本为下限。位置誓约恢复时回到立誓坐标。\n"
	for key in WorldRules.OATH_RULES:
		text += "%s：%s。\n" % [WorldRules.OATH_TYPES[key], WorldRules.OATH_RULES[key][2]]
	text += "\n[color=#e2bd79]十种市民事件[/color]\n每轮在刚治理的城市触发一个；按以下顺序选择首个满足条件且未发生的事件。\n"
	for e in config.events:
		text += "%s：%s；%s。\n" % [escape_bb(e.title), escape_bb(e.condition), "可重复" if e.repeat else "每城最多一次"]
	text += "\n[color=#e2bd79]领地关系、外交与 AI[/color]\n每格64单位，按旋转多边形的实际重叠面积和边界间距判断关系。重叠争夺双方粮食、安定和繁荣；未重叠且间距不超过一格时贸易，远离所有领地时隔绝。贸易每城每轮合计封顶4粮食、8繁荣。\n外交调停需8繁荣并推进一轮，选择当前重叠且未休战的其他城市；从本轮起休战三轮，双方不争夺、不贸易，与第三城互动照常。\n默认完整离线运行。真实 AI 需启动 tools/godot-proxy.mjs，密钥只保存在代理端；请求失败会明确回退。\n\n[color=#e2bd79]进度与导出[/color]\n导出 JSON 包含种子、领地形状/角度/角速度、外交协议、支付成本、任期结果、全部行动和逐轮快照。关闭或重开世界会清空进度，暂不支持读档。"
	text += "\n\n[color=#e2bd79]迷雾与灯塔[/color]\n默认只能看见当前治理城市的领土、与它实际接触或重叠的领土，以及通商城市的中心点；贸易中心不显示领土，接壤城市不显示城内指标。选择其他可见领土不会扩大视野，迷雾只影响视野，不影响迁城。\n点亮灯塔支付%s，不推进轮次，也不触发市民事件。灯塔在本局永久点亮，中心与旋转都固定，离任后仍保留。每城只可点亮一次。固定位置会影响城市间距离，可能改变初访顺序和回访路线。旧位置誓约不会覆盖灯塔的固定坐标。\n点亮时立即获得当前轮的全图视野；查看、立誓、失败操作均不消耗，下一次成功行动结算后恢复迷雾。灯塔不持续提供远方视野。完整JSON导出仍包含隐藏世界数据，供复盘调试。" % (CityEconomy.describe(config.beacon_cost, "−") if not config.beacon_cost.is_empty() else "无")
	return "[color=#e2bd79]海图操作[/color]\n滚轮以指针为中心缩放，按住左键或中键拖动。点击岛屿或城名在海图上查看情报。右栏始终治理当前驻守的城市。全景仅展示当前可见的城市，定位本城可回到治理城市。\n\n" + text
