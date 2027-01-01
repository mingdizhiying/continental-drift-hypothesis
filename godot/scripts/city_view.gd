extends Node2D
const Relief = preload("res://scripts/island.gd")
var relief = Relief.new()
signal selected(id: String)
var city_id: String
var plates: Array[Polygon2D] = []
var vision_level = "full"

func _ready() -> void:
	for i in 4:
		var plate = $Plate if i == 0 else $Plate.duplicate()
		if i > 0:
			add_child(plate)
		plates.append(plate)
	add_child(relief)
	$LabelRoot/Button.pressed.connect(func(): selected.emit(city_id))

func configure(c: Dictionary, definition: CityDefinition, _index: int, current: bool, chosen: bool) -> void:
	city_id = c.id
	set_meta("barrier_complete", c.barrier >= 6)
	set_meta("beacon_lit", c.get("beacon") != null)
	var polygons = TerritoryRules.polygons({"x": 0.0, "y": 0.0, "territory": c.territory})
	var tiles: Array = []
	for i in 4:
		var points = PackedVector2Array()
		for vertex in TerritoryRules.packed(polygons[i]):
			points.append(Relief.project(vertex).snapped(Vector2(0.001,0.001)))
		tiles.append(points)
		plates[i].polygon = points
		plates[i].color = definition.tint
	relief.configure(tiles, _index, c, chosen, current)
	$Halo.hide()
	$Marker.color = Color("fff1b4")
	$LabelRoot/Button.text = c.name
	$LabelRoot/Button.button_pressed = chosen
	$LabelRoot/Status.text = ("✦ 誓约生效" if WorldRules.oath_active(c) else "◇ 誓约休眠") if c.oath != null else ("当前治理" if current else "尚未立誓")
	$LabelRoot/Status.modulate = Color("e2bd79") if current else Color("b6c6bf")
	$LabelRoot/Button.tooltip_text = "%s · %s\n点击查看；板块可以重叠，不阻挡漂移。" % [c.name, c.lore]

func set_label_offset(offset: Vector2) -> void:
	$LabelRoot.position = offset

func apply_vision(level: String, details: bool = true) -> void:
	vision_level = level
	visible = level != "hidden"
	for plate in plates:
		plate.visible = level == "full"
	relief.visible = level == "full"
	$LabelRoot/Button.disabled = level != "full"
	if level == "full" and not details:
		$LabelRoot/Status.text = "接壤领土 · 城内未知"
		$LabelRoot/Button.tooltip_text = "可见接壤领土，城内情况仍被迷雾掩盖。"
	if level == "center":
		$Halo.hide()
		$LabelRoot/Status.text = "贸易城市 · 仅中心点"
		$LabelRoot/Status.modulate = Color("91b6c4")
		$LabelRoot/Button.tooltip_text = "只可见贸易城市中心，领土与城内情况被迷雾掩盖。"
	$Marker.visible = level == "center"
	$Halo.visible = level == "center"
	$LabelRoot/Button.mouse_filter = Control.MOUSE_FILTER_IGNORE if level == "center" else Control.MOUSE_FILTER_STOP

func contains_point(point: Vector2) -> bool:
	if vision_level != "full":
		return false
	for plate in plates:
		if Geometry2D.is_point_in_polygon(point, plate.polygon):
			return true
	return false
