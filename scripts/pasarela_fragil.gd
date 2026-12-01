@tool
extends "res://scripts/peligro.gd"

const COLLAPSE_SOUND := preload("res://assets/audio/impacto_lata.wav")
const FALL_TIME := 0.55
const REBUILD_TIME := 4.0
const PLANKS := 5

@export_range(1.0, 2.0, 0.05) var collapse_delay := 1.4

var elapsed := -1.0


func _process(delta: float) -> void:
	if elapsed < 0.0:
		for body in get_overlapping_bodies():
			if body.has_method("take_damage") and body.jump_time <= 0.0 and not body.is_on_obstacle:
				elapsed = 0.0
				break
		return

	var was_intact := elapsed < collapse_delay
	elapsed += delta
	if elapsed >= collapse_delay:
		if was_intact:
			get_node("/root/Musica").reproducir_efecto(COLLAPSE_SOUND)
		super._process(delta)
		if elapsed >= collapse_delay + FALL_TIME + REBUILD_TIME and not has_overlapping_bodies():
			elapsed = -1.0
	queue_redraw()


func _draw() -> void:
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if shape == null:
		return
	var bounds := Rect2(-shape.size * 0.5, shape.size)
	draw_rect(bounds.grow(9), Color("#68514b"))
	draw_rect(bounds.grow(4), Color("#312828"))
	draw_rect(bounds, Color("#130f1b"))
	for y in range(12, int(bounds.size.y), 16):
		var start := bounds.position + Vector2(7, y)
		draw_line(start, start + Vector2(bounds.size.x - 14.0, 0), Color("#3d3246"), 2.0)

	var warning := clampf(elapsed / collapse_delay, 0.0, 1.0)
	var fall := clampf((elapsed - collapse_delay) / FALL_TIME, 0.0, 1.0)
	if fall >= 1.0:
		return
	var shake := sin(elapsed * 53.0) * warning * 3.0
	var plank_width := bounds.size.x / PLANKS
	var alpha := 1.0 - fall
	for i in range(PLANKS):
		var center := Vector2(bounds.position.x + (i + 0.5) * plank_width + shake, shake * 0.5)
		center += Vector2((i - 2) * 11.0, 38.0 + i * 4.0) * fall * fall
		draw_set_transform(center, (i - 2.0) * fall * 0.30)
		var plank := Rect2(-plank_width * 0.5 + 1.0, bounds.position.y, plank_width - 2.0, bounds.size.y)
		var color := Color("#8d7866") if i % 2 == 0 else Color("#776455")
		color = color.lerp(Color("#d19050"), warning * 0.55)
		color.a = alpha
		draw_rect(plank, color)
		draw_line(plank.position + Vector2(2, 2), Vector2(plank.position.x + 2, plank.end.y - 2), Color(0.9, 0.74, 0.54, 0.65 * alpha), 2.0)
		for y in [plank.position.y + 7.0, plank.end.y - 7.0]:
			draw_circle(Vector2(0, y), 2.5, Color(0.20, 0.15, 0.14, alpha))
		if warning > 0.0:
			var crack := PackedVector2Array([Vector2(-plank_width * 0.5, 7 - i * 4), Vector2(-3, 4 - i * 4), Vector2(1, 11 - i * 4), Vector2(plank_width * 0.5, 3 - i * 4)])
			draw_polyline(crack, Color(0.14, 0.07, 0.10, warning * alpha), 3.0)
	draw_set_transform(Vector2.ZERO)
