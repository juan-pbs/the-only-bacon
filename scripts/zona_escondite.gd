extends Area2D

const SHADOW := Color(0.02, 0.025, 0.065, 0.92)
const EDGE := Color(1.0, 0.82, 0.49, 0.85)

@onready var collision: CollisionShape2D = $Colision


func _ready() -> void:
	add_to_group("hide_zones")
	z_index = -1
	body_entered.connect(_entered)
	body_exited.connect(_exited)


func _draw() -> void:
	draw_set_transform_matrix(collision.transform)
	if collision.shape is RectangleShape2D:
		var size: Vector2 = collision.shape.size
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = SHADOW
		shadow.border_color = EDGE
		shadow.set_border_width_all(2)
		shadow.border_width_top = 0
		shadow.corner_radius_bottom_left = 9
		shadow.corner_radius_bottom_right = 9
		draw_style_box(shadow, Rect2(-size / 2.0, size))
	elif collision.shape is CircleShape2D:
		var radius: float = collision.shape.radius
		draw_circle(Vector2.ZERO, radius, SHADOW, true, -1.0, true)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, EDGE, 3.0, true)


func _entered(body: Node2D) -> void:
	if body.has_method("enter_hide_zone"):
		body.enter_hide_zone()


func _exited(body: Node2D) -> void:
	if body.has_method("exit_hide_zone"):
		body.exit_hide_zone()
