extends Node2D
## All coast vertices come from the rules. Only the relief is in screen space.
const GRASS = ["b7b95f", "70aa67", "83b994", "9699a2", "dbb85a", "75a697"]
const ROOF = ["bd4926", "257565", "3679a2", "704c83", "b26b29", "476884"]
var tiles: Array = []
var edges: Array = []
var index: int
var lit: bool
var shield: bool
var chosen: bool
var current: bool
var art_seed: int

static func project(p: Vector2) -> Vector2:
	return Vector2(p.x-p.y, (p.x+p.y)*0.58) * 0.70710678

func configure(polys: Array, city_index: int, c: Dictionary, focus: bool, home: bool) -> void:
	tiles = polys
	index = city_index % GRASS.size()
	art_seed = hash(c.id + c.territory.shape)
	lit = c.get("beacon") != null
	shield = c.barrier >= 6
	current = home
	chosen = focus
	edges.clear()
	for tile in tiles:
		for i in 4:
			var a: Vector2 = tile[i]
			var b: Vector2 = tile[(i+1)%4]
			var shared = false
			for other in tiles:
				if other != tile and other.has(a) and other.has(b):
					shared = true
					break
			if not shared:
				edges.append([a,b])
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
	var ground = Color(GRASS[index])
	var props: Array = []
	var villages: Array[Vector2] = []
	for tile in tiles:
		var u: Vector2 = tile[1]-tile[0]
		var v: Vector2 = tile[3]-tile[0]
		var mid: Vector2 = tile[0]+(u+v)*0.5
		draw_colored_polygon(tile,ground)
		for j in 80:
			var point: Vector2 = tile[0]+u*rng.randf_range(0.04,0.96)+v*rng.randf_range(0.04,0.96)
			oval(point,rng.randf_range(0.45,2.4),rng.randf_range(0.25,0.85),Color("fff7a745") if j%2 else Color("4c692d36"))
		var field: Vector2 = mid-u*0.38-v*0.37
		poly([field,field+u*0.29,field+u*0.29+v*0.32,field+v*0.32],Color("c18b44"))
		for j in 6:
			var a: Vector2 = field+v*(0.025+0.05*j)
			draw_line(a,a+u*0.29,Color("f5ce66"),1.35,true)
		villages.append(mid)
		for j in 16:
			var point: Vector2 = mid+u*rng.randf_range(-0.43,0.43)+v*rng.randf_range(-0.43,0.43)
			var scale_prop = rng.randf_range(6.0,14.0)
			if (point*Vector2(1,1.72)).length() < 17 or (point-mid).length()<9:
				continue
			props.append([point, "pine" if j%5 else "stone",scale_prop])
		if mid.length()>12:
			props.append([mid,"house",0.93])
	for i in 4:
		for j in range(i):
			var common = 0
			for v in tiles[i]:
				if tiles[j].has(v):
					common += 1
			if common == 2:
				draw_line(villages[i],villages[j],Color("ead39c"),2.25,true)
	for edge in edges:
		draw_line(edge[0],edge[1],Color("ffe293") if chosen else Color("e4d494"),1.12,true)
	props.append([Vector2.ZERO,"town",1])
	props.sort_custom(func(a,b): return a[0].y < b[0].y)
	for item in props:
		match item[1]:
			"pine": pine(item[0],item[2],Color("398451") if index != 0 else Color("567739"))
			"stone": rock(item[0],item[2]*0.46)
			"house": cottage(item[0],item[2],Color(ROOF[index]))
			"town":
				if lit:
					tower()
				else:
					cottage(Vector2.ZERO,1.48,Color(ROOF[index]))
					draw_line(Vector2(-4,-16),Vector2(-4,-29),Color("5d4533"),0.9)
					poly([Vector2(-4,-29),Vector2(6,-27),Vector2(-4,-24)], Color("ffca51") if current else Color("f7efe1"))
	if shield:
		oval(Vector2.ZERO,72,42,Color("ffe18a27"))
		draw_set_transform(Vector2.ZERO,0,Vector2(1,0.58))
		draw_arc(Vector2.ZERO,72,0,TAU,96,Color("ffda8a"),1.6,true)
		draw_set_transform(Vector2.ZERO)
