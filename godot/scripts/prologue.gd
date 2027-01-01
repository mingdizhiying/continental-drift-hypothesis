extends Control
## One spread at a time. Art stays in its original atlas. The book is a
## separate movable prop, anchored to the hand, then to the real UI control.
signal finished
const ART = preload("res://art/prologue.png")
const INK = Color("08171f")
const GOLD = Color("e5bd77")
const CREAM = Color("ffebbd")
const LINES = [
	["混沌从四面涌来。","大地碎成群岛，六座城随海潮漂流。"],
	["「娘，天还会亮吗？」","她把孩子搂得更紧，护住了那盏灯。"],
	["一道光落进你的掌心。","「神使，带上《群岛誓典》，去六城。」"],
	["你扬起白帆，穿过浓雾。","每一次靠岸，都有人在等你。"],
	["「只要还有一粒麦，就分给身旁的人。」","你与城民立誓，开田、通商、修复林地。"],
	["六座基座亮起，屏障挡住了混沌。","第六十轮潮汐来时，你能守住几座城？"]]
const LENGTHS = [4.2,4.0,5.2,3.9,4.7,5.3]
const TITLES = ["潮  起  之  夜","六  城  之  约"]
const BOOK_SIZE = Vector2(120,140)
var brush = SystemFont.new()
var step = 0
var age = 0.0
var paused = false
var flying = false
var target: TextureRect
var launch = Vector2.ZERO
var launch_size = Vector2.ZERO
var launch_angle = 0.0
var first_frame = false

func _ready() -> void:
	brush.font_names = PackedStringArray(["KaiTi","STKaiti","Noto Serif CJK SC","SimSun","serif"])
	$Controls/Back.pressed.connect(move.bind(-1))
	$Controls/Next.pressed.connect(move.bind(1))
	$Controls/Pause.pressed.connect(toggle_pause)
	$Controls/Skip.pressed.connect(fly)
	set_process(false)
	set_process_input(false)

func begin(icon: TextureRect) -> void:
	target = icon
	target.self_modulate.a = 0
	flying = false
	paused = false
	first_frame = true
	self_modulate = Color.WHITE
	$Controls.show()
	show()
	grab_focus()
	set_process(true)
	set_process_input(true)
	set_step(0)

func set_step(index: int) -> void:
	step = index
	age = 0.0
	$Controls/Back.disabled = step==0
	$Controls/Next.text = "启航  ›" if step==LINES.size()-1 else ("翻页  ›" if step==2 else "下一格  ›")
	$Controls/Pause.text = "继续播放" if paused else "暂停播放"
	update_book()
	queue_redraw()

func move(direction: int) -> void:
	if flying or step+direction<0:
		return
	if step+direction>=LINES.size():
		fly()
		return
	set_step(step+direction)
	if paused:
		age = 1.9
		update_book()

func toggle_pause() -> void:
	if flying:
		return
	paused = not paused
	$Controls/Pause.text = "继续播放" if paused else "暂停播放"
	if paused and age<1.9:
		age = 1.9
		update_book()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE: fly()
				KEY_RIGHT,KEY_ENTER,KEY_KP_ENTER: move(1)
				KEY_LEFT: move(-1)
				KEY_SPACE: toggle_pause()
	elif event is InputEventMouseButton:
		# Do not let a press on the last panel turn into a map action.
		if flying:
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not $Controls.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
			move(1)

func _process(delta: float) -> void:
	if first_frame:
		first_frame = false
		return
	if paused and not flying:
		return
	age += minf(delta,0.1)
	if flying:
		animate_flight()
	elif age>=LENGTHS[step]:
		move(1)
	else:
		update_book()
	queue_redraw()

func fly() -> void:
	if flying:
		return
	flying = true
	$Controls.hide()
	if not $Book.visible:
		place_book(size*0.5,BOOK_SIZE,-0.15)
	launch = $Book.position+$Book.size*0.5
	launch_size = $Book.size
	launch_angle = $Book.rotation
	age = 0.0

func animate_flight() -> void:
	var middle = size*Vector2(0.5,0.46)
	var end = target.get_global_rect().get_center()-global_position
	var gather = smoothstep(0,0.62,age)
	var settle = smoothstep(0.94,1.92,age)
	var start = launch.lerp(middle,gather)
	var point = start.bezier_interpolate(middle+Vector2(180,15),end+Vector2(-150,0),end,settle)
	var extent = launch_size.lerp(BOOK_SIZE*1.85,gather).lerp(target.size,settle)
	place_book(point,extent,lerpf(launch_angle,0.0,gather)+0.24*sin(PI*settle))
	self_modulate.a = 1.0-smoothstep(0.74,1.6,age)
	if age>=1.94:
		set_process(false)
		set_process_input(false)
		target.self_modulate.a = 1
		hide()
		flying = false
		finished.emit()

func place_book(point: Vector2, extent: Vector2, angle: float) -> void:
	$Book.show()
	$Book.size = extent
	$Book.pivot_offset = extent*0.5
	$Book.position = point-extent*0.5
	$Book.rotation = angle

func update_book() -> void:
	if step<2:
		$Book.hide()
		return
	var hand = frame(2,3)
	var assigned = hand.position+hand.size*Vector2(0.48,0.405)
	var corner = Vector2(size.x*0.11,size.y*0.085)
	if step==2:
		var drop = smoothstep(0.48,1.85,age)
		if drop<=0.01:
			$Book.hide()
			return
		place_book(assigned+Vector2(0,-110*(1-drop)+sin(age*3)*2),BOOK_SIZE*drop*hand.size.x/540,0.32-drop*0.53)
	else:
		var lift = smoothstep(0,0.88,age) if step==3 else 1.0
		place_book(assigned.lerp(corner,lift),BOOK_SIZE*lerpf(hand.size.x/540,0.57,lift),-0.21+lift*0.11)

func frame(slot: int, count: int) -> Rect2:
	var span = minf(size.x-104,(size.y-360)*count+14*(count-1))
	var width = (span-14*(count-1))/count
	var extent = Vector2(width,minf(size.y-360,width*1.13))
	var base = Vector2((size.x-span)*0.5,(size.y-extent.y)*0.5-30)
	return Rect2(base+Vector2(slot*(width+14),0),extent)

func text_line(line: String, center: Vector2, width: float, height: int, color: Color, font: Font=null) -> void:
	draw_string(get_theme_default_font() if font==null else font,center-Vector2(width/2,0),line,HORIZONTAL_ALIGNMENT_CENTER,width,height,color)

func _draw() -> void:
	var center = size*0.5
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	# Gilt ruling and the outer corners of the binding.
	for inset in [16,21]:
		draw_rect(Rect2(Vector2.ONE*inset,size-Vector2.ONE*inset*2),Color("856a46"),false,1)
	for corner in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var p = center+(center-Vector2(19,19))*corner
		draw_polyline([p-corner*Vector2(0,34),p-corner*Vector2(16,16),p-corner*Vector2(34,0)],GOLD,2,true)
		draw_circle(p-corner*Vector2(6,6),3.5,GOLD)
	var fade = smoothstep(0.0,0.54,age) if flying else 0.0
	var page = int(step/3)
	var count = step%3+1
	var progress = smoothstep(0.0,0.55,age) if not flying else 1.0
	var title = Vector2(center.x,78)
	text_line("大 陆 漂 移 假 说    /    序 章   0%d" % (page+1),title-Vector2(0,18),460,15,GOLD)
	text_line(TITLES[page],title+Vector2(0,37),460,45,CREAM,brush)
	for side in [-1,1]:
		draw_line(title+Vector2(side*185,18),title+Vector2(side*370,18),Color("ab8854"),1,true)
		draw_circle(title+Vector2(side*185,18),3.5,GOLD)
	var right_edge = 0.0
	for i in count:
		var rect = frame(i,count)
		if i<count-1:
			var before = frame(i,count-1)
			rect = Rect2(before.position.lerp(rect.position,progress),before.size.lerp(rect.size,progress))
			right_edge = rect.end.x
		elif i>0:
			# Keep the new panel outside the preceding frame even mid-slide.
			rect.position.x = right_edge+14+42*(1-progress)
		else:
			rect.position.x += 66*(1-progress)
		draw_panel(rect,page*3+i,progress if i==count-1 else 1.0,i==count-1)
	for i in LINES.size():
		var a = Vector2(center.x+(i-2.5)*34,size.y-119)
		draw_line(a-Vector2(13,0),a+Vector2(13,0),GOLD if i<=step else Color("425357"),4 if i==step else 2,true)
	if not flying:
		text_line("点击画面翻格    ·    空格暂停    ·    Esc 跳过",Vector2(center.x,size.y-32),600,14,Color("b7b59e"))
	if fade>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(INK,0.89*fade))
		text_line("群 岛 誓 典",center+Vector2(0,148),500,34,Color(CREAM,fade),brush)
		text_line("誓约、治理与屏障的记载，尽在书中",center+Vector2(0,188),600,18,Color(GOLD,fade))
	if $Book.visible:
		var glow = $Book.position+$Book.size/2
		for r in 12:
			draw_circle(glow,$Book.size.y*(0.42+r*0.041),Color(1,0.73,0.24,0.044))
		for i in 18:
			var q = glow+Vector2.from_angle(i*2.4+age*0.32)*$Book.size.y*(0.58+0.21*sin(age+i))
			draw_circle(q,1.15+sin(age*3+i)*0.65,CREAM)

func draw_panel(rect: Rect2, idx: int, alpha: float, active: bool) -> void:
	if alpha<=0.001:
		return
	var x = rect.position.x
	var y = rect.position.y
	var w = rect.size.x
	var h = rect.size.y
	var tilt = 10.0
	var points = PackedVector2Array([Vector2(x+tilt,y),Vector2(x+w+tilt,y),Vector2(x+w-tilt,y+h),Vector2(x-tilt,y+h)])
	var uv = PackedVector2Array()
	# Ease into each engraving, retaining its final crop when the next panel arrives.
	var push = smoothstep(0.0,LENGTHS[idx],age) if active and not flying else 1.0
	var zoom = lerpf(0.945,0.90,push)
	var extent = Vector2(w/h,1)*zoom
	for p in points:
		var pos = Vector2((p.x-x)/w,(p.y-y)/h)-Vector2(0.5,0.5)
		var uv_local = Vector2(0.5,0.5)+pos*extent
		uv.append((Vector2(idx%3,int(idx/3))+uv_local)/Vector2(3,2))
	draw_polygon(points,[Color(1,1,1,alpha if active else 0.84)],uv,ART)
	points.append(points[0])
	draw_polyline(points,Color(CREAM if active else GOLD,alpha),3.5 if active else 1.8,true)
	var middle = Vector2(x+w/2,y+h)
	var scale_text = mini(23,int((w-20)/maxi(LINES[idx][0].length(),LINES[idx][1].length())))
	var paper = Color(CREAM,alpha)
	var shade = Color(INK,alpha)
	draw_rect(Rect2(x+9,y+16,46,33),paper)
	text_line("0%d" % (idx+1),Vector2(x+32,y+40),44,19,shade)
	text_line(LINES[idx][0],middle+Vector2(0,40),w,scale_text,paper,brush)
	text_line(LINES[idx][1],middle+Vector2(0,74),w,scale_text,paper,brush)
