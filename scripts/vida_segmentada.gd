@tool
extends Control

const SEGMENTS := 4
const GAP := 4.0
const TRACK_COLOR := Color("#38221e")
const EDGE_COLOR := Color("#9c694f")

@export var max_value := 500:
	set(amount):
		max_value = maxi(1, amount)
		queue_redraw()
@export var value := 500:
	set(amount):
		value = amount
		queue_redraw()
@export var fill_color := Color("#ea6148"):
	set(color):
		fill_color = color
		queue_redraw()


func _draw() -> void:
	var height := (size.y - (SEGMENTS - 1) * GAP) / SEGMENTS
	var total_fill := clampf(float(value) / max_value, 0.0, 1.0) * SEGMENTS
	for index in range(SEGMENTS):
		var track := Rect2(Vector2(0.0, index * (height + GAP)), Vector2(size.x, height))
		draw_rect(track, TRACK_COLOR)
		var fill := track.grow(-2.0)
		fill.size.x *= clampf(total_fill - index, 0.0, 1.0)
		if fill.size.x > 0.0:
			draw_rect(fill, fill_color)
			draw_line(fill.position, Vector2(fill.end.x, fill.position.y), fill_color.lightened(0.3), 1.0)
		draw_rect(track, EDGE_COLOR, false, 1.0)
