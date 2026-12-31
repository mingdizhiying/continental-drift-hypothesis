extends Node2D
## Travel between the two coast views on a separate sea. The destination
## doesn't need to be loaded or exposed to the player during the crossing.
const Envoy = preload("res://scripts/envoy.gd")
var ocean: ColorRect
var clock = 0.0
var position_on_sea = Vector2.ZERO
var size_on_sea = 1.0
var heading = Vector2.RIGHT

func _ready() -> void:
	z_index = 42
	hide()
	ocean = get_parent().get_node("Ocean").duplicate()
	ocean.show_behind_parent = true
	ocean.material = ocean.material.duplicate()
	ocean.material.set_shader_parameter("mist",true)
	ocean.material.set_shader_parameter("island_count",1)
	add_child(ocean)

func sail(phase: String, seconds: float) -> void:
	var map = get_parent()
	var envoy = map.envoy
	if phase=="depart":
		clock = 0.0
	show()
	envoy.hide()
	envoy.phase = phase
	envoy.progress = 0
	var mat = ocean.material
	mat.set_shader_parameter("chaos",map.get_node("Ocean").material.get_shader_parameter("chaos"))
	while not envoy.fast and envoy.progress < 1:
		var ratio = smoothstep(0,1,envoy.progress)
		var area = map.frame_rect()
		var port = map.origin+(envoy.get_parent().position+envoy.village.berth)*map.world_scale
		var bow = envoy.village.offshore * 56
		var start = area.get_center()+area.size*Vector2(-0.27,0.12)
		var finish = area.get_center()+area.size*Vector2(0.27,-0.08)
		var alpha = 1.0
		match phase:
			"depart":
				position_on_sea = port.bezier_interpolate(port+bow,start-Vector2(55,0),start,ratio)
				heading = envoy.village.offshore.lerp(Vector2.RIGHT,ratio)
				alpha = smoothstep(0,0.8,ratio)
			"crossing":
				position_on_sea = start.bezier_interpolate(start+Vector2(145,0),finish-Vector2(145,0),finish,ratio)
				heading = Vector2(1,-0.34*sin(PI*ratio)).normalized()
			"arrive":
				position_on_sea = finish.bezier_interpolate(finish+Vector2(55,0),port+bow,port,ratio)
				heading = Vector2.RIGHT.lerp(-envoy.village.offshore,ratio)
				alpha = 1.0-smoothstep(0.15,1,ratio)
		size_on_sea = lerpf(map.world_scale,4.35,alpha)
		ocean.size = map.size
		ocean.modulate.a = alpha
		mat.set_shader_parameter("viewport",map.size)
		mat.set_shader_parameter("origin",area.get_center()-Vector2(clock*130,0))
		mat.set_shader_parameter("magnification",2.4)
		var centers = PackedVector2Array([(position_on_sea-area.get_center()+Vector2(clock*130,0))/2.4])
		centers.resize(6)
		mat.set_shader_parameter("islands",centers)
		queue_redraw()
		await get_tree().process_frame
		var delta = get_process_delta_time()
		clock += delta
		envoy.progress += delta/seconds
	envoy.phase = ""
	if phase=="arrive" or envoy.fast:
		hide()
		envoy.show()

func _draw() -> void:
	var intensity = ocean.modulate.a
	var boat = position_on_sea+Vector2(0,3*sin(clock*8)*intensity)
	for i in 12:
		var fraction = fmod(clock*1.6+i/12.0,1.0)
		var p = boat-heading*fraction*170
		var spread = heading.orthogonal()*(14+fraction*29)
		var white = Color(0.87,1.0,0.98,(1.0-fraction)*intensity*0.85)
		for side in [-1,1]:
			var a = p+spread*side
			draw_line(a,a+heading*12,white,2.5,true)
	for i in 4:
		var p = boat + Vector2(-100+i*51,-127-abs(i-2)*21+9*sin(clock*4+i))
		var flap = 5*sin(clock*8+i)
		for side in [-1,1]:
			var middle = p+Vector2(7*side,-5)
			draw_polyline([p,middle,p+Vector2(side*14,flap-4)],Color(1,0.96,0.82,intensity),2.3,true)
	Envoy.draw_ship(self,boat,heading,size_on_sea,0.038*sin(clock*6)*intensity)
