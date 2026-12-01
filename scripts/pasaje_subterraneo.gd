@tool
extends Node2D

const FLOOR := Rect2(0, 0, 290, 396)


func _draw() -> void:
	draw_rect(FLOOR, Color("#302b38"))
	for y in range(0, int(FLOOR.size.y), 36):
		var offset := 30 if y % 72 == 0 else 0
		for x in range(-offset, int(FLOOR.size.x), 60):
			var tile := Rect2(x + 1, y + 1, 58, 34).intersection(FLOOR)
			var shade := 0.19 + 0.009 * ((x + y) % 7)
			draw_rect(tile, Color(shade, shade * 0.94, shade * 1.14))
	draw_rect(Rect2(5, 0, 13, 396), Color("#161621"))
	draw_rect(Rect2(272, 0, 14, 396), Color("#161621"))
	for x in [10, 279]:
		draw_line(Vector2(x, 4), Vector2(x, 391), Color("#795d53"), 6.0)
		draw_line(Vector2(x - 1, 4), Vector2(x - 1, 391), Color("#aa8066"), 2.0)
		for y in range(12, 395, 66):
			draw_rect(Rect2(x - 7, y, 14, 5), Color("#98908a"))
	for i in range(5):
		var y := FLOOR.end.y - 50.0 + i * 10.0
		draw_rect(Rect2(23, y, 245, 10), Color("#4f454b").lightened(i * 0.045))
		draw_line(Vector2(23, y + 1), Vector2(268, y + 1), Color("#a48a78"), 2.0)
	draw_rect(Rect2(0, 3, 290, 4), Color("#6b5654"))
