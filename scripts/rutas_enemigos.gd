extends RefCounted

const CELL_SIZE := 64.0
const COLLISION_CLEARANCE := 32.0
const BLOCKING_LAYERS := 18

var grid := AStarGrid2D.new()


func _init(level: Node2D, map_size: Vector2, hitbox_offset: Vector2) -> void:
	grid.region = Rect2i(Vector2i.ZERO, Vector2i((map_size / CELL_SIZE).ceil()))
	grid.cell_size = Vector2.ONE * CELL_SIZE
	grid.offset = grid.cell_size * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for child in level.find_children("*", "CollisionShape2D", true, false):
		var collider := child as CollisionShape2D
		var body := collider.get_parent() as StaticBody2D
		if body == null or collider.disabled or collider.shape == null or (body.collision_layer & BLOCKING_LAYERS) == 0:
			continue
		var bounds: Rect2 = collider.global_transform * collider.shape.get_rect()
		bounds.position -= hitbox_offset
		var cells := _cells_in(bounds.grow(COLLISION_CLEARANCE))
		if cells.has_area():
			grid.fill_solid_region(cells)
	for child in level.find_children("*", "CollisionPolygon2D", true, false):
		var collider := child as CollisionPolygon2D
		var body := collider.get_parent() as StaticBody2D
		if body != null and not collider.disabled and (body.collision_layer & BLOCKING_LAYERS) != 0:
			var root_space := Transform2D(0.0, -hitbox_offset) * collider.global_transform
			_mark_polygon(root_space * collider.polygon)


func _cells_in(bounds: Rect2) -> Rect2i:
	var first := Vector2i(((bounds.position - grid.offset) / CELL_SIZE).ceil())
	var last := Vector2i(((bounds.end - grid.offset) / CELL_SIZE).floor())
	return Rect2i(first, last - first + Vector2i.ONE).intersection(grid.region)


func _mark_polygon(points: PackedVector2Array) -> void:
	if points.size() < 3:
		return
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var cells := _cells_in(bounds.grow(COLLISION_CLEARANCE))
	for x in range(cells.position.x, cells.end.x):
		for y in range(cells.position.y, cells.end.y):
			var cell := Vector2i(x, y)
			var center := grid.get_point_position(cell)
			if Geometry2D.is_point_in_polygon(center, points):
				grid.set_point_solid(cell)
				continue
			for index in range(points.size()):
				var next := points[(index + 1) % points.size()]
				var near := Geometry2D.get_closest_point_to_segment(center, points[index], next)
				if center.distance_to(near) <= COLLISION_CLEARANCE:
					grid.set_point_solid(cell)
					break


func find_path(enemy: CharacterBody2D, destination: Vector2) -> PackedVector2Array:
	var start := _nearest_cell(enemy.global_position, enemy)
	var goal := _nearest_cell(destination)
	if not grid.region.has_point(start) or not grid.region.has_point(goal):
		return PackedVector2Array()
	return grid.get_point_path(start, goal)


func _nearest_cell(point: Vector2, enemy: CharacterBody2D = null) -> Vector2i:
	var cell := Vector2i((point / CELL_SIZE).floor())
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for x in range(cell.x - 2, cell.x + 3):
		for y in range(cell.y - 2, cell.y + 3):
			var candidate := Vector2i(x, y)
			if not grid.region.has_point(candidate) or grid.is_point_solid(candidate):
				continue
			var center := grid.get_point_position(candidate)
			var distance := point.distance_squared_to(center)
			if distance < best_distance and (enemy == null or not enemy.test_move(enemy.global_transform, center - point)):
				best = candidate
				best_distance = distance
	return best
