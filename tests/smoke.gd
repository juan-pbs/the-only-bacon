extends SceneTree

# Run with: godot --headless --path . --script res://tests/smoke.gd

var elapsed := 0.0


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 15.0:
		push_error("Smoke test timed out")
		quit(1)
	return false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var music: AudioStreamPlayer = root.get_node("Musica")
	var track: AudioStreamWAV = music.stream
	assert(track.loop_mode == AudioStreamWAV.LOOP_FORWARD and track.loop_end > track.loop_begin)
	music.play()
	assert(music.playing)
	music.stop()
	await _check_throws()
	for number in [1, 2, 3]:
		var scene: Node2D = load("res://nivel_%d.tscn" % number).instantiate()
		root.add_child(scene)
		await process_frame
		await physics_frame
		await process_frame
		assert(scene.get_node("Pisos/PisoVisible").texture != null)
		var starting_time: float = [60.0, 120.0, 240.0][number - 1]
		assert(scene.remaining > starting_time - 1.0 and scene.remaining <= starting_time)
		assert(scene.enemies.size() == (1 if number == 1 else 2))
		var exit_area: Area2D = scene.get_node("Salida")
		var opening: RectangleShape2D = exit_area.get_node("CollisionShape2D").shape
		assert(opening.size.x <= 45.0 and opening.size.y <= 45.0)
		var exit_query := PhysicsShapeQueryParameters2D.new()
		exit_query.shape = scene.get_node("Tocino/CollisionShape2D").shape
		var body_offset: Vector2 = scene.get_node("Tocino/CollisionShape2D").position
		exit_query.transform = Transform2D(0.0, exit_area.global_position + body_offset)
		exit_query.collision_mask = 18
		assert(scene.get_world_2d().direct_space_state.intersect_shape(exit_query, 1).is_empty(), "Exit blocked in level %d" % number)
		var blocked_side: Vector2 = exit_area.inward.orthogonal() * 30.0
		exit_query.transform = Transform2D(0.0, exit_area.global_position + body_offset + blocked_side)
		assert(not scene.get_world_2d().direct_space_state.intersect_shape(exit_query, 1).is_empty(), "Exit gap too wide in level %d" % number)
		for step in range(7):
			var approach: Vector2 = exit_area.global_position + exit_area.inward * (120.0 - step * 20.0)
			exit_query.transform = Transform2D(0.0, approach + body_offset)
			assert(scene.get_world_2d().direct_space_state.intersect_shape(exit_query, 1).is_empty(), "Exit approach blocked in level %d at %s" % [number, approach])
		var kinds: Array[String] = []
		for item in scene.get_node("Escenario").get_children():
			if item.get_script() != preload("res://scripts/recogible.gd"):
				continue
			kinds.append(item.kind)
			var art := item.get_children().filter(func(node: Node) -> bool: return node is Sprite2D)
			assert(art.size() == 1 and art[0].texture != null, "Pickup without a sprite in level %d" % number)
			var point := PhysicsPointQueryParameters2D.new()
			point.position = item.global_position
			point.collision_mask = 18
			assert(scene.get_world_2d().direct_space_state.intersect_point(point, 1).is_empty(), "Pickup obstructed in level %d at %s" % [number, item.position])
		for kind in ["can", "pan", "butter", "clock"]:
			assert(kind in kinds, "Missing %s in level %d" % [kind, number])
		for zone in get_nodes_in_group("hide_zones"):
			assert(zone.get_children().all(func(node: Node) -> bool: return not node is Polygon2D))
		var player: CharacterBody2D = scene.get_node("Tocino")
		if number == 1:
			scene._close_tutorial()
		assert(player.collect_item("can"))
		assert(player.cans in [1, 2, 3])
		assert(player.collect_item("pan"))
		assert(player.pans in [1, 2, 3])
		player.health = 70
		assert(player.collect_item("butter"))
		assert(player.health == 95)
		var before: float = scene.remaining
		assert(player.collect_item("clock"))
		assert(scene.remaining >= before + 9.9)
		var first_enemy: CharacterBody2D = scene.enemies[0]
		first_enemy.take_hit(150, 2.6)
		assert(player.aim_hit_chance == (0.70 if number == 3 else 0.50))
		assert(first_enemy.max_health == [500, 1000, 2000][number - 1])
		assert(first_enemy.health == first_enemy.max_health - 150 and first_enemy.stun_time == 2.6)
		var pools_before: int = scene.get_node("Escenario").get_children().filter(func(node: Node) -> bool: return node.get_script() == preload("res://scripts/charco_aceite.gd")).size()
		first_enemy._throw_oil()
		var bottle := scene.get_children().filter(func(node: Node) -> bool: return node.get_script() == preload("res://scripts/botella_aceite.gd"))
		assert(bottle.size() == 1 and bottle[0].sprite.texture != null)
		await create_timer(0.75).timeout
		var pools_after: int = scene.get_node("Escenario").get_children().filter(func(node: Node) -> bool: return node.get_script() == preload("res://scripts/charco_aceite.gd")).size()
		assert(pools_after > pools_before)
		player._start_leap(true)
		assert(player.collision_mask == 2)
		await create_timer(0.6).timeout
		assert(player.collision_mask == 18)
		player._start_leap(false)
		assert(player.dodge_sound.playing)
		var before_damage: int = player.health
		player.take_damage(18)
		assert(player.health == before_damage)
		await create_timer(0.32).timeout
		var ammo_before: int = player.cans
		player._start_throw()
		assert(player.cans == ammo_before - 1)
		player._launch_can()
		assert(get_nodes_in_group("projectiles").size() > 0)
		scene._toggle_pause()
		assert(scene.paused and not player.controls_enabled)
		scene._toggle_pause()
		assert(not scene.paused and player.controls_enabled)
		await create_timer(0.45).timeout
		for enemy in scene.enemies:
			enemy.enabled = false
		player.action_state = ""
		for zone in get_nodes_in_group("hide_zones"):
			player.global_position = zone.global_position + Vector2(0, 90)
			first_enemy.global_position = zone.global_position + Vector2(30, 0)
			for step in range(3):
				await physics_frame
				await process_frame
			assert(player.hide_contacts == 0 and first_enemy._target_exposed(), "Table hides Tocino from outside in level %d" % number)
			Input.action_press("move_up")
			for step in range(20):
				await physics_frame
				await process_frame
			Input.action_release("move_up")
			assert(player.hide_contacts > 0 and player.global_position.distance_to(zone.global_position) < 35.0, "Tocino could not walk under the table in level %d" % number)
			_press_hide_key(true)
			await physics_frame
			await process_frame
			assert(player.is_hidden and not first_enemy._target_exposed(), "H did not hide Tocino in level %d" % number)
			_press_hide_key(false)
			await physics_frame
			await process_frame
			assert(not player.is_hidden, "Tocino stayed hidden after releasing H")
		if number == 2:
			assert(scene.fog_overlay != null)
		if number == 3:
			assert(scene.fog_image == null and player.match_sprite != null)
			assert(scene.fog_overlay.material.shader == preload("res://shaders/match_darkness.gdshader"))
			var old_light: Vector2 = scene.fog_overlay.material.get_shader_parameter("flame_position")
			player.global_position += Vector2(100, 0)
			await process_frame
			var new_light: Vector2 = scene.fog_overlay.material.get_shader_parameter("flame_position")
			assert(new_light.distance_to(old_light + Vector2(100, 0)) < 1.0, "Match light did not follow Tocino")
		player.global_position = exit_area.global_position
		for step in range(3):
			await physics_frame
			await process_frame
		assert(scene.finished and scene.won, "Exit did not trigger in level %d; overlaps: %s" % [number, exit_area.get_overlapping_bodies()])
		scene.queue_free()
		await process_frame
	var finale: Control = load("res://final.tscn").instantiate()
	root.add_child(finale)
	await process_frame
	assert(finale.get_node("Centro/Menu") != null)
	finale.queue_free()
	print("SMOKE OK")
	quit()


func _press_hide_key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_H
	event.physical_keycode = KEY_H
	event.pressed = pressed
	Input.parse_input_event(event)


func _check_throws() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	var player: CharacterBody2D = preload("res://tocino.tscn").instantiate()
	var enemy: CharacterBody2D = preload("res://enemigo.tscn").instantiate()
	enemy.enabled = false
	player.facing = "left"
	arena.add_child(player)
	arena.add_child(enemy)
	for weapon in ["can", "pan"]:
		enemy.position = Vector2(340, -90)
		var before: int = enemy.health
		player.attack_cooldown = 0.0
		player.selected_weapon = weapon
		player.collect_item(weapon)
		_seed_throw_outcome(true)
		player._start_throw()
		for step in range(65):
			await physics_frame
			enemy.position.y += 3.0
			await process_frame
			if enemy.health < before:
				break
		assert(enemy.health == before - 50, "Guided %s did not deal 50 damage" % weapon)
	var enemy_health: int = enemy.health
	enemy.position = Vector2(340, -90)
	player.facing = "right"
	_seed_throw_outcome(false)
	player._launch_can()
	for step in range(3):
		await physics_frame
		await process_frame
	var miss: Area2D = get_first_node_in_group("projectiles")
	assert(miss.target == null and absf(miss.direction.angle()) > 0.25, "A miss did not deflect the throw")
	# Even walking into the path of a failed roll can't turn it into a hit.
	enemy.global_position = miss.global_position + miss.direction * 75.0 - enemy.hitbox.position
	await _wait_for_throw()
	assert(enemy.health == enemy_health, "A failed roll damaged an enemy")
	var wall := StaticBody2D.new()
	wall.collision_layer = 2
	wall.position = Vector2(170, -75)
	var wall_collision := CollisionShape2D.new()
	var wall_shape := RectangleShape2D.new()
	wall_shape.size = Vector2(30, 240)
	wall_collision.shape = wall_shape
	wall.add_child(wall_collision)
	arena.add_child(wall)
	enemy.position = Vector2(340, -150)
	player.selected_weapon = "can"
	_seed_throw_outcome(true)
	player._launch_can()
	for step in range(3):
		await physics_frame
		await process_frame
	var projectile: Area2D = get_first_node_in_group("projectiles")
	assert(projectile.target == null and projectile.direction == Vector2.RIGHT, "Throw locked on through a wall")
	await _wait_for_throw()
	assert(enemy.health == enemy_health, "Throw damaged an enemy behind a wall")
	wall.queue_free()
	await process_frame
	enemy.global_position = player.global_position - enemy.hitbox.position
	_seed_throw_outcome(true, true)
	player._launch_can()
	await _wait_for_throw()
	assert(enemy.health == enemy_health - 100, "A critical throw did not deal 100 damage")
	enemy.position = Vector2(1050, -90)
	player.aim_hit_chance = 0.70
	_seed_throw_outcome(true, false, 0.70, 0.50)
	player._launch_can()
	for step in range(95):
		await physics_frame
		enemy.position.y += 6.0 if step < 32 else -6.0
		await process_frame
		if enemy.health < enemy_health - 100:
			break
	assert(enemy.health == enemy_health - 150, "The third-level roll did not guide a distant shot into a moving target")
	arena.queue_free()
	await process_frame


func _seed_throw_outcome(hit: bool, critical := false, hit_chance := 0.50, minimum_roll := 0.0) -> void:
	for random_seed in range(300):
		seed(random_seed)
		var accuracy_roll := randf()
		var critical_roll := randf()
		if accuracy_roll >= minimum_roll and (accuracy_roll < hit_chance) == hit and (not hit or (critical_roll < 0.10) == critical):
			seed(random_seed)
			return
	assert(false, "Could not seed the requested throw outcome")


func _wait_for_throw() -> void:
	for step in range(100):
		if get_first_node_in_group("projectiles") == null:
			return
		await physics_frame
		await process_frame
	assert(false, "Throw did not expire")
