extends Node2D
## All coast vertices come from the rules. Only the relief is in screen space.
const GRASS = ["b7b95f", "70aa67", "83b994", "9699a2", "dbb85a", "75a697"]
const ROOF = ["bd4926", "257565", "3679a2", "704c83", "b26b29", "476884"]
const Settlement = preload("res://scripts/settlement.gd")
var village = Settlement.new()
var life = preload("res://scripts/city_life.gd").new()
var tiles: Array = []
var edges: Array = []
var index: int
var lit: bool
var city_id: String
var opened: bool
var shield: bool
var chosen: bool
var current: bool
var art_seed: int
var details = true
var damage = 0.0
var progress = 0
var altar = Vector2.ZERO
var altar_site = -1
var flame = 0
var bases: Array[Vector2] = []
var ripple = 0.0
var pulse: Tween
var coast: Array[Vector2] = []

func _init() -> void:
	add_child(life)

func set_atmosphere(city: Dictionary, visible_details: bool, stage: int, ended: bool) -> void:
	details = visible_details
	damage = (1.0 if ended else stage * 0.23) if details and not shield else 0.0
	if not details or damage == 1.0:
		lit = false
		shield = false
		progress = 0
		flame = 0
	life.configure(self,city,stage,ended)
	queue_redraw()

func celebrate() -> void:
	if pulse:
		pulse.kill()
	ripple = 1.0
	pulse = create_tween()
	pulse.tween_method(func(v): ripple = v; queue_redraw(),1.0,0.0,1.2)

func landmark_at(point: Vector2) -> String:
	if not current or not details:
		return ""
	var key = village.at(point)
	var nearest = point.distance_to(village.hit(key)) if key != "" else INF
	var distance = point.distance_to(altar-Vector2(0,7))
	if distance <= 10 and distance <= nearest:
		key = "altar"
		nearest = distance
	for base in bases:
		distance = point.distance_to(base-Vector2(0,5))
		if distance <= 8 and distance <= nearest:
			key = "barrier"
			nearest = distance
	return key

func place_landmarks() -> void:
	# Follow the actual shoreline. Sorting by polar angle would cross the
	# indentations of L and S islands when they rotate.
	coast.clear()
	bases.clear()
	var vertex: Vector2 = edges[0][0]
	for i in edges.size():
		coast.append(vertex)
		for edge in edges:
			if edge[0] == vertex:
				vertex = edge[1]
				break
	for j in 6:
		var t = (j+0.5)*coast.size()/6.0
		var i = floori(t)
		bases.append(coast[i].lerp(coast[(i+1)%coast.size()],t-i).lerp(Vector2.ZERO,0.04))
	# Choose the site once, then rotate it with its original tile.
	var best = -INF
	var sites: Array[Vector2] = []
	var best_index = 0
	for tile in tiles:
		for sign_x in [-1,1]:
			for sign_y in [-1,1]:
				var p: Vector2 = (tile[0]+tile[2])*0.5 + (tile[1]-tile[0])*0.23*sign_x + (tile[3]-tile[0])*0.23*sign_y
				sites.append(p)
				var score = -absf(p.length()-24) + p.y * 0.38 + absf(p.x)*0.22
				if score > best:
					best = score
					best_index = sites.size()-1
	if altar_site < 0:
		altar_site = best_index
	altar = sites[altar_site]

func shrine() -> void:
	var p = altar
	oval(p,10,4,Color("42362b66"))
	oval(p-Vector2(0,1),8,3.6,Color("635248"))
	oval(p-Vector2(0,2),7.8,3.3,Color("eed9a5"))
	oval(p-Vector2(0,3),5.8,2.7,Color("57444b"))
	for side in [-1,1]:
		var foot = p + Vector2(side*4,-3)
		draw_line(foot,foot+Vector2(side,-8),Color("80664c"),2.7,true)
		draw_line(foot,foot+Vector2(side,-8),Color("ffe0a4"),1.2,true)
	var top = p-Vector2(0,10)
	var tint = [Color("a2ecf6"), Color("ffa737"), Color("a28eac")][flame]
	if flame != 2:
		for radius in [10,7,5]:
			draw_circle(top,radius,Color(tint,0.14))
	poly([top+Vector2(0,-6),top+Vector2(3,0),top+Vector2(0,4),top+Vector2(-3,0)],tint)
	draw_line(top-Vector2(0,3),top+Vector2(0,2),Color("fff6cd"),1.1)
	if ripple > 0.0:
		draw_arc(p,6+32*(1-ripple),0,TAU,48,Color(tint,ripple),0.9,true)

func ward() -> void:
	var gold = Color("ffe797")
	if shield:
		var outline = Geometry2D.convex_hull(PackedVector2Array(coast))
		var roof = PackedVector2Array()
		for p in outline:
			roof.append(p*1.06 + Vector2(0,-8))
			roof.append(p*0.78 + Vector2(0,-32))
			roof.append(p*0.39 + Vector2(0,-51))
		var dome = Geometry2D.convex_hull(roof)
		# Round the ward while keeping its silhouette tied to the coast.
		for pass_index in 3:
			var smooth = PackedVector2Array()
			for j in dome.size()-1:
				smooth.append(dome[j].lerp(dome[j+1],0.12))
				smooth.append(dome[j].lerp(dome[j+1],0.88))
			smooth.append(smooth[0])
			dome = smooth
		draw_colored_polygon(dome,Color("fff7ad27"))
		draw_polyline(dome,Color("ffe68e54"),3,true)
		draw_polyline(dome,Color("ffefc4"),0.8,true)
		for base in bases:
			var curve = PackedVector2Array()
			for j in 17:
				var t = j/16.0
				curve.append(base*cos(t*PI/2)-Vector2(0,11+40*sin(t*PI/2)))
			draw_polyline(curve,Color("fff6ba66"),0.58,true)
	if progress >= 2:
		for i in (6 if shield else progress-1):
			var a = bases[i]-Vector2(0,11)
			var b = bases[(i+1)%6]-Vector2(0,11)
			var arc = PackedVector2Array()
			for j in 16:
				var t = j/15.0
				arc.append(a.lerp(b,t)-Vector2(0,sin(t*PI)*6))
			draw_polyline(arc,Color("ffdb6640"),2.8,true)
			draw_polyline(arc,gold,0.75,true)
	for i in 6:
		var p = bases[i]
		var active = i < progress
		oval(p,5,2.4,Color("433c3a"))
		oval(p-Vector2(0,1),4.8,2,Color("dac291"))
		var top = p-Vector2(0,11 if active else 6)
		poly([p+Vector2(-3,-1),top+Vector2(-2,0),top+Vector2(2,-1),p+Vector2(3,-1),p+Vector2(0,0)],Color("765f51"))
		poly([p+Vector2(-3,-1),top+Vector2(-2,0),top,p],Color("ffdf83") if active else Color("a59480"))
		draw_line(top-Vector2(2,0),top+Vector2(2,0),gold if active else Color("f0d4ac"),1.6)
		if active or progress == 5:
			for r in [10,7,4]:
				draw_circle(top,r,Color("ffce4e36"))
			draw_circle(top,2.1,Color("fffee0") if active else Color("d78953"))
			if ripple > 0 and active:
				draw_line(top,top-Vector2(0,25*ripple),Color(gold,ripple),2.0,true)


static func project(p: Vector2) -> Vector2:
	return Vector2(p.x-p.y, (p.x+p.y)*0.58) * 0.70710678

func configure(polys: Array, city_index: int, c: Dictionary, focus: bool, home: bool) -> void:
	if tiles.is_empty() or art_seed != hash(c.id + c.territory.shape):
		altar_site = -1
		village = Settlement.new()
	tiles = polys
	index = city_index % GRASS.size()
	art_seed = hash(c.id + c.territory.shape)
	city_id = c.id
	opened = c.revealed
	lit = c.get("beacon") != null
	shield = c.barrier >= 6
	progress = c.barrier
	flame = 0 if c.oath == null else (1 if WorldRules.oath_active(c) else 2)
	current = home
	chosen = focus
	edges.clear()
	for tile_index in tiles.size():
		var tile = tiles[tile_index]
		for i in 4:
			var a: Vector2 = tile[i]
			var b: Vector2 = tile[(i+1)%4]
			var shared = false
			for other in tiles:
				if other != tile and other.has(a) and other.has(b):
					shared = true
					break
			if not shared:
				edges.append([a,b,tile_index])
	place_landmarks()
	village.layout(tiles,altar,bases)
	queue_redraw()

func poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)

func oval(p: Vector2, w: float, h: float, color: Color) -> void:
	draw_set_transform(p, 0, Vector2(w,h))
	draw_circle(Vector2.ZERO, 1, color)
	draw_set_transform(Vector2.ZERO)

func pine(p: Vector2, s: float, light: Color) -> void:
	oval(p+Vector2(1,0),s*0.45,s*0.15,Color("24433960"))
	draw_line(p,p-Vector2(0,s*0.5),Color("573e2c"),s*0.105)
	for j in 3:
		var h = s*(0.16+j*0.225)
		var r = s*(0.33-j*0.055)
		var top = p-Vector2(0,h+s*0.47)
		var base = p-Vector2(0,h-0.03*s)
		poly([top,p-Vector2(r,h),base],light.lightened(j*0.065))
		poly([top,p+Vector2(r,-h),base],light.darkened(0.35-j*0.06))

func rock(p: Vector2, s: float) -> void:
	var tip = p + Vector2(-0.16,-0.93)*s
	poly([p+Vector2(-0.85,0)*s,tip,p+Vector2(0.25,0.16)*s], Color("d6c199"))
	poly([p+Vector2(0.25,0.16)*s,tip,p+Vector2(0.84,-0.05)*s], Color("746b59"))
	poly([p+Vector2(-0.85,0)*s,tip,p+Vector2(-0.33,-0.31)*s],Color("f0ddaf"))

func cottage(p: Vector2, s: float, roof: Color) -> void:
	oval(p+Vector2(s,0),8*s,3.5*s,Color("463f3066"))
	draw_set_transform(p,0,Vector2.ONE*s)
	poly([Vector2(-6,-6),Vector2(-1,-10),Vector2(1,-5),Vector2(1,2),Vector2(-6,-1)],Color("ffe2ae"))
	poly([Vector2(1,-5),Vector2(6,-7),Vector2(6,0),Vector2(1,2)],Color("ac784f"))
	poly([Vector2(-3,-11),Vector2(3,-13),Vector2(7,-7),Vector2(1,-4)],roof.darkened(0.12))
	poly([Vector2(-7,-6),Vector2(-3,-11),Vector2(3,-13),Vector2(-2,-7)],roof.lightened(0.16))
	draw_line(Vector2(-7,-6),Vector2(-3,-11),Color("743a24"),0.85,true)
	draw_line(Vector2(-3,-11),Vector2(1,-4),roof,1.25,true)
	draw_line(Vector2(-3,-3.8),Vector2(-3,0),Color("654631"),2)
	draw_circle(Vector2(3.4,-2.8),0.9,Color("ffdd76"))
	draw_set_transform(Vector2.ZERO)

func tower() -> void:
	oval(Vector2.ZERO,10,4,Color("48352255"))
	poly([Vector2(-5,0),Vector2(-3,-19),Vector2(3,-19),Vector2(5,0),Vector2(0,2)],Color("ffedbd"))
	poly([Vector2(0,2),Vector2(0,-19),Vector2(3,-19),Vector2(5,0)],Color("b79b74"))
	draw_line(Vector2(-3.5,-9),Vector2(3.5,-9),Color("bd5335"),4)
	draw_rect(Rect2(-4,-25,8,6),Color("ffe990"))
	draw_line(Vector2(-6,-19),Vector2(6,-19),Color("483f3a"),1.6)
	poly([Vector2(-6,-25),Vector2(0,-30),Vector2(6,-25)],Color("ac4129"))
	for r in [16,10,6]:
		draw_circle(Vector2(0,-22),r,Color("ffde7133"))
	draw_circle(Vector2(0,-22),2.3,Color("fffdd8"))

func _draw() -> void:
	if tiles.is_empty():
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = art_seed
	var down = Vector2(0,10)
	# Reefs, white surf and shaded basalt cliffs beneath the grassy crown.
	for edge in edges:
		var a: Vector2 = edge[0]+down
		var b: Vector2 = edge[1]+down
		draw_line(a,b,Color("47beb943"),13,true)
		draw_line(a,b,Color("79dccc95"),6,true)
		draw_line(a,b,Color("d8fff0"),2.2,true)
	for edge in edges:
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		if a.x <= b.x + 0.001:
			continue
		var shade = Color("966c51") if a.y > b.y else Color("624c48")
		poly([a,b,b+down,a+down],shade)
		for j in 14:
			var v = a.lerp(b,j/14.0)
			var w = a.lerp(b,(j+1)/14.0)
			var drop = down*rng.randf_range(0.38,0.99)
			poly([v,w,w+drop*0.7,v+drop],shade.lightened(rng.randf_range(0.02,0.32)))
			draw_line(v+down,w+down,Color("423e40"),1.1)
		draw_line(a,b,Color("e2b875"),3.6,true)
	rng.seed = art_seed
	var ecology: int = life.supplies.get("ecology",50)
	var ground = Color(GRASS[index])
	if ecology < 50:
		ground = ground.lerp(Color("c18b57"),1.0-ecology*0.02)
	elif ecology > 60:
		ground = ground.lerp(Color("57b86d"),(ecology-60)*0.017)
	ground = ground.lerp(Color("56405b"),damage)
	var lush = life.bands.get("ecology",1) == 2
	var props: Array = []
	for tile_index in tiles.size():
		var tile = tiles[tile_index]
		var u: Vector2 = tile[1]-tile[0]
		var v: Vector2 = tile[3]-tile[0]
		var mid: Vector2 = tile[0]+(u+v)*0.5
		draw_colored_polygon(tile,ground)
		for j in 80:
			var point: Vector2 = tile[0]+u*rng.randf_range(0.04,0.96)+v*rng.randf_range(0.04,0.96)
			oval(point,rng.randf_range(0.45,2.4),rng.randf_range(0.25,0.85),Color("fff7a745") if j%2 else Color("4c692d36"))
			if lush and j%11==0:
				oval(point,1.4,0.95,Color("fff4db") if j%2 else Color("ffe170"))
				oval(point+Vector2(1.8,0.75),0.7,0.65,Color("ff8876"))
		for j in 16:
			var point: Vector2 = mid+u*rng.randf_range(-0.43,0.43)+v*rng.randf_range(-0.43,0.43)
			var scale_prop = rng.randf_range(6.0,14.0)
			if (point*Vector2(1,1.72)).length() < 17 or (point-mid).length()<9 or point.distance_to(altar)<10:
				continue
			if village.sites.values().any(func(site): return point.distance_to(site)<11):
				continue
			# The same trees wither and recover as the island rotates.
			var health = int(hash(Vector2i(j,art_seed ^ tile_index)) % 100)
			props.append([point, "pine" if j%5 else "stone",scale_prop,health])
	for line in life.cracks:
		draw_polyline(line,Color("7950a880"),5,true)
		draw_polyline(line,Color("391b4b"),2.75,true)
		draw_polyline(line,Color("d496ff"),0.85,true)
		var branch = line[2]+(line[4]-line[2]).rotated(0.85)
		draw_line(line[2],branch,Color("502860"),1.1,true)
	if damage < 1.0:
		village.draw_roads(self)
	for key in village.sites:
		props.append([village.sites[key],"site",key])
	for edge in edges:
		draw_line(edge[0],edge[1],Color("ffe293") if chosen else Color("e4d494"),1.12,true)
	props.append([Vector2.ZERO,"town",1])
	props.sort_custom(func(a,b): return a[0].y < b[0].y)
	for item in props:
		match item[1]:
			"pine":
				if damage >= 1 or item[3] >= mini(100,ecology*2):
					var p: Vector2 = item[0]
					draw_line(p,p-Vector2(0,8),Color("5d4045"),1.4)
					draw_line(p-Vector2(0,3),p-Vector2(3,6),Color("5d4045"),1.0)
					draw_line(p-Vector2(0,5),p+Vector2(2,-7),Color("5d4045"),1.0)
				else:
					var leaves = Color("398451") if index != 0 else Color("567739")
					leaves = leaves.lerp(Color("b98037"),maxf(0,(55-ecology)/60.0))
					pine(item[0],item[2]*(0.65+ecology*0.006),leaves.lerp(Color("493650"),damage*0.60))
			"stone": rock(item[0],item[2]*0.46)
			"site":
				if damage >= 1.0:
					var ruin = item[0]
					for i in 3:
						var foot = ruin + Vector2(i*4-4,0)
						draw_line(foot,foot-Vector2(0,4+i%2*4),Color("473441"),3,true)
					rock(ruin,6)
				else:
					village.draw_site(self,item[2],Color(ROOF[index]))
			"town":
				if damage >= 1.0:
					rock(Vector2.ZERO,12)
					rock(Vector2(6,0),8)
				elif lit:
					tower()
				else:
					cottage(Vector2.ZERO,1.48,Color(ROOF[index]))
					draw_line(Vector2(-4,-16),Vector2(-4,-29),Color("5d4533"),0.9)
					poly([Vector2(-4,-29),Vector2(6,-27),Vector2(-4,-24)], Color("ffca51") if current else Color("f7efe1"))
	if damage > 0:
		for tile in tiles:
			draw_colored_polygon(tile,Color(0.16,0.04,0.25,0.38*damage))
	if details and damage < 1.0:
		shrine()
		ward()
