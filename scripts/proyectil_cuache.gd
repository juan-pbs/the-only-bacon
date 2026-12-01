extends Node2D

const PAN_TEXTURE := preload("res://assets/sprites/recogibles/cacerola.png")
const IMPACT_SOUND := preload("res://assets/audio/impacto_cacerola.wav")
const SPEED := 620.0
const DAMAGE := 12
const HIT_MASK := 1 | 2 | 16
const MAX_FRAME_STEP := 18.0

var destination := Vector2.ZERO
var control := Vector2.ZERO
var origin := Vector2.ZERO
var elapsed := 0.0
var duration := 1.0
var sprite: Sprite2D


static func point_on_path(start: Vector2, bend: Vector2, end: Vector2, progress: float) -> Vector2:
	return start.lerp(bend, progress).lerp(bend.lerp(end, progress), progress)


func _ready() -> void:
	add_to_group("projectiles")
	origin = global_position
	z_index = 25
	var distance := origin.distance_to(control) + control.distance_to(destination)
	duration = maxf(0.12, distance / SPEED)
	sprite = Sprite2D.new()
	sprite.texture = PAN_TEXTURE
	sprite.scale = Vector2.ONE * 0.085
	add_child(sprite)


func _physics_process(delta: float) -> void:
	var end_time := minf(elapsed + delta, duration)
	var steps := maxi(1, ceili((end_time - elapsed) * SPEED / MAX_FRAME_STEP))
	for step in range(steps):
		var substep := lerpf(elapsed, end_time, float(step + 1) / steps)
		var next := point_on_path(origin, control, destination, substep / duration)
		var ray := PhysicsRayQueryParameters2D.create(global_position, next, HIT_MASK)
		ray.hit_from_inside = true
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			if hit.collider.has_method("take_damage"):
				hit.collider.take_damage(DAMAGE, global_position)
			get_node("/root/Musica").reproducir_efecto(IMPACT_SOUND)
			queue_free()
			return
		global_position = next
	elapsed = end_time
	var progress := elapsed / duration
	sprite.position.y = -sin(PI * progress) * 42.0
	sprite.rotation = elapsed * 17.0
	if elapsed >= duration:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 9.0, Color(0.13, 0.09, 0.07, 0.55))
