class_name WorldRules
extends RefCounted
## Deterministic, JSON-compatible rules. Rendering never writes to this state.
const LIMIT = 60
const TENURE = 6
const DRIFT_SPEED = 4
const DIPLOMACY_COST = 8
const TRUCE_TURNS = 3
const METRICS = {"food": "粮食", "peace": "安定", "trade": "繁荣", "ecology": "生态"}
const OATH_TYPES = {"anchor": "固定城市位置", "food": "守护粮食储备", "peace": "守护社会安定", "trade": "守护贸易繁荣", "ecology": "守护生态", "fire": "城内不得燃火", "silence": "城民不得说谎", "memory": "所有债务必须偿还"}
const OATH_RULES = {
	"anchor": ["peace", 35, "安定≥35；每轮消耗1繁荣"],
	"food": ["trade", 30, "繁荣≥30；每轮消耗1繁荣"],
	"peace": ["food", 25, "粮食≥25；每轮消耗1粮食"],
	"trade": ["peace", 40, "安定≥40；每轮消耗1生态"],
	"ecology": ["food", 30, "粮食≥30；每轮消耗1繁荣"],
	"fire": ["peace", 35, "安定≥35；采集改为繁荣+9、生态−4；修复不耗生态，但仅+1屏障。无额外每轮消耗"],
	"silence": ["peace", 35, "安定≥35；调查安定+11；公开秘密的安定代价升至24。无额外每轮消耗"],
	"memory": ["peace", 35, "安定≥35；修复消耗24繁荣、9粮食、4生态、5安定，屏障+3。无额外每轮消耗"]}
const PHASES = ["初潮", "混沌渐近", "侵蚀", "长夜将至"]
const INTERVALS = [0, 3, 2, 1]
var config: WorldConfig

static func phase(turn: int) -> int:
	return clampi(floori((turn - 1) / 15.0), 0, 3)

static func erosion_due(turn: int) -> bool:
	var interval = INTERVALS[phase(turn)]
	return interval > 0 and ((turn - 1) % 15) % interval == 0

static func sheltered(s: Dictionary) -> int:
	return s.cities.filter(func(c): return c.barrier >= 6).size()

static func remaining(s: Dictionary) -> int:
	return 0 if s.ended else TENURE - int(s.turn) % TENURE

static func oath_fee(kind: String) -> String:
	if CityEconomy.LEGACY_LAWS.has(kind):
		return ""
	return "food" if kind == "peace" else ("ecology" if kind == "trade" else "trade")

func _init(data: WorldConfig = null) -> void:
	config = data if data != null else load("res://data/world.tres")

func initial(seed: int = -1) -> Dictionary:
	if seed < 0:
		seed = randi()
	seed = seed & 0xffffffff
	var rng = TerritoryRules.RandomStream.new(seed)
	var cities: Array = []
	for i in config.cities.size():
		var d = config.cities[i]
		cities.append({"id": d.id, "name": d.city_name, "x": float(d.start.x), "y": float(d.start.y),
			"origin": {"x": float(d.start.x), "y": float(d.start.y)},
			"territory": TerritoryRules.create_territory(rng),
			# Store rule velocities as decimal doubles, avoiding Vector2 float32 drift.
			"vx": snappedf(d.velocity.x, 0.000001), "vy": snappedf(d.velocity.y, 0.000001),
			"lore": d.lore, "food": d.food, "peace": d.peace, "trade": d.trade,
			"ecology": d.ecology, "barrier": 0, "revealed": false, "barrierResults": [], "beacon": null, "oath": null, "visits": 1 if i == 0 else 0, "eventSeen": []})
	return {"seed": seed, "truces": [], "fullVisionTurn": -1, "turn": 0, "current": cities[0].id, "visited": [cities[0].id], "ended": false,
		"ending": null, "events": [], "history": [{"turn": 0, "kind": "开端",
		"text": "你成为造物主的使者，抵达余烬城。每座城市都在漂移，唯有誓约可能留下不变之物。"}], "cities": cities}

static func city(s: Dictionary, id: String) -> Dictionary:
	for c in s.cities:
		if c.id == id:
			return c
	return {}

static func distance(a: Dictionary, b: Dictionary) -> float:
	return sqrt(pow(a.x - b.x, 2) + pow(a.y - b.y, 2))

# Geography drives local events even when that neighbor has already been visited.
static func nearest(s: Dictionary, id: String = "", exclude: Array = []) -> Dictionary:
	if id.is_empty():
		id = s.current
	var from = city(s, id)
	var best: Dictionary = {}
	var best_distance = INF
	for c in s.cities:
		if c.id == id or c.id in exclude:
			continue
		var d = distance(from, c)
		if d < best_distance or (d == best_distance and str(c.id) < str(best.id)):
			best = c
			best_distance = d
	return best

static func destination(s: Dictionary) -> Dictionary:
	var unvisited = nearest(s, s.current, s.visited)
	return nearest(s) if unvisited.is_empty() else unvisited

static func connections(s: Dictionary) -> Array:
	var links: Array = []
	for i in s.cities.size():
		for j in range(i + 1, s.cities.size()):
			var a = s.cities[i]
			var b = s.cities[j]
			var pair = TerritoryRules.relation(a, b).duplicate()
			pair.merge({"a": a.id, "b": b.id, "distance": int(floor(distance(a, b) + 0.5))})
			var truce = truce_for(s, a.id, b.id)
			if not truce.is_empty():
				pair.type = "休战"
				pair.truceUntil = truce.until
			links.append(pair)
	return links

static func truce_for(s: Dictionary, a: String, b: String) -> Dictionary:
	for truce in s.get("truces", []):
		if truce.until >= s.turn and ((truce.a == a and truce.b == b) or (truce.a == b and truce.b == a)):
			return truce
	return {}

static func conflict_loss(pair: Dictionary) -> int:
	return mini(4, 1 + int(floor(pair.overlapRatio * 4)))

static func diplomacy_targets(s: Dictionary) -> Array:
	var targets: Array = []
	var current = city(s, s.current)
	for c in s.cities:
		if c.id != s.current and TerritoryRules.relation(current, c).type == "冲突" and truce_for(s, s.current, c.id).is_empty():
			targets.append(c)
	return targets

static func isolated(s: Dictionary, c: Dictionary) -> bool:
	for other in s.cities:
		if other.id != c.id and TerritoryRules.relation(c, other).gap <= TerritoryRules.CELL:
			return false
	return true

static func parse_oath(raw: String) -> Dictionary:
	var text = raw.strip_edges()
	if text.is_empty() or text.length() > 160:
		return {"error": "请填写1–160字的誓约。"}
	var forbidden = RegEx.create_from_string("毁灭|杀光|无限|全能|永生|无敌")
	if forbidden.search(text):
		return {"error": "请限定一个可守护的事物。"}
	var patterns = {"fire": "不得燃火|禁止燃火|禁火", "silence": "不得说谎|禁止说谎|禁谎", "memory": "债务|偿债", "anchor": "位置|原地|不.{0,3}漂移|停止.{0,3}移动|不.{0,3}移动|坐标",
		"food": "粮|饥饿|饥荒|食物|饱腹", "peace": "和平|交战|战争|安定|冲突|争斗",
		"trade": "贸易|繁荣|商贸|经济", "ecology": "生态|森林|树木|自然|林地"}
	var matches: Array = []
	for key in patterns:
		if RegEx.create_from_string(patterns[key]).search(text):
			matches.append(key)
	if matches.size() != 1:
		return {"error": "每城只能固定一项，请缩小誓约范围。" if not matches.is_empty() else "本地模拟不能理解此誓约，请明确包含位置、粮食、和平、繁荣、生态、不得燃火、不得说谎或偿债。"}
	var type = matches[0]
	var rule = OATH_RULES[type]
	return {"text": text, "type": type, "condition": {"metric": rule[0], "min": rule[1]}, "explanation": rule[2], "source": "本地模拟"}

static func oath_active(c: Dictionary) -> bool:
	return c.get("oath") != null and c[c.oath.condition.metric] >= c.oath.condition.min

static func set_oath(state: Dictionary, oath: Dictionary) -> Dictionary:
	if state.ended:
		return {"error": "世界已结算，请重新开始。"}
	var condition = oath.get("condition", {})
	if not condition is Dictionary:
		return {"error": "誓约判定无效"}
	var minimum = condition.get("min", -1)
	if not OATH_TYPES.has(oath.get("type", "")) or not METRICS.has(condition.get("metric", "")) or not (minimum is float or minimum is int) or not is_finite(float(minimum)) or minimum < 0 or minimum > 100 or not oath.get("text", "") is String or oath.get("text", "").strip_edges().is_empty() or oath.text.length() > 160:
		return {"error": "誓约判定无效"}
	var s = state.duplicate(true)
	var c = city(s, s.current)
	c.oath = oath.duplicate(true)
	c.oath.anchor = {"x": c.x, "y": c.y}
	c.oath.createdAt = s.turn
	log_entry(s, "立誓", "%s：「%s」→%s。实行条件：%s。离任后保留，不推进时间。" % [c.name, oath.text, OATH_TYPES[oath.type], oath.get("explanation", "")], c.id)
	return s

static func change(c: Dictionary, delta: Dictionary) -> void:
	for key in delta:
		c[key] = clampi(int(c[key]) + int(delta[key]), 0, 100)

static func log_entry(s: Dictionary, kind: String, text: String, id: String = "") -> void:
	var entry = {"turn": s.turn, "kind": kind, "text": text}
	if not id.is_empty():
		entry.city = id
	s.history.append(entry)

static func enforce_oaths(s: Dictionary, before: Array) -> void:
	for c in s.cities:
		# A permanent beacon takes priority over an older/dormant location oath.
		if c.get("beacon") != null:
			c.x = c.beacon.anchor.x
			c.y = c.beacon.anchor.y
			c.territory.angle = c.beacon.anchor.angle
		var old: Dictionary = {}
		for b in before:
			if b.id == c.id:
				old = b
				break
		if old.is_empty() or not oath_active(old):
			continue
		if c.oath.type == "anchor":
			if c.get("beacon") == null:
				c.x = old.oath.anchor.x
				c.y = old.oath.anchor.y
		else:
			var key = old.oath.type
			if METRICS.has(key):
				var paid = 0
				if s.get("lastAction", {}).get("turn") == s.turn and s.lastAction.city == c.id:
					paid = s.lastAction.cost.get(key, 0)
				var restored = maxi(0, old[key] - paid - c[key])
				c[key] += restored
				if restored > 0 and s.get("lastAction",{}).get("city") == c.id:
					s.protectedAmount = s.get("protectedAmount", 0) + restored

static func event_matches(id: String, c: Dictionary, s: Dictionary) -> bool:
	match id:
		"hunger": return c.food < 25
		"unrest": return c.peace < 35
		"seed": return c.ecology >= 70
		"market":
			for pair in connections(s):
				if (pair.a == c.id or pair.b == c.id) and pair.type == "贸易":
					return true
			return false
		"refugees": return nearest(s, c.id).peace < 40
		"feast": return c.food >= 65 and c.peace >= 60
		"craft": return c.trade >= 60
		"isolation": return isolated(s, c)
		"torch": return oath_active(c)
		"watch": return true
	return false

func advance(state: Dictionary, action: String, target_id: String = "") -> Dictionary:
	if state.ended:
		return {"error": "世界已结算。"}
	var s = state.duplicate(true)
	var before: Array = s.cities.duplicate(true)
	var old_links = connections(s)
	var current = city(s, s.current)
	var result: Dictionary
	if action == "mediate":
		var target: Dictionary = {}
		for candidate in diplomacy_targets(s):
			if candidate.id == target_id:
				target = candidate
		if target.is_empty():
			return {"error": "请选择当前领地重叠且未休战的其他城市"}
		if current.trade < DIPLOMACY_COST:
			return {"error": "资源不足：外交调停需要8繁荣"}
		current.trade -= DIPLOMACY_COST
		s.truces = s.truces.filter(func(t): return t.until >= s.turn)
		s.truces.append({"a": current.id, "b": target.id, "from": s.turn + 1, "until": s.turn + TRUCE_TURNS})
		result = {"cost": {"trade": DIPLOMACY_COST}, "text": "与%s外交调停（繁荣−8），第%d至%d轮双方休战，暂停彼此冲突与贸易" % [target.name, s.turn + 1, s.turn + TRUCE_TURNS]}
	else:
		result = CityEconomy.apply(current, action_spec(current, action))
	if result.has("error"):
		return result
	s.turn += 1
	s.protectedAmount = 0
	s.erosion = {}
	s.maintenance = 0
	s.truces = s.truces.filter(func(t): return t.until >= s.turn)
	s.lastAction = {"turn": s.turn, "city": current.id, "action": action, "cost": result.cost}
	if not target_id.is_empty():
		s.lastAction.targetId = target_id
	var action_entry = {"turn": s.turn, "kind": "行动", "city": current.id, "cost": result.cost, "text": "你在%s%s。" % [current.name, result.text]}
	s.history.append(action_entry)
	for c in s.cities:
		if c.get("beacon") == null:
			c.territory.angle = fmod(c.territory.angle + c.territory.spin + 360, 360)
		var old = city({"cities": before}, c.id)
		if c.get("beacon") == null and (not oath_active(old) or c.oath.type != "anchor"):
			c.x += (c.vx + sin(s.turn / 5.0 + c.origin.x) * 1.1) * DRIFT_SPEED
			c.y += (c.vy + cos(s.turn / 6.0 + c.origin.y) * 1.1) * DRIFT_SPEED
			var radius = TerritoryRules.radius(c)
			if c.x < radius or c.x > 1000 - radius:
				c.vx *= -1
				c.x = clampf(c.x, radius, 1000 - radius)
			if c.y < radius or c.y > 600 - radius:
				c.vy *= -1
				c.y = clampf(c.y, radius, 600 - radius)
		change(c, {"food": -2})
		if oath_active(old):
			var fee = oath_fee(c.oath.type)
			if not fee.is_empty() and c[fee] > 0:
				c[fee] -= 1
				if c.id == current.id:
					s.maintenance = 1
	s.links = connections(s)
	s.interactions = []
	var income: Dictionary = {}
	for c in s.cities:
		income[c.id] = {"food": 0, "trade": 0}
	for i in s.links.size():
		var pair = s.links[i]
		var a = city(s, pair.a)
		var b = city(s, pair.b)
		var old = old_links[i]
		var note = ""
		if pair.type == "冲突":
			var severity = conflict_loss(pair)
			for c in [a, b]:
				change(c, {"food": -severity, "peace": -severity, "trade": -1})
			note = "领地资源争夺：重叠%.1f%%，双方粮食−%d、安定−%d、繁荣−1" % [pair.overlapRatio * 100, severity, severity]
		elif pair.type == "贸易":
			for c in [a, b]:
				var food = mini(2, 4 - income[c.id].food)
				var trade = mini(4, 8 - income[c.id].trade)
				change(c, {"food": food, "trade": trade})
				income[c.id].food += food
				income[c.id].trade += trade
			note = "近邻大量贸易：双方粮食+2、繁荣+4（每城每轮贸易合计上限粮食+4、繁荣+8）"
		elif pair.type == "休战":
			note = "外交休战至第%d轮（含），双方暂停冲突和贸易" % pair.truceUntil
		if old.type != pair.type:
			log_entry(s, "距离变化", "%s↔%s：%s→%s；领地间距%.1f。" % [a.name, b.name, old.type, pair.type, pair.gap])
		if not note.is_empty():
			var text = "%s↔%s：%s。" % [a.name, b.name, note]
			s.interactions.append(text)
			s.history.append({"turn": s.turn, "kind": "领地互动", "pair": [a.id, b.id], "type": pair.type, "gap": pair.gap, "overlapRatio": pair.overlapRatio, "text": text})
	for c in s.cities:
		if isolated(s, c):
			change(c, {"trade": -1, "peace": -1})
	for e in config.events:
		if (e.repeat or not current.eventSeen.has(e.id)) and event_matches(e.predicate, current, s):
			if not e.repeat:
				current.eventSeen.append(e.id)
			change(current, e.effect)
			s.events = [{"name": e.title, "city": current.name, "text": e.text, "condition": e.condition, "effect": e.effect.duplicate()}]
			log_entry(s, "市民事件", "%s·%s：%s 触发条件：%s。" % [current.name, e.title, e.text, e.condition], current.id)
			break
	# A shield completed by this action already protects its city. Record the
	# gross loss before the oath floor, including cities behind the fog.
	if erosion_due(s.turn) and config.erosion_loss > 0:
		for c in s.cities:
			if c.barrier >= 6:
				continue
			var lost = mini(config.erosion_loss, c.ecology)
			c.ecology -= lost
			s.erosion[c.id] = lost
			log_entry(s, "混沌侵蚀", "%s · %s，生态−%d（誓约守护前）。" % [c.name,PHASES[phase(s.turn)],lost], c.id)
	enforce_oaths(s, before)
	if s.turn % TENURE == 0:
		var outcome = CityEconomy.outcome(current,s.turn == LIMIT)
		var record = {"turn": s.turn, "title": outcome.title, "text": outcome.text, "food": current.food, "peace": current.peace, "trade": current.trade, "ecology": current.ecology, "barrier": current.barrier}
		current.barrierResults.append(record)
		s.history.append({"turn": s.turn, "kind": "屏障结果", "city": current.id, "text": "%s·%s：%s 屏障%d/6，安定%d/100，粮食%d，繁荣%d，生态%d。" % [current.name, record.title, record.text, current.barrier, current.peace, current.food, current.trade, current.ecology], "result": record})
	s.history.append({"turn": s.turn, "kind": "世界快照", "cities": s.cities.duplicate(true), "text": "第%d轮世界状态已记录。" % s.turn})
	if s.turn == LIMIT:
		s.ended = true
		s.ending = local_ending(s)
	elif s.turn % TENURE == 0:
		var next = destination(s)
		var first_visit = not s.visited.has(next.id)
		s.current = next.id
		next.visits += 1
		if first_visit:
			s.visited.append(next.id)
		log_entry(s, "迁城", "六轮任期结束，离开%s，%s%s（距离%d）。旧城誓约继续生效。" % [current.name, "初访" if first_visit else "重返", next.name, int(floor(distance(current, next) + 0.5))])
	return s

func action_spec(c: Dictionary, action: String) -> Dictionary:
	return CityEconomy.spec(config, action, str(c.oath.type) if oath_active(c) else "")

func beacon_block(state: Dictionary) -> String:
	if state.ended:
		return "世界已结算，无法点亮灯塔。"
	var c = city(state, state.current)
	if c.get("beacon") != null:
		return "本城灯塔已永久点亮"
	var missing: Array[String] = []
	for key in config.beacon_cost:
		var amount = config.beacon_cost[key]
		if not METRICS.has(key) or not (amount is int or amount is float) or not is_finite(float(amount)) or amount != floor(amount) or amount < 0 or amount > 100:
			return "灯塔费用配置无效"
		if c[key] < amount:
			missing.append("%s需%d（现有%d）" % [METRICS[key], amount, c[key]])
	return "资源不足：" + "，".join(missing) if not missing.is_empty() else ""

func light_beacon(state: Dictionary) -> Dictionary:
	var blocked = beacon_block(state)
	if not blocked.is_empty():
		return {"error": blocked}
	var s = state.duplicate(true)
	var c = city(s, s.current)
	var cost = config.beacon_cost.duplicate()
	for key in cost:
		c[key] -= cost[key]
	c.beacon = {"litAt": s.turn, "anchor": {"x": c.x, "y": c.y, "angle": c.territory.angle}, "cost": cost}
	s.fullVisionTurn = s.turn
	log_entry(s, "灯塔", "%s永久点亮灯塔（支付%s）。中心与旋转永久固定，本轮获得全图视野；下一次成功行动后恢复迷雾，不推进轮次。" % [c.name, CityEconomy.describe(cost, "−") if not cost.is_empty() else "无"], c.id)
	s.history.append({"turn": s.turn, "kind": "灯塔快照", "cities": s.cities.duplicate(true), "fullVisionTurn": s.fullVisionTurn, "text": "灯塔点亮后的世界状态，不推进轮次。"})
	return s

static func local_ending(s: Dictionary) -> Dictionary:
	var values: Dictionary = {}
	for key in METRICS:
		var total = 0.0
		for c in s.cities:
			total += c[key]
		values[key] = int(floor(total / s.cities.size() + 0.5))
	var actions = s.history.filter(func(h): return h.kind == "行动")
	var vows = s.history.filter(func(h): return h.kind == "立誓")
	var completed = sheltered(s)
	var title = "长夜" if completed == 0 else ("共誓" if completed == s.cities.size() else "孤光")
	var endings = {
		"长夜":"最后一声潮响过后，再没有灯火回应。混沌越过残缺的基座，群岛尽数衰败。",
		"孤光":"海上的灯火一盏盏熄灭。只有屏障内还留着光，其余城镇已在混沌中衰败。",
		"共誓":"最后一次潮汐漫过礁石，六城的光在海面相接。混沌没能带走任何一座城。"}
	var text = "第六十轮，%d / %d 城受到庇护。%s" % [completed, s.cities.size(),endings[title]]
	text += "你亲历%d座城，留下%d次誓约记录。" % [s.visited.size(),vows.size()]
	var evidence: Array = []
	for h in s.history.filter(func(h): return h.kind == "屏障结果") + vows.slice(0, 6) + s.history.filter(func(h): return h.kind == "迁城").slice(-3) + s.history.filter(func(h): return h.kind == "领地互动").slice(-3) + s.history.filter(func(h): return h.kind == "距离变化").slice(-3) + actions.slice(-3):
		evidence.append("第%d轮：%s" % [h.turn, h.text])
	var barriers: Array = []
	for c in s.cities:
		var outcome = CityEconomy.outcome(c, true)
		barriers.append({"city": c.name, "title": outcome.title, "text": outcome.text, "barrier": c.barrier, "peace": c.peace, "food": c.food, "governed": c.visits > 0})
	return {"sheltered": completed, "title": title, "source": "本地模拟", "text": text, "values": values, "barriers": barriers, "evidence": evidence}

static func apply_ai_turn(state: Dictionary, data: Dictionary, before: Dictionary) -> Dictionary:
	if not data.get("summary") is String or data.summary.length() > 1500 or not data.get("effects") is Array or data.effects.size() > 6:
		return {"error": "AI响应格式无效"}
	var s = state.duplicate(true)
	var seen: Array = []
	for effect in data.effects:
		if not effect is Dictionary:
			return {"error": "AI城市影响无效"}
		var c = city(s, str(effect.get("cityId", "")))
		if c.is_empty() or seen.has(c.id) or not effect.get("reason") is String or effect.reason.length() > 300 or not effect.get("delta", {}) is Dictionary:
			return {"error": "AI城市影响无效或重复"}
		seen.append(c.id)
		var parts: Array = []
		for key in effect.get("delta", {}):
			var value = effect.delta[key]
			if not METRICS.has(key) or not (value is int or value is float) or not is_finite(float(value)) or value != floor(value) or abs(value) > 3:
				return {"error": "AI影响超出允许范围"}
			parts.append("%s %s%d" % [METRICS[key], "+" if value > 0 else "", value])
		change(c, effect.get("delta", {}))
		log_entry(s, "AI影响", "%s：%s；%s" % [c.name, effect.reason, "，".join(parts)], c.id)
	enforce_oaths(s, before.cities)
	if s.turn % TENURE == 0:
		var c = city(s, before.current)
		if not c.barrierResults.is_empty() and c.barrierResults[-1].turn == s.turn:
			var record = c.barrierResults[-1]
			var outcome = CityEconomy.outcome(c,s.ended)
			record.merge({"title": outcome.title, "text": outcome.text, "food": c.food, "peace": c.peace, "trade": c.trade, "ecology": c.ecology}, true)
			# JS structuredClone preserves this shared record; Godot duplicate(true)
			# duplicates each dictionary value, so explicitly restore its live reference.
			for entry in s.history:
				if entry.kind == "屏障结果" and entry.turn == s.turn and entry.city == c.id:
					entry.result = record
			log_entry(s, "AI屏障复核", "%s：%s，安定%d，粮食%d。" % [c.name, record.title, c.peace, c.food], c.id)
	log_entry(s, "AI判定", data.summary)
	s.history.append({"turn": s.turn, "kind": "AI后快照", "cities": s.cities.duplicate(true), "text": "真实AI影响结算后的世界状态。"})
	if s.ended:
		s.ending = local_ending(s)
	return s
