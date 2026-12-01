extends Area2D

const GAP_WIDTH := 50.0
const EDGE_DIRECTIONS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const HISTORY_FILE := "user://salidas_jugadas.cfg"
const HISTORY_SECTION := "ultima_salida"

static var previous_by_level: Dictionary[String, int] = {}

@export var candidates: PackedVector2Array

var selected_index := -1
var inward := Vector2.DOWN


func prepare() -> void:
	var level := get_parent()
	if selected_index < 0:
		selected_index = _pick_exit(level.scene_file_path)

	var floor_node := level.get_node("Pisos")
	var map_size := Vector2(floor_node.columns, floor_node.rows) * 102.0
	var original_edge := _edge_at(position, map_size)
	position = candidates[selected_index]
	inward = _edge_at(position, map_size)
	if original_edge != inward:
		_rebuild_edge(original_edge, false)
	_rebuild_edge(inward, true)


func _pick_exit(scene_path: String) -> int:
	var history := ConfigFile.new()
	history.load(HISTORY_FILE)
	var key := scene_path.get_file()
	var previous: int = previous_by_level.get(scene_path, history.get_value(HISTORY_SECTION, key, -1))
	var choices := range(candidates.size())
	if choices.size() > 1:
		choices.erase(previous)
	var index: int = choices.pick_random()
	previous_by_level[scene_path] = index
	history.set_value(HISTORY_SECTION, key, index)
	var error := history.save(HISTORY_FILE)
	if error != OK:
		push_warning("No se pudo guardar la última salida de %s: %s" % [key, error_string(error)])
	return index


func _edge_at(point: Vector2, map_size: Vector2) -> Vector2:
	var distances := [point.x, point.y, map_size.x - point.x, map_size.y - point.y]
	return EDGE_DIRECTIONS[distances.find(distances.min())]


func _rebuild_edge(side: Vector2, open: bool) -> void:
	var level := get_parent()
	var limits := level.get_node("Limites")
	var axis := side.orthogonal().abs()
	var left := INF
	var right := -INF
	var wall_center := 0.0
	var wall_thickness := 0.0
	for wall: StaticBody2D in limits.get_children():
		if wall.get_meta("inward", Vector2.ZERO) != side:
			continue
		var collider: CollisionShape2D = wall.get_node("CollisionShape2D")
		var shape := collider.shape as RectangleShape2D
		var center := (wall.position + collider.position).dot(axis)
		var radius := shape.size.dot(axis) * 0.5
		left = minf(left, center - radius)
		right = maxf(right, center + radius)
		wall_center = (wall.position + collider.position).dot(side)
		wall_thickness = shape.size.dot(side.abs())
		wall.collision_layer = 0

	var segments: Array[Vector2] = [Vector2(left, right)]
	if open:
		var body_offset: Vector2 = level.get_node("Tocino/CollisionShape2D").position
		var opening := (position + body_offset).dot(axis)
		segments = [
			Vector2(left, opening - GAP_WIDTH * 0.5),
			Vector2(opening + GAP_WIDTH * 0.5, right),
		]

	var boundary := StaticBody2D.new()
	boundary.set_meta("inward", side)
	boundary.collision_layer = 2
	boundary.collision_mask = 0
	boundary.position = wall_center * side
	for segment in segments:
		var shape := RectangleShape2D.new()
		shape.size = (segment.y - segment.x) * axis + wall_thickness * side.abs()
		var collider := CollisionShape2D.new()
		collider.position = (segment.x + segment.y) * 0.5 * axis
		collider.shape = shape
		boundary.add_child(collider)
	limits.add_child(boundary)
	limits.queue_redraw()
