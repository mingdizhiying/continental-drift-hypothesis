extends RefCounted
## Every stop is tied to one of the four rotating tiles. Shared edges form
## the road graph, so a path never takes a shortcut across a bay.
const ORDERS = ["farm","build","restore","forest","forge","investigate","reveal","observe"]
const NAMES = {"farm":"梯田","build":"市集","restore":"苗圃","forest":"伐木场","forge":"工坊","investigate":"议事厅","reveal":"秘藏","observe":"瞭望台","mediate":"码头"}
const WORK = {"farm":"收获入仓","build":"搭起货摊","restore":"恢复生机","forest":"运送物资","forge":"修补屏障","investigate":"听取民声","reveal":"光核苏醒","observe":"眺望海面","mediate":"送出信函"}
const FIELDS = {"ember":"灰土梯田","grove":"菌床","tide":"蚝架","archive":"谷田","grain":"麦田","mist":"集露菜畦"}
const HEIGHT = {"farm":2,"build":6,"restore":4,"forest":5,"forge":7,"investigate":7,"reveal":5,"observe":8}
var sites = {}
var stops = {}
var districts = {}
var centers: Array[Vector2] = []
var links = []
var slots: Array[Vector2] = []
var pier = Vector2.ZERO
var offshore = Vector2.ZERO
var berth = Vector2.ZERO

func layout(tiles: Array, altar: Vector2, bases: Array[Vector2]) -> void:
	centers.clear()
	links.clear()
	for tile in tiles:
		centers.append((tile[0]+tile[2])*0.5)
		links.append([])
	for i in tiles.size():
		for j in i:
			var common = 0
			for p in tiles[i]:
				if tiles[j].has(p):
					common += 1
			if common == 2:
				links[i].append(j)
				links[j].append(i)
	var place = slots.is_empty()
	var occupied = [Vector2.ZERO,altar] + bases
	for n in ORDERS.size():
		var key = ORDERS[n]
		var i = n >> 1
		var tile = tiles[i]
		var u: Vector2 = tile[1]-tile[0]
		var v: Vector2 = tile[3]-tile[0]
		if place:
			# Score in the unprojected plane to keep the separation under rotation.
			var best = -INF
			var slot = Vector2.ZERO
			for a in [-0.25,0.0,0.25]:
				for b in [-0.25,0.0,0.25]:
					var p = centers[i]+u*a+v*b
					var clearance = INF
					for other in occupied:
						clearance = minf(clearance,((p-other)*Vector2(1,1.724)).length())
					var score = minf(34,clearance) - absf(a+b)*0.8
					if score > best:
						best = score
						slot = Vector2(a,b)
			slots.append(slot)
		var offset = u*slots[n].x+v*slots[n].y
		sites[key] = centers[i]+offset
		occupied.append(sites[key])
		stops[key] = sites[key].move_toward(centers[i],10) if offset.length() > 1 else centers[i]+Vector2(8,5)
		districts[key] = i
	# Dock on the seaward side of an outermost tile. Preserve its edge when
	# the island rotates. The boat always moves away from the supporting line.
	if place:
		var best = -INF
		for i in tiles.size():
			for j in 4:
				var mid: Vector2 = (tiles[i][j]+tiles[i][(j+1)%4])*0.5
				var normal = (mid-centers[i])*Vector2(1,1.724)
				if centers.any(func(c): return ((c-centers[i])*Vector2(1,1.724)).dot(normal)>0.1):
					continue
				var score = normal.y + mid.y*0.2
				for base in bases:
					if mid.distance_to(base)<10:
						score -= 32
				if score > best:
					best = score
					districts.dock = i
					districts.edge = j
	var d = districts.dock
	var edge = districts.edge
	pier = (tiles[d][edge]+tiles[d][(edge+1)%4])*0.5
	offshore = (pier-centers[d]).normalized()
	berth = pier+offshore*23+Vector2(0,10) * maxf(0,offshore.y)
	stops.dock = pier.lerp(centers[d],0.2)
	stops.mediate = stops.dock
	districts.mediate = d

func hit(key: String) -> Vector2:
	return sites[key]-Vector2(0,HEIGHT[key])

func at(point: Vector2) -> String:
	var result = ""
	var best = 10.0
	for key in ORDERS:
		var d = point.distance_to(hit(key))
		if d < best:
			best = d
			result = key
	return result

func route(start: String, finish: String) -> PackedVector2Array:
	var a = districts[start]
	var b = districts[finish]
	var path = PackedVector2Array([stops[start]])
	if a != b:
		var previous = {}
		previous[a] = -1
		var queue = [a]
		while not queue.is_empty():
			var i = queue.pop_front()
			for j in links[i]:
				if not previous.has(j):
					previous[j] = i
					queue.append(j)
		var chain = []
		while b != -1:
			chain.push_front(centers[b])
			b = previous[b]
		for p in chain:
			path.append(p)
	path.append(stops[finish])
	return path

func road(start: String, finish: String) -> Curve2D:
	var path = Curve2D.new()
	for point in route(start,finish):
		# A stop can coincide with the junction on a foreshortened tile.
		if path.point_count == 0 or path.get_point_position(path.point_count-1).distance_to(point)>0.01:
			path.add_point(point)
	return path

func draw_roads(canvas: Node2D) -> void:
	for i in links.size():
		for j in links[i]:
			if j < i:
				canvas.draw_line(centers[i],centers[j],Color("f5daa7"),2.5,true)
	for key in ORDERS:
		canvas.draw_line(centers[districts[key]],sites[key],Color("efcf96"),2.1,true)
	canvas.draw_line(centers[districts.dock],pier,Color("efcf96"),2.1,true)
	var end = pier.lerp(berth,0.7)
	var across = offshore.orthogonal()*3.6
	canvas.draw_line(pier,end,Color("663f34"),7,true)
	for i in 9:
		var p = pier.lerp(end,i/8.0)
		canvas.draw_line(p-across,p+across,Color("e1aa6c") if i%2 else Color("c38b54"),1.65,true)
		if i%4 == 0:
			for foot in [p-across,p+across]:
				canvas.draw_line(foot+Vector2(0,2),foot-Vector2(0,3),Color("654937"),1.4,true)
				canvas.draw_circle(foot-Vector2(0,3),0.8,Color("ffe4aa"))

	if canvas.life.bands.get("trade",1) == 2:
		cargo(canvas,pier.lerp(end,0.5)+across,3)

func cargo(art, p: Vector2, count: int) -> void:
	for i in count:
		var foot = p+Vector2(i%2*5.4,-floori(i/2.0)*5)
		art.draw_rect(Rect2(foot-Vector2(2.6,5),Vector2(5,5)),Color("764630"))
		art.draw_rect(Rect2(foot-Vector2(2.2,4.6),Vector2(4.2,4.1)),Color("c47a3c"))
		art.draw_line(foot-Vector2(2,4),foot+Vector2(2,-0.5),Color("ffda90"),0.8,true)
		art.draw_line(foot+Vector2(-2,0),foot+Vector2(2,-4),Color("ffda90"),0.8,true)

func bunting(art, p: Vector2) -> void:
	for side in [-1,1]:
		var a = p+Vector2(side*9,0)
		art.draw_line(a,a-Vector2(0,16),Color("63403b"),0.8,true)
	for i in 6:
		var a = p+Vector2(-9+i*3,-16+sin(PI*i/6)*2.4)
		var b = p+Vector2(-6+i*3,-16+sin(PI*(i+1)/6)*2.4)
		art.draw_line(a,b,Color("602e25"),0.65,true)
		art.poly([a,b,(a+b)*0.5+Vector2(0.4,3.4)],Color(["e85031","ffe456","4dcfce"][i%3]))

func draw_field(art, p: Vector2, wood: Color, cream: Color, gold: Color) -> void:
	var soil = Color("388892") if art.city_id=="tide" else wood
	art.poly([p+Vector2(-10,0),p+Vector2(0,-6),p+Vector2(10,0),p+Vector2(0,6)],soil)
	var food: int = art.life.supplies.get("food",50)
	if food < 25:
		for i in 4:
			var a = p+Vector2(i*2-6,-i*1.2)
			art.draw_line(a,a+Vector2(7,4.2),Color("97714a") if art.city_id!="tide" else Color("6db6be"),1.2,true)
		for side in [-1,1]:
			var a = p+Vector2(side*5,0)
			art.draw_line(a,a-Vector2(0,7),Color("b29769"),1.25,true)
			art.draw_line(a-Vector2(0,3),a+Vector2(side*2,-5),Color("deb46b"),0.9,true)
		return
	match art.city_id:
		"grove":
			for i in 5:
				var cap = p+Vector2(i*3-6,-4+2*(i%2))
				art.draw_line(cap,cap+Vector2(0,4),cream,1.5,true)
				art.oval(cap,2.5,1.8,Color("df5836") if i%2 else Color("ff9942"))
				art.draw_circle(cap-Vector2(0.7,0.5),0.65,cream)
		"tide":
			for i in [-1,1]:
				var a = p+Vector2(6*i,-9)
				art.draw_line(a,a+Vector2(0,11),wood,1.7,true)
			art.draw_line(p+Vector2(-7,-7),p+Vector2(7,-7),wood,1.7,true)
			for i in 4:
				var a = p+Vector2(i*3-4.5,-7)
				art.draw_line(a,a+Vector2(0,8),cream,0.7,true)
				for j in 3:
					art.oval(a+Vector2(0,2+j*2.5),1.15,1.4,cream if j%2 else Color("83c8ce"))
		"mist":
			for i in 5:
				var a = p+Vector2(-7+i*3.5,0)
				art.oval(a,2.1,3,Color("95c74d"))
				art.draw_line(a-Vector2(0,7),a-Vector2(0,4),Color("abf5fa"),1.5,true)
			art.draw_line(p+Vector2(-8,-8),p+Vector2(8,-8),cream,1.3,true)
		_:
			for i in 6:
				var a = p+Vector2(-8+i*1.6,-i*0.96)
				art.draw_line(a,a+Vector2(8,4.8),gold if i%2 else cream,1.45,true)
			if art.city_id=="ember":
				for i in 4:
					art.oval(p+Vector2(-3+i*2,-2-i%2),1.6,1.4,Color("ae532b"))
			else:
				for i in 3:
					art.draw_line(p+Vector2(1,0),p+Vector2(-1+i*2,-8+abs(i-1)*2),Color("b26a26"),1.4,true)
					art.oval(p+Vector2(-1+i*2,-8+abs(i-1)*2),1,2.3,gold if art.city_id=="grain" else cream)

	if food >= 65:
		art.oval(p,11,6,Color("ffcb4945"))
		for i in 3:
			var a = p+Vector2(5+i*1.8,-6+(i%2)*3)
			art.oval(a,2.9,3.5,Color("ae682f"))
			art.oval(a-Vector2(0.4,1),2.5,3,Color("ffdb76"))
			art.draw_line(a-Vector2(1.2,3.4),a+Vector2(1.2,-3.4),wood,0.8,true)
	for i in mini(4,floori(food/20.0)):
		var a = p+Vector2(i*3.5-6,4-absf(i-1.5))
		art.oval(a,1.9,1.8,Color("905b39"))
		art.oval(a-Vector2(0,1),1.6,1.7,cream)

func draw_site(art, key: String, roof: Color) -> void:
	var p: Vector2 = sites[key]
	var wood = Color("704737")
	var cream = Color("fff2c3")
	var gold = Color("ffbf42")
	art.oval(p,9,3.7,Color("41332065"))
	match key:
		"farm":
			draw_field(art,p,wood,cream,gold)
		"build":
			for dx in [-6,6]:
				art.draw_line(p+Vector2(dx,1),p+Vector2(dx,-9),wood,1.5,true)
			art.draw_rect(Rect2(p+Vector2(-7,-3),Vector2(14,4)),wood)
			var trade = art.life.bands.get("trade",1)
			if trade == 0:
				art.draw_line(p+Vector2(-7,-9),p+Vector2(7,-9),wood,1.5,true)
				art.draw_line(p+Vector2(-7,-8),p+Vector2(7,-8),Color("b76b50"),1.5,true)
				art.draw_line(p+Vector2(-5,-6),p+Vector2(5,-3),Color("c1996f"),2.0,true)
				return
			if trade == 2:
				bunting(art,p)
				cargo(art,p+Vector2(-9,2),3)
			for i in 5:
				var a = p+Vector2(i*3-7.5,-7)
				var tint = Color("d34735") if i%2==0 else cream
				art.poly([a,a+Vector2(3,0),a+Vector2(3,-4),a+Vector2(1,-4)],tint)
				art.oval(a+Vector2(1.5,0),1.5,1.4,tint.darkened(0.15))
				art.draw_circle(a+Vector2(1.5,3),1.3,gold if i%2 else Color("93c647"))
		"restore":
			art.oval(p,8,3,Color("37776b"))
			var ecology = art.life.bands.get("ecology",1)
			art.oval(p,3+3*ecology,1+ecology,Color("bc9a61") if ecology==0 else Color("61e0db"))
			for i in 3:
				var a = p+Vector2(i*5-5,-2)
				art.draw_line(a,a-Vector2(0,7),wood,1.1,true)
				if ecology==0 and i!=1:
					art.draw_line(a-Vector2(0,3),a-Vector2(2,5),wood,0.9,true)
					continue
				art.draw_circle(a-Vector2(0,6),4 if i==1 else 3,Color("28824c"))
				art.draw_circle(a-Vector2(1,7),2.6,Color("c2ed63"))
		"forest":
			if art.life.bands.get("ecology",1) == 0:
				art.draw_line(p+Vector2(4,-1),p+Vector2(4,-6),wood,3.4,true)
				art.oval(p+Vector2(4,-6),1.8,0.9,cream)
			else:
				art.pine(p+Vector2(4,-1),15,Color("285f44"))
			for i in 3:
				var a = p+Vector2(i*2-4,-i%2*3)
				art.draw_line(a,a+Vector2(7,-3),wood,3.4,true)
				art.draw_circle(a,1.7,Color("ffc47e"))
			art.draw_line(p+Vector2(-3,-4),p+Vector2(-6,-12),wood,1.6,true)
			art.draw_line(p+Vector2(-7,-11),p+Vector2(-2,-13),Color("eef7ff"),3,true)
		"forge":
			art.draw_rect(Rect2(p+Vector2(2,-16),Vector2(4,13)),Color("60424a"))
			art.draw_rect(Rect2(p+Vector2(1,-16),Vector2(6,2)),wood)
			art.cottage(p,0.97,Color("923d33"))
			art.oval(p+Vector2(-2,-3),3,4,Color("472935"))
			if art.life.cold_forge:
				art.draw_line(p+Vector2(-4,-1),p+Vector2(0,-1),Color("9bb7c1"),1.3,true)
				return
			art.oval(p+Vector2(-2,-2),2,2.7,Color("ff7028"))
			art.draw_circle(p+Vector2(-2,-1),1.35,cream)
		"investigate":
			art.cottage(p,1.05,roof)
			art.draw_line(p+Vector2(-5,0),p+Vector2(-5,-16),wood,1,true)
			var peace = art.life.bands.get("peace",1)
			art.poly([p+Vector2(-5,-16),p+Vector2(2,-14),p+Vector2(-5,-12)],Color("e83228") if peace==0 else cream)
			if peace==0:
				for side in [-1,1]:
					art.draw_line(p+Vector2(-6,side*2),p+Vector2(5,-side*2),wood,1.5,true)
			if peace==2:
				bunting(art,p)
			if art.life.festival:
				for dx in [-9,9]:
					art.oval(p+Vector2(dx,-9),3,4,Color("ffae3e5a"))
					art.oval(p+Vector2(dx,-9),1.8,2.7,Color("fa6028"))
					art.oval(p+Vector2(dx,-9),0.85,2.1,Color("ffe98b"))
		"reveal":
			art.draw_rect(Rect2(p+Vector2(-6,-8),Vector2(12,9)),wood)
			art.draw_rect(Rect2(p+Vector2(-6,-8),Vector2(12,3)),Color("c96b39"))
			for i in [-4,4]:
				art.draw_line(p+Vector2(i,0),p+Vector2(i,-8),gold,1.4)
			if art.details and art.opened:
				art.draw_rect(Rect2(p+Vector2(-6,-12),Vector2(12,5)),wood)
				art.draw_rect(Rect2(p+Vector2(-6,-8),Vector2(12,4)),Color("302331"))
			else:
				art.draw_circle(p+Vector2(0,-4),2,Color("a6f4fb"))
		"observe":
			for i in [-1,1]:
				art.draw_line(p+Vector2(4*i,0),p+Vector2(2*i,-13),wood,2,true)
				art.draw_line(p+Vector2(3*i,-2),p+Vector2(-3*i,-10),cream,1,true)
			art.draw_rect(Rect2(p+Vector2(-6,-13),Vector2(12,4)),wood)
			if art.life.windmill:
				return
			art.draw_line(p+Vector2(-3,-13),p+Vector2(5,-17),Color("29435b"),3,true)
			art.draw_circle(p+Vector2(5,-17),1.7,gold)
