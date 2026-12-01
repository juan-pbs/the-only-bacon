extends Area2D

const CAN_STRIP := preload("res://assets/sprites/tocino_animado/tiras/can_spin.png")
const PAN_TEXTURE := preload("res://assets/sprites/recogibles/cacerola.png")
const CAN_IMPACT := preload("res://assets/audio/impacto_lata.wav")
const PAN_IMPACT := preload("res://assets/audio/impacto_cacerola.wav")
const CRITICAL_IMPACT := preload("res://assets/audio/impacto_critico.wav")
const SPEED := 650.0
const GUIDED_SPEED := 1120.0
const LOCK_RANGE := 1200.0
const CRITICAL_CHANCE := 0.10
const BASE_DAMAGE := 50
const CRITICAL_DAMAGE := 100
const GUIDED_LIFETIME := 3.2
const MAX_LEAD_TIME := 0.28
const MISS_ANGLE := PI * 0.25
const WALL_MASK := 2

var direction := Vector2.UP
var lifetime := 0.9
var hit_chance := 0.50
var stun_duration := 2.0
var item_kind := "can"
var aimed := false
var target: CharacterBody2D
var shooter: CharacterBody2D
var ignored_targets: Array[RID] = []


func _ready() -> void:
	add_to_group("projectiles")
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("spin")
	frames.set_animation_speed("spin", 12.0)
	for index in range(4):
		var texture := AtlasTexture.new()
		texture.atlas = CAN_STRIP
		texture.region = Rect2(index * 160, 0, 160, 160)
		frames.add_frame("spin", texture)
	$AnimatedSprite2D.sprite_frames = frames
	if item_kind == "pan":
		$AnimatedSprite2D.visible = false
		var pan_sprite := Sprite2D.new()
		pan_sprite.texture = PAN_TEXTURE
		pan_sprite.scale = Vector2.ONE * 0.06
		add_child(pan_sprite)
	$AnimatedSprite2D.play("spin")
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not aimed:
		aimed = true
		_aim_throw()
	var tracking: bool = is_instance_valid(target) and not target.defeated
	var speed := SPEED
	var sweep_mask := WALL_MASK
	if tracking:
		if overlaps_body(target):
			_on_body_entered(target)
			return
		speed = GUIDED_SPEED
		sweep_mask |= target.collision_layer
		var offset := _guided_point() - global_position
		if not offset.is_zero_approx():
			direction = offset.normalized()
	var next := global_position + direction.normalized() * speed * delta
	var sweep := PhysicsRayQueryParameters2D.create(global_position, next, sweep_mask)
	sweep.hit_from_inside = true
	sweep.exclude = ignored_targets
	var collision := get_world_2d().direct_space_state.intersect_ray(sweep)
	if not collision.is_empty():
		_on_body_entered(collision.collider)
		return
	global_position = next
	if item_kind == "pan":
		rotation += delta * 12.0
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _aim_throw() -> void:
	var candidate := _find_target()
	if candidate == null:
		return
	var aim_point: Vector2 = candidate.hitbox.global_position
	var toward_target := global_position.direction_to(aim_point)
	if toward_target.is_zero_approx():
		toward_target = direction.normalized()
	if randf() < hit_chance:
		target = candidate
		direction = toward_target
		lifetime = GUIDED_LIFETIME
		for enemy in get_tree().get_nodes_in_group("throw_targets"):
			if enemy != target and enemy.get_world_2d() == get_world_2d():
				ignored_targets.append(enemy.get_rid())
	else:
		var turn := MISS_ANGLE if direction.cross(toward_target) <= 0.0 else -MISS_ANGLE
		direction = toward_target.rotated(turn)


func _guided_point() -> Vector2:
	var center: Vector2 = target.hitbox.global_position
	var travel_time := global_position.distance_to(center) / GUIDED_SPEED
	var lead := target.velocity.limit_length(GUIDED_SPEED * 0.85) * minf(travel_time, MAX_LEAD_TIME)
	if lead.is_zero_approx() or not _clear_shot(center + lead):
		return center
	return center + lead


func _clear_shot(point: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position, point, WALL_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _find_target() -> CharacterBody2D:
	var closest: CharacterBody2D
	var closest_distance := LOCK_RANGE
	var world := get_world_2d()
	for enemy in get_tree().get_nodes_in_group("throw_targets"):
		if enemy.defeated or enemy.get_world_2d() != world:
			continue
		var aim_point: Vector2 = enemy.hitbox.global_position
		var offset := aim_point - global_position
		var distance := offset.length()
		if distance >= closest_distance:
			continue
		if distance <= 0.01 or _clear_shot(aim_point):
			closest = enemy
			closest_distance = distance
	return closest


func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if body.has_method("take_hit"):
		if body != target or target.defeated:
			return
		var critical := randf() < CRITICAL_CHANCE
		body.take_hit(CRITICAL_DAMAGE if critical else BASE_DAMAGE, stun_duration)
		var sound := PAN_IMPACT if item_kind == "pan" else CAN_IMPACT
		if critical:
			sound = CRITICAL_IMPACT
			if is_instance_valid(shooter):
				shooter.item_notice.emit("¡Crítico! 100 de daño")
		get_node("/root/Musica").reproducir_efecto(sound)
	queue_free()
