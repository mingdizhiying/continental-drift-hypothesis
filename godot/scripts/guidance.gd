extends RefCounted
## A suggestion only moves focus. Always consult the live cost under this oath.
const NAMES = {"anchor":"不动","food":"丰饶","peace":"和平","trade":"兴盛","ecology":"青林","fire":"禁火","silence":"真实","memory":"偿债"}
const SUPPLY = {"trade":["build","forest"],"food":["farm"],"peace":["investigate"],"ecology":["restore"]}

static func available(rules: WorldRules, c: Dictionary, id: String) -> bool:
	return CityEconomy.block(c,rules.action_spec(c,id)).is_empty()

static func supply(rules: WorldRules, c: Dictionary, key: String) -> String:
	for id in SUPPLY[key]:
		if available(rules,c,id):
			return id
	return ""

static func repair(rules: WorldRules, c: Dictionary) -> Array:
	var forge = rules.action_spec(c,"forge")
	if c.barrier >= 6:
		return ["光幕已经合拢。我们可以安心照料城里的人了。",""]
	if CityEconomy.block(c,forge).is_empty():
		return ["点亮六座基座，就能挡住混沌。" if c.barrier == 0 else "再点亮%d座基座，混沌就进不来了。" % (6-c.barrier),"forge"]
	if available(rules,c,"reveal") and c.barrier >= 4:
		return ["取回光核也能合拢屏障，但要付出安定的代价。","reveal"]
	for key in forge.cost:
		if c[key] < forge.cost[key]:
			var id = supply(rules,c,key)
			if id != "":
				return ["修复还缺%d点%s，先去备料吧。" % [forge.cost[key]-c[key],WorldRules.METRICS[key]],id]
	if available(rules,c,"reveal"):
		return ["物资不足。公开秘密能取回光核，却会动摇人心。","reveal"]
	return ["眼下无力修复。去圣坛看看能否改变城里的律法。","altar"]

static func advice(rules: WorldRules, s: Dictionary, c: Dictionary) -> Array:
	var last = WorldRules.remaining(s) == 1
	var plan = repair(rules,c)
	if last and plan[1] in ["forge","reveal"]:
		return ["最后一次行动了，还能再点亮基座。",plan[1]]
	if c.food < 12 and available(rules,c,"farm"):
		return ["仓里的粮食不多了，先备些口粮吧。","farm"]
	if c.trade >= WorldRules.DIPLOMACY_COST and not WorldRules.diplomacy_targets(s).is_empty():
		return ["邻城正和我们争夺物资，派使团去议和吗？","diplomacy"]
	if c.oath != null and not WorldRules.oath_active(c):
		var condition = c.oath.condition
		var id = supply(rules,c,condition.metric)
		return ["誓火暂熄。%s恢复到%d就能重燃。" % [WorldRules.METRICS[condition.metric],condition.min],id if id != "" else "altar"]
	if c.oath != null and not last:
		var condition = c.oath.condition
		var metric = condition.metric
		var id = supply(rules,c,metric)
		if c[metric] <= condition.min+2 and id != "":
			return ["%s低于%d，誓火就会熄灭。趁早补足吧。" % [WorldRules.METRICS[metric],condition.min],id]
	if c.oath == null and (c.barrier > 0 or last):
		return ["您走以后，我们该守住什么？立誓不耗行动力。","altar"]
	if c.barrier < 6:
		return plan
	for key in ["food","peace","ecology","trade"]:
		var id = supply(rules,c,key)
		if c[key] < 35 and id != "":
			return ["混沌已被挡住了。还请帮我们恢复%s。" % WorldRules.METRICS[key],id]
	return plan

static func describe(c: Dictionary, oath: Dictionary) -> String:
	var kind = oath.type
	var condition = oath.condition
	var metric = condition.metric
	var fee = WorldRules.oath_fee(kind)
	var effect = ""
	if kind == "anchor":
		effect = "灯塔已固定位置与朝向，立誓仍要支付维护费。" if c.beacon != null else "固定城市中心，岛屿仍会旋转。"
	elif fee != "":
		effect = "守住轮初%s，主动支付的部分不返还。" % WorldRules.METRICS[kind]
	else:
		effect = CityEconomy.LEGACY_LAWS[kind].detail.split("；",true,1)[1]
	var cost = "无维护费" if fee == "" else "每轮%s−1" % WorldRules.METRICS[fee]
	return "%s之誓  ·  %s %d/%d  ·  %s  ·  %s\n%s" % [NAMES[kind], WorldRules.METRICS[metric],c[metric],condition.min,"生效" if c[metric] >= condition.min else "休眠",cost,effect]
