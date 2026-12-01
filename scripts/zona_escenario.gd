@tool
extends Node2D

@export_enum("Tierra apisonada", "Tarima de almacén", "Estación de cocina") var style := 0:
	set(value):
		style = value
		queue_redraw()
@export var size := Vector2(500, 320):
	set(value):
		size = value
		queue_redraw()


func _draw() -> void:
	var area := Rect2(-size * 0.5, size)
	match style:
		0: _draw_camp(area)
		1: _draw_pallet(area)
		2: _draw_kitchen_station(area)


func _draw_camp(area: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var outline := PackedVector2Array()
	for i in range(30):
		var angle := TAU * i / 30.0
		outline.append(Vector2.from_angle(angle) * area.size * rng.randf_range(0.45, 0.50))
	draw_colored_polygon(outline, Color(0.30, 0.18, 0.10, 0.44))
	for i in range(45):
		var offset := Vector2.from_angle(rng.randf_range(0.0, TAU)) * area.size * rng.randf_range(0.27, 0.44)
		draw_line(offset, offset + Vector2(rng.randf_range(3.0, 10.0), 2), Color(0.76, 0.56, 0.30, 0.35), 2)


func _draw_pallet(area: Rect2) -> void:
	draw_rect(area.grow(5), Color(0.22, 0.16, 0.12, 0.64))
	for row in range(ceili(area.size.y / 31.0)):
		var y := area.position.y + row * 31.0
		var height := minf(28.0, area.end.y - y)
		var shade := 0.31 + 0.026 * sin(row * 1.7)
		draw_rect(Rect2(area.position.x, y, area.size.x, height), Color(shade, shade * 0.77, shade * 0.53, 0.82))
		for x in [area.position.x + 12, area.end.x - 12]:
			draw_circle(Vector2(x, y + height * 0.5), 2, Color("#3a332b"))
	draw_rect(area.grow(8), Color(0.83, 0.66, 0.31, 0.65), false, 3)


func _draw_kitchen_station(area: Rect2) -> void:
	draw_rect(area, Color(0.15, 0.19, 0.20, 0.45))
	draw_rect(area.grow(-5), Color(0.71, 0.60, 0.32, 0.74), false, 4)
	for y in [area.position.y + 12, area.end.y - 12]:
		for x in range(ceili(area.position.x + 16), floori(area.end.x - 34), 38):
			draw_line(Vector2(x, y), Vector2(x + 18, y), Color(0.74, 0.61, 0.31, 0.66), 4)
