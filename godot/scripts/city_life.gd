extends Node2D
## The city has no second simulation clock. Only ambient movement runs between turns.
const LIMITS = {"food":[25,65],"trade":[25,60],"peace":[35,60],"ecology":[30,70]}
const NAMES = {
	"food":["缺粮","温饱","仓廪充盈"],
	"trade":["市集萧条","开市","市集兴旺"],
	"peace":["人心不安","平稳","安居"],
	"ecology":["林地枯竭","林地平稳","草木繁茂"]}
const HINTS = {
	"food":"田边的粮袋随库存增减。粮食不足 25 时，作物稀疏，粮食达到 65 时堆起粮垛。",
	"trade":"繁荣低于 25 时商摊收起遮篷，达到 60 时增挂彩旗，码头堆起货箱。",
	"peace":"安定不足 35 时，议事厅升起警旗，行人减少。达到 60 时，街道上挂起彩带。",
	"ecology":"生态影响树木、水塘和草色。低于 30 时林地干枯，达到 70 时林间开花。"}
const ERRANDS = [["farm","investigate"],["restore","observe"],["build","dock"],["forest","build"],["forge","dock"],["reveal","farm"]]
const COATS = ["e55437","4185b7","b8558e","ffc85b","24967b","905dbc"]
var bands = {}
var supplies = {}
var routes: Array[Curve2D] = []
var cracks: Array[PackedVector2Array] = []
var time = 0.0
var elapsed = 0.0
var stage = 0
var cold_forge = false
var festival = false
var windmill = false
var hub = Vector2.ZERO

static func band(key: String, value: int) -> int:
	return int(value >= LIMITS[key][0]) + int(value >= LIMITS[key][1])

func configure(art, city: Dictionary, level: int, ended: bool) -> void:
	routes.clear()
	cracks.clear()
	supplies.clear()
	bands.clear()
	stage = 0
	cold_forge = false
	festival = false
	windmill = false
	visible = art.details and not (ended and not art.shield)
	set_process(visible)
	queue_redraw()
	if not visible:
		return
	for key in LIMITS:
		supplies[key] = city[key]
		bands[key] = band(key,city[key])
	cold_forge = city.oath != null and city.oath.type == "fire" and WorldRules.oath_active(city)
	festival = bands.food == 2 and bands.peace == 2
	windmill = city.id == "grain"
	hub = art.village.sites.observe - Vector2(0,10)
	var count = 1 if bands.peace == 0 else 1 + bands.peace + bands.trade
	if festival:
		count += 1
	for i in count:
		routes.append(art.village.road(ERRANDS[i][0],ERRANDS[i][1]))
	if not art.shield:
		stage = level
		place_cracks(art)

# Keep each fissure within its own shoreline tile, even on L and S islands.
func place_cracks(art) -> void:
	for i in art.edges.size():
		if i % 3 >= stage:
			continue
		var edge = art.edges[i]
		var tile = art.tiles[edge[2]]
		var center = (tile[0]+tile[2])*0.5
		var start = edge[0].lerp(edge[1],0.32 if i%2 else 0.68)
		var line = PackedVector2Array([start])
		for j in range(1,6):
			var along = (edge[1]-edge[0])*(0.045 if j%2 else -0.035)
			line.append(start.lerp(center,j*(0.05+stage*0.035))+along)
		cracks.append(line)

func _process(delta: float) -> void:
	time += delta
	elapsed += delta
	if elapsed >= 1.0/24:
		elapsed = 0
		queue_redraw()

func _draw() -> void:
	for i in routes.size():
		var road = routes[i]
		var length = road.get_baked_length()
		if length < 0.1:
			continue
		var cycle = time*(9+i%3*1.4)+length*i*0.27
		var foot = road.sample_baked(pingpong(cycle,length))
		var ahead = road.sample_baked(pingpong(cycle+0.5,length))
		draw_walker(foot,i,signf(ahead.x-foot.x))
	for i in cracks.size():
		var line = cracks[i]
		var particle = line[2+i%3]
		var age = fmod(time*0.55+i*0.33,1.0)
		particle += Vector2(sin(age*PI+i)*2,-age*14)
		var alpha = sin(age*PI)
		draw_circle(particle,2.5,Color(0.57,0.18,0.93,alpha*0.38))
		draw_circle(particle,0.95,Color(0.91,0.71,1.0,alpha))
	if windmill:
		for i in 4:
			var ray = Vector2.from_angle(PI*0.25+PI*0.5*i+time*0.8)
			draw_line(hub,hub+ray*10,Color("704737"),1.4,true)
			draw_line(hub+ray*4,hub+ray*10,Color("fff2c3"),2.8,true)
		draw_circle(hub,1.9,Color("ffbf42"))

func draw_walker(p: Vector2, i: int, facing: float) -> void:
	var ink = Color("432f38")
	var step = sin(time*11+i)
	draw_set_transform(p,0,Vector2(1,0.44))
	draw_circle(Vector2.ZERO,2.8,Color("271c3266"))
	draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		draw_line(p-Vector2(0,2),p+Vector2(side*step,0),ink,1.0,true)
	p.y -= 0.55*absf(step)
	draw_line(p-Vector2(0,2),p-Vector2(0,5),ink,3.7,true)
	draw_line(p-Vector2(0,2.1),p-Vector2(0,5),Color(COATS[i]),2.8,true)
	draw_circle(p-Vector2(0,6),1.85,ink)
	draw_circle(p+Vector2(0.45*facing,-5.75),1.27,Color("ffcf94"))
	draw_line(p+Vector2(-2.2,-7.1),p+Vector2(2.2,-7.1),Color("ffe39c"),1.3,true)
	if i==2 or i==4:
		draw_rect(Rect2(p+Vector2(-1.35-facing*2,-5),Vector2(2.7,3.2)),Color("b47738"))
