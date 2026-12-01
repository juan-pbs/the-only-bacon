extends CharacterBody2D

signal defeated_in_combat

const TLACUA_ATLAS := preload("res://assets/sprites/acciones/tlacua-direcciones.png")
const CUACHE_ATLAS := preload("res://assets/sprites/acciones/cuache-direcciones.png")
const TLACUA_ACTIONS := preload("res://assets/sprites/acciones/tlacua-acciones.png")
const CUACHE_ACTIONS := preload("res://assets/sprites/acciones/cuache-acciones.png")
const OIL_BOTTLE := preload("res://scripts/botella_aceite.gd")
const CUACHE_PROJECTILE := preload("res://scripts/proyectil_cuache.gd")
const TLACUA_ATTACK_SOUND := preload("res://assets/audio/golpe_tlacua.wav")
const CHARGE_WINDUP_SOUND := preload("res://assets/audio/aviso_embestida.wav")
const CHARGE_DASH_SOUND := preload("res://assets/audio/embestida_cuache.wav")
const DEFEATED_SOUND := preload("res://assets/audio/enemigo_vencido.wav")
const CUACHE_THROW_SOUND := preload("res://assets/audio/lanzamiento.wav")
const OIL_THROW_SOUND := preload("res://assets/audio/botella_tlacua.wav")
const DIRECTIONS := ["down", "left", "right", "up"]
const LEVEL_HEALTH := [500, 1000, 2000]
const REGENERATION_DELAY := 4.0
const VISUAL_SCALE := 3.0
const SPRITE_GROUND_OFFSET := Vector2(0, -126)
const CAN_DAMAGE := 50
const HIDE_CLEARANCE := 250.0
const HIDE_SEARCH_TIME := 5.0
const ORIGINAL_CHARGE_RANGE := 290.0
const CHARGE_RANGE := ORIGINAL_CHARGE_RANGE * 4.0
const CATCH_UP_RANGE := ORIGINAL_CHARGE_RANGE * 6.0
const CHARGE_DURATION := 1.5
const CHARGE_HIT_WIDTH := 90.0
const CONTACT_WIDTH := 176.0
const CONTACT_FRONT := 120.0
const CONTACT_BACK := 250.0
const CHARGE_RECOVERY := 0.50
const PAN_WINDUP := 0.55
const GUARD_RANGES := {2: Vector2(690, 800), 3: Vector2(940, 1060)}
const RETREAT_ANGLES := [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]

@export_enum("tlacua", "cuache") var kind := "tlacua"
var target: CharacterBody2D
var patrol_points: Array[Vector2] = []
var patrol_index := 0
var facing := "down"
var enabled := true
var defeated := false
var max_health: int = LEVEL_HEALTH[0]
var health: int = LEVEL_HEALTH[0]
var regeneration_rate := 0.0
var regeneration_delay := 0.0
var regeneration_fraction := 0.0
var stun_time := 0.0
var attack_cooldown := 0.0
var action_state := ""
var action_timer := 0.0
var oil_cooldown := 4.0
var pending_oil := false
var charge_direction := Vector2.ZERO
var charge_remaining := 0.0
var charge_speed := CHARGE_RANGE / CHARGE_DURATION
var hide_search_time := 0.0
var pan_origin := Vector2.ZERO
var pan_control := Vector2.ZERO
var pan_destination := Vector2.ZERO
var ranged_cooldown := 0.0
var ranged_range := 590.0
var guard_post := Vector2.INF
var guard_radius := 420.0
var pursuit_time := 0.0
var last_seen_position := Vector2.ZERO
var routes: RefCounted
var route := PackedVector2Array()
var route_goal := Vector2.INF
var route_retry := 0.0
var attack_sound := AudioStreamPlayer2D.new()

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("throw_targets")
	attack_sound.volume_db = -2.0
	attack_sound.max_distance = 900.0
	attack_sound.attenuation = 0.55
	add_child(attack_sound)
	var atlas: Texture2D = TLACUA_ATLAS if kind == "tlacua" else CUACHE_ATLAS
	var actions: Texture2D = TLACUA_ACTIONS if kind == "tlacua" else CUACHE_ACTIONS
	var bounds := [0, 458, 886, 1317, 1774] if kind == "tlacua" else [0, 428, 890, 1351, 1774]
	var row_split := 448 if kind == "tlacua" else 450
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for index in range(4):
		var direction: String = DIRECTIONS[index]
		var width: int = bounds[index + 1] - bounds[index]
		var idle := _region(atlas, Rect2(bounds[index], 0, width, row_split))
		var step := _region(atlas, Rect2(bounds[index], row_split, width, 887 - row_split))
		frames.add_animation("idle_" + direction)
		frames.add_frame("idle_" + direction, idle)
		frames.add_animation("walk_" + direction)
		frames.set_animation_speed("walk_" + direction, 8.0)
		frames.add_frame("walk_" + direction, idle)
		frames.add_frame("walk_" + direction, step)
	frames.add_animation("attack")
	frames.set_animation_speed("attack", 8.0)
	frames.set_animation_loop("attack", false)
	for pose in [3, 4, 3, 4]:
		frames.add_frame("attack", _action_region(actions, pose))
	frames.add_animation("hurt")
	frames.set_animation_speed("hurt", 7.0)
	frames.set_animation_loop("hurt", false)
	frames.add_frame("hurt", _action_region(actions, 7))
	frames.add_frame("hurt", _action_region(actions, 8))
	frames.add_animation("stunned")
	frames.add_frame("stunned", _action_region(actions, 8))
	sprite.sprite_frames = frames
	sprite.scale = Vector2.ONE * _base_scale()
	sprite.position = SPRITE_GROUND_OFFSET
	sprite.play("idle_down")
	$Nombre.text = "TLACUA" if kind == "tlacua" else "CUACHE"
	$VidaBarra.max_value = max_health
	$VidaBarra.value = health
	$VidaBarra.fill_color = Color(0.93, 0.35, 0.27) if kind == "tlacua" else Color(0.99, 0.68, 0.29)


func configure_level(level: int) -> void:
	max_health = LEVEL_HEALTH[level - 1]
	health = max_health
	$VidaBarra.max_value = max_health
	$VidaBarra.value = health
	if kind == "cuache" and GUARD_RANGES.has(level):
		var ranges: Vector2 = GUARD_RANGES[level]
		guard_radius = ranges.x
		ranged_range = ranges.y


func _process(delta: float) -> void:
	if not enabled:
		return
	_regenerate_health(delta)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	oil_cooldown = maxf(0.0, oil_cooldown - delta)
	ranged_cooldown = maxf(0.0, ranged_cooldown - delta)
	_cancel_attack_if_protected()
	if action_state != "" and action_state != "charge":
		action_timer = maxf(0.0, action_timer - delta)
		if action_state == "oil" and pending_oil and action_timer <= 0.2:
			pending_oil = false
			if _target_exposed():
				_throw_oil()
		if action_timer <= 0.0:
			match action_state:
				"charge_windup":
					action_state = "charge"
					sprite.play("attack")
					attack_sound.stream = CHARGE_DASH_SOUND
					attack_sound.play()
				"ranged":
					_throw_projectile()
					action_state = ""
				"hurt":
					action_state = ""
					sprite.play("stunned" if stun_time > 0.0 or defeated else "idle_" + facing)
				_:
					action_state = ""
	_update_pose()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not enabled or defeated:
		velocity = Vector2.ZERO
		return
	if kind == "tlacua":
		_search_hidden_target(delta)
	_cancel_attack_if_protected()
	var target_exposed := _target_exposed()
	var target_hidden: bool = is_instance_valid(target) and (target.is_hidden or target.spawn_sheltered)
	if not target_exposed:
		pursuit_time = 0.0
	if stun_time > 0.0:
		stun_time = maxf(0.0, stun_time - delta)
		velocity = Vector2.ZERO
		if stun_time <= 0.0 and action_state == "":
			sprite.play("idle_" + facing)
		return
	if action_state == "charge":
		_advance_charge(delta)
		return
	if action_state != "":
		velocity = Vector2.ZERO
		return
	if target_hidden and global_position.distance_to(target.global_position) < HIDE_CLEARANCE:
		_move_in_direction(_retreat_direction(), 180.0)
		return
	var target_visible := _can_see_target()
	var target_distance := global_position.distance_to(target.global_position) if target_visible else INF
	var target_in_guard := target_visible and (guard_post == Vector2.INF or target.global_position.distance_to(guard_post) <= guard_radius)
	if kind == "tlacua":
		pursuit_time = maxf(0.0, pursuit_time - delta)
		if target_visible and target_distance <= CATCH_UP_RANGE:
			last_seen_position = target.global_position
			pursuit_time = 5.0
	if kind == "tlacua" and target_distance <= CATCH_UP_RANGE and attack_cooldown <= 0.0 and _has_charge_lane(target_distance):
		_start_charge()
		return
	if kind == "cuache" and target_in_guard and target_distance <= ranged_range:
		if ranged_cooldown <= 0.0:
			_start_ranged_attack()
		else:
			_move_in_direction(Vector2.ZERO, 0.0)
		return
	if kind == "tlacua" and target_visible and oil_cooldown <= 0.0 and global_position.distance_to(target.global_position) < 650.0:
		_start_oil_throw()
		return
	var destination := global_position
	var chasing := kind == "tlacua" and pursuit_time > 0.0
	if chasing:
		destination = last_seen_position
		if target_visible:
			var toward := global_position.direction_to(target.global_position)
			var clearance := _contact_distance(toward)
			if target_distance < clearance - 12.0:
				_move_in_direction(_retreat_direction(), 185.0)
				return
			var approach: Vector2 = target.global_position - toward * minf(target_distance, clearance)
			if not test_move(global_transform, approach - global_position):
				destination = approach
		if not target_visible and global_position.distance_to(last_seen_position) < 25.0:
			pursuit_time = 0.0
	elif not patrol_points.is_empty():
		destination = patrol_points[patrol_index]
		if global_position.distance_to(destination) < 25.0:
			patrol_index = (patrol_index + 1) % patrol_points.size()
			destination = patrol_points[patrol_index]
	var direction := _direction_to_destination(destination, delta)
	if target_hidden and direction != Vector2.ZERO:
		var closest := Geometry2D.get_closest_point_to_segment(target.global_position, global_position, destination)
		if closest.distance_to(target.global_position) < HIDE_CLEARANCE:
			direction = Vector2.ZERO
	_move_in_direction(direction, 315.0 if chasing else 145.0)


func _direction_to_destination(destination: Vector2, delta: float) -> Vector2:
	var offset := destination - global_position
	if offset.length_squared() <= 64.0:
		return Vector2.ZERO
	route_retry = maxf(0.0, route_retry - delta)
	if routes == null or not test_move(global_transform, offset):
		route.clear()
		route_retry = 0.0
		return offset.normalized()
	while not route.is_empty() and global_position.distance_squared_to(route[0]) <= 81.0:
		route.remove_at(0)
	var waypoint_blocked := not route.is_empty() and test_move(global_transform, route[0] - global_position)
	if route_goal.distance_squared_to(destination) > 4096.0 or (route_retry <= 0.0 and (route.is_empty() or waypoint_blocked)):
		route = routes.find_path(self, destination)
		route_goal = destination
		route_retry = 0.4
		while not route.is_empty() and global_position.distance_squared_to(route[0]) <= 81.0:
			route.remove_at(0)
	if route.is_empty():
		return Vector2.ZERO
	var waypoint := route[0]
	if guard_post != Vector2.INF and waypoint.distance_to(guard_post) > guard_radius:
		return Vector2.ZERO
	return global_position.direction_to(waypoint)


func _cancel_attack_if_protected() -> void:
	if action_state in ["charge_windup", "oil", "ranged"] and not _target_exposed():
		action_state = ""
		action_timer = 0.0
		pending_oil = false
		sprite.play("idle_" + facing)


func _search_hidden_target(delta: float) -> void:
	if (
		not is_instance_valid(target) or target.spawn_sheltered or not target.is_hidden
		or global_position.distance_to(target.global_position) > CATCH_UP_RANGE
	):
		hide_search_time = 0.0
		return
	hide_search_time += delta
	if hide_search_time >= HIDE_SEARCH_TIME:
		hide_search_time = 0.0
		target.reveal_from_cover()
		last_seen_position = target.global_position
		pursuit_time = 5.0


func _contact_distance(toward: Vector2) -> float:
	if toward.is_zero_approx():
		return CONTACT_WIDTH
	var vertical := CONTACT_BACK if toward.y < 0.0 else CONTACT_FRONT
	return 1.0 / Vector2(toward.x / CONTACT_WIDTH, toward.y / vertical).length()


func _has_charge_lane(distance: float) -> bool:
	var toward := global_position.direction_to(target.global_position)
	var approach := distance - _contact_distance(toward)
	return approach <= 0.0 or not test_move(global_transform, toward * approach)


func _retreat_direction() -> Vector2:
	var away := target.global_position.direction_to(global_position)
	if away == Vector2.ZERO:
		away = Vector2.DOWN
	for angle in RETREAT_ANGLES:
		var direction := away.rotated(angle)
		var motion := direction * 24.0
		if guard_post != Vector2.INF and (global_position + motion).distance_to(guard_post) > guard_radius:
			continue
		if not test_move(global_transform, motion):
			return direction
	return Vector2.ZERO


func _move_in_direction(direction: Vector2, speed: float) -> void:
	velocity = direction * speed
	move_and_slide()
	if direction != Vector2.ZERO:
		_face_direction(direction)
	var animation := ("walk_" if direction != Vector2.ZERO else "idle_") + facing
	if sprite.animation != animation:
		sprite.play(animation)


func _face_direction(direction: Vector2) -> void:
	if absf(direction.x) > absf(direction.y):
		facing = "right" if direction.x > 0 else "left"
	else:
		facing = "down" if direction.y > 0 else "up"


func take_hit(amount: int = CAN_DAMAGE, stun_duration: float = 2.0) -> void:
	if defeated:
		return
	health = maxi(0, health - amount)
	$VidaBarra.value = health
	regeneration_delay = REGENERATION_DELAY
	regeneration_fraction = 0.0
	stun_time = stun_duration
	action_state = "hurt"
	action_timer = 0.55
	pending_oil = false
	velocity = Vector2.ZERO
	sprite.flip_h = facing == "left"
	sprite.play("hurt")
	if health <= 0:
		defeated = true
		get_node("/root/Musica").reproducir_efecto(DEFEATED_SOUND)
		defeated_in_combat.emit()


func _regenerate_health(delta: float) -> void:
	if regeneration_rate <= 0.0 or defeated or health >= max_health:
		return
	var recovery_time := maxf(0.0, delta - regeneration_delay)
	regeneration_delay = maxf(0.0, regeneration_delay - delta)
	regeneration_fraction += recovery_time * regeneration_rate
	var restored := floori(regeneration_fraction)
	if restored > 0:
		regeneration_fraction -= restored
		health = mini(max_health, health + restored)
		$VidaBarra.value = health


func _start_charge() -> void:
	var catch_up := global_position.distance_to(target.global_position) > CHARGE_RANGE
	charge_direction = global_position.direction_to(target.global_position)
	if charge_direction.is_zero_approx():
		charge_direction = Vector2.DOWN
	_face_direction(charge_direction)
	action_state = "charge_windup"
	action_timer = 0.48 if catch_up else 0.36
	charge_remaining = CATCH_UP_RANGE if catch_up else CHARGE_RANGE
	charge_speed = charge_remaining / CHARGE_DURATION
	velocity = Vector2.ZERO
	sprite.play("idle_" + facing)
	attack_sound.stream = CHARGE_WINDUP_SOUND
	attack_sound.play()


func _advance_charge(delta: float) -> void:
	var travel := minf(charge_remaining, charge_speed * delta)
	var contact := false
	if _target_exposed():
		var offset: Vector2 = target.global_position - global_position
		var forward := offset.dot(charge_direction)
		var sideways := absf(offset.cross(charge_direction))
		if forward >= 0.0 and sideways <= CHARGE_HIT_WIDTH and _can_see_target():
			var clearance := _contact_distance(offset.normalized())
			var contact_at := maxf(0.0, forward - sqrt(maxf(0.0, clearance * clearance - sideways * sideways)))
			if contact_at <= travel:
				travel = contact_at
				contact = true
	velocity = charge_direction * charge_speed
	var collision := move_and_collide(charge_direction * travel) if travel > 0.0 else null
	charge_remaining -= travel
	if contact and collision == null:
		target.take_damage(18, global_position)
	if contact or collision != null:
		attack_sound.stream = TLACUA_ATTACK_SOUND
		attack_sound.play()
	if contact or collision != null or charge_remaining <= 0.01:
		_finish_charge()


func _finish_charge() -> void:
	if _can_see_target():
		last_seen_position = target.global_position
		pursuit_time = 5.0
	action_state = "charge_recovery"
	action_timer = CHARGE_RECOVERY
	attack_cooldown = 2.1
	velocity = Vector2.ZERO
	sprite.play("idle_" + facing)


func _start_oil_throw() -> void:
	action_state = "oil"
	action_timer = 0.55
	oil_cooldown = 7.0
	pending_oil = true
	sprite.flip_h = facing == "left"
	sprite.play("attack")


func _start_ranged_attack() -> void:
	pan_origin = hitbox.global_position
	var distance := pan_origin.distance_to(target.hitbox.global_position)
	var lead := clampf(distance / CUACHE_PROJECTILE.SPEED * 0.28, 0.08, 0.36)
	pan_destination = target.hitbox.global_position + target.velocity.limit_length(390.0) * lead
	pan_destination = pan_origin + (pan_destination - pan_origin).limit_length(ranged_range)
	var direction := pan_origin.direction_to(pan_destination)
	pan_control = _plan_pan_control(direction)
	action_state = "ranged"
	action_timer = PAN_WINDUP
	ranged_cooldown = 2.6
	velocity = Vector2.ZERO
	_face_direction(direction)
	sprite.flip_h = direction.x < 0.0
	sprite.play("attack")


func _plan_pan_control(direction: Vector2) -> Vector2:
	var midpoint := pan_origin.lerp(pan_destination, 0.5)
	var bend := direction.orthogonal() * clampf(pan_origin.distance_to(pan_destination) * 0.23, 20.0, 150.0)
	var space := get_world_2d().direct_space_state
	for side in [1.0, -1.0, 0.35, -0.35]:
		var control: Vector2 = midpoint + bend * side
		var previous := pan_origin
		var clear := true
		for step in range(1, 13):
			var point := CUACHE_PROJECTILE.point_on_path(pan_origin, control, pan_destination, step / 12.0)
			var ray := PhysicsRayQueryParameters2D.create(previous, point, 18)
			if not space.intersect_ray(ray).is_empty():
				clear = false
				break
			previous = point
		if clear:
			return control
	return midpoint


func _throw_projectile() -> void:
	var projectile := CUACHE_PROJECTILE.new()
	projectile.control = pan_control
	projectile.destination = pan_destination
	projectile.position = get_parent().to_local(pan_origin)
	get_parent().add_child(projectile)
	attack_sound.stream = CUACHE_THROW_SOUND
	attack_sound.play()


func _throw_oil() -> void:
	if not is_instance_valid(target):
		return
	var bottle: Node2D = OIL_BOTTLE.new()
	bottle.destination = target.global_position + target.velocity * 0.25
	bottle.position = global_position
	get_parent().add_child(bottle)
	attack_sound.stream = OIL_THROW_SOUND
	attack_sound.play()


func _can_see_target() -> bool:
	if not _target_exposed():
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 18)
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _target_exposed() -> bool:
	return is_instance_valid(target) and not target.spawn_sheltered and not target.is_hidden and not target.is_on_obstacle


func _draw() -> void:
	if action_state == "ranged":
		var color := Color(1.0, 0.73, 0.40, 0.78)
		for step in range(1, 12):
			var point := CUACHE_PROJECTILE.point_on_path(pan_origin, pan_control, pan_destination, step / 12.0)
			draw_circle(to_local(point), 4.0, color)
		draw_arc(to_local(pan_destination), 20.0, 0.0, TAU, 20, color, 2.0)
	if action_state == "charge_windup":
		var color := Color(1.0, 0.30, 0.17, 0.82)
		for distance in range(28, ceili(charge_remaining), 74):
			draw_line(charge_direction * distance, charge_direction * minf(distance + 37.0, charge_remaining), color, 5.0)


func _base_scale() -> float:
	return (0.4 if kind == "tlacua" else 0.38) * VISUAL_SCALE


func _update_pose() -> void:
	var step := sprite.frame
	var base := _base_scale()
	var pose_offset := Vector2.ZERO
	if action_state in ["charge", "ranged"]:
		sprite.flip_h = facing == "left"
		pose_offset = Vector2(8 if facing == "right" else (-8 if facing == "left" else 0), -8 if step in [1, 2] else 0)
		sprite.rotation = (-0.12 if step in [0, 1] else 0.14) * (-1 if facing == "left" else 1)
		sprite.scale = Vector2(base * 1.12, base * 0.95) if step in [1, 2] else Vector2.ONE * base
	elif action_state == "hurt" or sprite.animation == "stunned":
		pose_offset = Vector2(-5 if step == 0 else 5, 4)
		sprite.rotation = -0.17 if step == 0 else 0.17
		sprite.scale = Vector2(base * 1.08, base * 0.92)
	elif sprite.animation.begins_with("walk"):
		sprite.flip_h = false
		pose_offset = Vector2(0, -5 if step == 0 else 4)
		sprite.rotation = -0.065 if step == 0 else 0.065
		sprite.scale = Vector2(base * 1.06, base * 0.95) if step == 0 else Vector2(base * 0.95, base * 1.06)
	else:
		sprite.flip_h = false
		sprite.rotation = 0.0
		sprite.scale = Vector2.ONE * base
	sprite.position = SPRITE_GROUND_OFFSET + pose_offset
	sprite.modulate = Color(1.0, 0.65, 0.65, 1.0) if action_state == "hurt" else Color.WHITE


func _region(atlas: Texture2D, rect: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = rect
	return texture


func _action_region(atlas: Texture2D, index: int) -> AtlasTexture:
	return _region(atlas, Rect2((index % 3) * 512, (index / 3) * 341, 512, 341))
