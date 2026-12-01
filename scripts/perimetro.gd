@tool
extends Node2D

const WOOD_PANELS := preload("res://assets/sprites/objetos-escenario.png")
const WOOD_REGION := Rect2(1320, 520, 435, 350)
const CUT_WALL_DEPTH := 40.0

@export_enum("Campamento", "Bodegón", "Cocina") var style := 0:
	set(value):
		style = value
		queue_redraw()


func _draw() -> void:
	var map_bounds := Rect2()
	var cutouts: Array[Rect2] = []
	var beveled_cutouts: Array[PackedVector2Array] = []
	for wall in get_children():
		if not wall is StaticBody2D or wall.collision_layer == 0:
			continue
		var inward: Vector2 = wall.get_meta("inward", Vector2.ZERO)
		for collider in wall.get_children():
			if collider is CollisionPolygon2D and wall.has_meta("bisel"):
				beveled_cutouts.append((wall.transform * collider.transform) * collider.polygon)
				continue
			if not collider is CollisionShape2D or not collider.shape is RectangleShape2D:
				continue
			var size: Vector2 = collider.shape.size
			var center: Vector2 = wall.position + collider.position
			var rect := Rect2(center - size * 0.5, size)
			if wall.has_meta("recorte"):
				cutouts.append(rect)
			elif wall.has_meta("muro_interior"):
				_draw_wall(rect, Vector2.DOWN if size.x > size.y else Vector2.RIGHT, true)
			elif inward != Vector2.ZERO:
				map_bounds = rect if not map_bounds.has_area() else map_bounds.merge(rect)
				_draw_wall(rect, inward)
	draw_set_transform(Vector2.ZERO)
	var outside: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	for cutout in cutouts:
		draw_rect(cutout, outside)
	for cutout in cutouts:
		_draw_cutout_edge(cutout, map_bounds)
	for cutout in beveled_cutouts:
		_mask_beveled_corner(cutout, outside)
	for cutout in beveled_cutouts:
		_draw_beveled_edge(cutout)


func _mask_beveled_corner(points: PackedVector2Array, outside: Color) -> void:
	draw_colored_polygon(points, outside)
	for index in range(2):
		var start := points[index]
		var end := points[index + 1]
		var outward := start.direction_to(end).rotated(PI * 0.5)
		var opposite := points[2] if index == 0 else points[0]
		if (opposite - start).dot(outward) > 0.0:
			outward = -outward
		var padding := outward * (CUT_WALL_DEPTH + 2.0)
		draw_colored_polygon(PackedVector2Array([start, end, end + padding, start + padding]), outside)


func _draw_beveled_edge(points: PackedVector2Array) -> void:
	# The first two segments join existing exterior edges. The remaining segments face the map.
	for index in range(2, points.size()):
		var start := points[index]
		var end := points[(index + 1) % points.size()]
		var along := start.direction_to(end)
		var inward := along.rotated(PI * 0.5)
		if (points[1] - start).dot(inward) > 0.0:
			start = end
			along = -along
			inward = -inward
		_draw_wall_run(start - inward * CUT_WALL_DEPTH, along, points[index].distance_to(end), CUT_WALL_DEPTH)


func _draw_cutout_edge(cutout: Rect2, map_bounds: Rect2) -> void:
	var depth := CUT_WALL_DEPTH
	if cutout.position.x > map_bounds.position.x:
		_draw_wall(Rect2(cutout.position, Vector2(depth, cutout.size.y)), Vector2.LEFT)
	if cutout.end.x < map_bounds.end.x:
		_draw_wall(Rect2(cutout.end.x - depth, cutout.position.y, depth, cutout.size.y), Vector2.RIGHT)
	if cutout.position.y > map_bounds.position.y:
		_draw_wall(Rect2(cutout.position, Vector2(cutout.size.x, depth)), Vector2.UP)
	if cutout.end.y < map_bounds.end.y:
		_draw_wall(Rect2(cutout.position.x, cutout.end.y - depth, cutout.size.x, depth), Vector2.DOWN)


func _draw_wall(rect: Rect2, inward: Vector2, interior := false) -> void:
	var along := inward.rotated(-PI * 0.5).round()
	var length := rect.size.dot(along.abs())
	var depth := rect.size.dot(inward.abs())
	var start := rect.get_center() - along * length * 0.5 - inward * depth * 0.5
	_draw_wall_run(start, along, length, depth, interior)


func _draw_wall_run(start: Vector2, along: Vector2, length: float, depth: float, interior := false) -> void:
	draw_set_transform(start, along.angle())
	match style:
		0:
			if interior:
				_draw_log_barrier(length, depth)
			else:
				_draw_fence(length, depth)
		1:
			_draw_masonry(length, depth)
			if interior:
				_draw_rail(length, depth, Color("#bf9147"), Color("#60452f"))
		2:
			_draw_steel(length, depth)
			if interior:
				_draw_rail(length, depth, Color("#819998"), Color("#354a4b"))
	draw_set_transform(Vector2.ZERO)


func _draw_fence(length: float, depth: float) -> void:
	draw_rect(Rect2(0, 0, length, depth), Color("#382820"))
	var count := maxi(1, roundi(length / 205.0))
	var panel := length / count
	for i in range(count):
		draw_texture_rect_region(WOOD_PANELS, Rect2(i * panel, 0, panel, depth), WOOD_REGION)
	draw_rect(Rect2(0, depth - 6, length, 6), Color("#63442d"))


func _draw_log_barrier(length: float, depth: float) -> void:
	draw_rect(Rect2(0, 0, length, depth), Color("#3c271e"))
	for row in range(3):
		var y := depth * (row + 0.5) / 3.0
		var bark := Color("#854d30") if row % 2 == 0 else Color("#704127")
		draw_line(Vector2(4, y), Vector2(length - 4, y), bark, depth / 3.0 - 3)
		draw_line(Vector2(6, y - 5), Vector2(length - 6, y - 4), Color("#a36b45"), 2)
	for x in range(17, floori(length - 12), 127):
		draw_rect(Rect2(x, 0, 13, depth), Color("#553a2c"))
		draw_rect(Rect2(x + 2, 0, 3, depth), Color("#b19265"))
		draw_circle(Vector2(x + 7, depth * 0.5), 2.5, Color("#241c1a"))


func _draw_rail(length: float, depth: float, highlight: Color, shadow: Color) -> void:
	var y := depth * 0.5
	draw_rect(Rect2(0, y - 5, length, 12), shadow)
	draw_rect(Rect2(0, y - 5, length, 4), highlight)
	for x in range(18, floori(length), 90):
		draw_circle(Vector2(x, y + 1), 2.5, highlight)


func _draw_masonry(length: float, depth: float) -> void:
	draw_rect(Rect2(0, 0, length, depth), Color("#42372e"))
	var block_colors := [Color("#69564a"), Color("#796354"), Color("#725b4a")]
	for row in range(3):
		var band := (depth - 12) / 3.0
		var first := -52.0 if row % 2 else 0.0
		for column in range(ceili((length - first) / 104.0)):
			var left := maxf(0.0, first + column * 104.0)
			var right := minf(length, first + (column + 1) * 104.0 - 4.0)
			if right > left:
				var brick := Rect2(left, row * band, right - left, band - 4)
				draw_rect(brick, block_colors[(column + row * 2) % 3])
				draw_rect(Rect2(brick.position, Vector2(brick.size.x, 3)), Color("#967a64"))
	draw_rect(Rect2(0, depth - 12, length, 12), Color("#57473c"))


func _draw_steel(length: float, depth: float) -> void:
	draw_rect(Rect2(0, 0, length, depth), Color("#252d32"))
	var count := maxi(1, roundi(length / 160.0))
	var panel := length / count
	for i in range(count):
		var start := i * panel + 3.0
		draw_rect(Rect2(start, 7, panel - 6, depth - 25), Color("#454e52") if i % 2 else Color("#50595b"))
		draw_rect(Rect2(start, 7, panel - 6, 4), Color("#697373"))
		if panel > 52.0:
			for offset in [10.0, panel - 17.0]:
				draw_circle(Vector2(start + offset, 20), 3, Color("#222a2f"))
				draw_circle(Vector2(start + offset, depth - 31), 3, Color("#222a2f"))
	draw_rect(Rect2(0, depth - 13, length, 6), Color("#7b6b53"))
