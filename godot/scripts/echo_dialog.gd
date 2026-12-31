extends AcceptDialog
const Stories = preload("res://scripts/city_stories.gd")

func _ready() -> void:
	%InteractionToggle.toggled.connect(func(expanded):
		%InteractionSummary.visible = expanded
		%InteractionToggle.text = "附页  ·  收支与各城往来  ▾" if expanded else "附页  ·  收支与各城往来  ▸")

static func escaped(text: String) -> String:
	return text.replace("[", "[lb]")

func present(state: Dictionary, bounds: Vector2, resolution: String, fog_enabled: bool, note: Dictionary) -> void:
	if state.turn == 0 or visible:
		return
	var c = WorldRules.city(state,state.lastAction.city)
	var local = Stories.port(c)
	var leaving = not note.destination.is_empty()
	title = "第 %02d 轮　·　%s来信" % [state.turn,c.name]
	var button = get_ok_button()
	button.theme_type_variation = &"GoldButton"
	button.text = "翻开群岛终章" if state.ended else ("启航去" + note.destination if leaving else "回到" + c.name)
	%InteractionToggle.set_pressed_no_signal(false)
	%InteractionToggle.text = "附页  ·  收支与各城往来  ▸"
	%InteractionSummary.hide()
	var ink = "[color=#%s]" % local.color
	%Ribbon.color = Color(local.color)
	%Ribbon.pivot_offset = Vector2.ZERO
	%Ribbon.scale.x = 0.01
	create_tween().tween_property(%Ribbon,"scale:x",1.0,0.28).set_trans(Tween.TRANS_SINE)
	var body = ink + "[font_size=23]%s[/font_size][/color]    [color=#a3bcb8]%s[/color]\n" % [escaped(note.title),escaped(local.place)]
	body += "\n使者，\n%s\n" % escaped(note.reply)
	if not note.event.is_empty():
		body += "\n" + escaped(note.event) + "\n"
	body += "[right]" + ink + "—— " + escaped(local.writer) + "[/color][/right]\n"
	for sign_text in note.signs:
		body += "[color=#edcf92]" + escaped(sign_text) + "[/color]\n"
	%Balance.text = "%s本轮净变化　%s" % [c.name,note.net]
	var appendix: Array[String] = [resolution, "行动支付　" + (CityEconomy.describe(state.lastAction.cost,"−") if not state.lastAction.cost.is_empty() else "无")]
	for event in state.events:
		var amounts: Array[String] = []
		for key in event.effect:
			amounts.append("%s%+d" % [WorldRules.METRICS[key],event.effect[key]])
		appendix.append("%s · %s　%s" % [event.name,event.condition,"　".join(amounts) if not amounts.is_empty() else "无额外收支"])
	var news: Array[String] = []
	for record in WorldVision.history_for_player(state,fog_enabled):
		if record.turn != state.turn:
			continue
		match record.kind:
			"距离变化":
				var ports = record.text.get_slice("：",0).replace("↔","与")
				var change = "已随海流分开，岸线相距超过一格。"
				if record.text.contains("→休战"):
					change = "的外交调停协议开始生效。"
				elif record.text.contains("→冲突"):
					change = "的岛岸交叠，两城开始争夺物资。"
				elif record.text.contains("→贸易"):
					change = "靠近了，商船开始往返。"
				if record.text.begins_with(c.name+"↔") or record.text.contains("↔"+c.name+"："):
					news.append(ports+change)
				appendix.append(record.text)
			"AI屏障复核","AI判定","AI影响":
				appendix.append(record.text)
	if not news.is_empty():
		body += "\n[color=#e6c58a]港口消息[/color]　" + escaped(" ".join(news)) + "\n"
	if leaving or state.ended:
		var result = c.barrierResults[-1]
		body += "\n[color=#e6c58a]六轮任期结束　·　%s　屏障 %d/6[/color]\n%s\n" % [result.title,result.barrier,escaped(Stories.fate(c,result.title) if not state.ended else "潮水退了。翻开航记的最后一页，看看哪些城还亮着灯。")]
		appendix.append("离任时　安定 %d　粮食 %d　繁荣 %d　生态 %d" % [result.peace,result.food,result.trade,result.ecology])
		if leaving:
			body += "\n[color=#e6c58a]下一站　%s%s[/color]　%s" % ["初访" if note.first_visit else "重返",escaped(note.destination),escaped(note.arrival)]
		else:
			body += "\n六十轮的航程到此结束。六座城的信，已按日期装订成册。"
	for line in WorldVision.interactions_for_player(state,fog_enabled):
		appendix.append(line)
	%EchoBody.text = body
	%InteractionSummary.text = escaped("\n\n".join(appendix))
	var height = 542 if leaving or state.ended else 380
	height += note.signs.size()*26 + mini(news.size(),3)*28
	popup_centered(Vector2i(minf(670,bounds.x-56),minf(height,bounds.y-94)))
	%BodyScroll.scroll_vertical = 0
	button.grab_focus()
