@tool
extends "res://scripts/peligro.gd"

const CYCLE := 3.6
const WARNING_TIME := 1.7
const STEAM_TIME := 2.5

@export_range(0.0, 3.6, 0.05) var phase_offset := 0.0

var phase := 0.0


func _ready() -> void:
	super._ready()
	phase = phase_offset


func _process(delta: float) -> void:
	phase = fposmod(phase + delta, CYCLE)
	if _venting():
		super._process(delta)
	queue_redraw()


func _venting() -> bool:
	return phase >= WARNING_TIME and phase < STEAM_TIME


func _draw() -> void:
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if shape == null:
		return
	var bounds := Rect2(-shape.size * 0.5, shape.size)
	draw_rect(bounds.grow(5), Color("#5d555a"))
	draw_rect(bounds, Color("#201a24"))
	var warning := phase >= 1.1 and phase < WARNING_TIME
	var stripe := Color("#d7a26f") if warning or _venting() else Color("#736165")
	for y in range(7, int(bounds.size.y), 12):
		var start := bounds.position + Vector2(6, y)
		draw_line(start, start + Vector2(bounds.size.x - 12, 0), stripe, 3.0)
	if _venting():
		var intensity := 1.0 - absf(phase - 2.1) / 0.4
		for i in range(7):
			var x := (i - 3) * bounds.size.x / 7.5
			var y := -8.0 - fposmod(phase * 85.0 + i * 13.0, 53.0)
			draw_circle(Vector2(x, y), 15.0 + (i % 3) * 5.0, Color(0.82, 0.88, 0.86, 0.26 + 0.28 * intensity))
	elif warning:
		for x in [-22, 0, 22]:
			draw_circle(Vector2(x, -6), 5, Color("#f6cd82"))
