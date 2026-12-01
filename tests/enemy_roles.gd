extends SceneTree

var elapsed := 0.0


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 20.0:
		push_error("Enemy roles test timed out")
		quit(1)
	return false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _check_safe_positions()
	await _check_wall_detour()
	await _check_charge_ranges()
	for number in [1, 2, 3]:
		var scene: Node2D = load("res://nivel_%d.tscn" % number).instantiate()
		root.add_child(scene)
		if number == 1:
			scene._close_tutorial()
		var player: CharacterBody2D = scene.player
		player.controls_enabled = false
		var spawn: Vector2 = player.global_position
		var shelter: Area2D = scene.get_node("Escenario/RefugioInicial")
		for prop_name in ["Cerca", "CajaIzquierda", "CajaDerecha"]:
			var prop: StaticBody2D = shelter.get_node(prop_name)
			assert(prop.get_node("Sprite2D").texture != null)
		assert(player.spawn_sheltered and player.is_hidden)
		var tlacua: CharacterBody2D = scene.enemies[0]
		assert(tlacua.kind == "tlacua" and tlacua.global_position.distance_to(spawn) < 400.0)
		assert(is_equal_approx(tlacua._base_scale(), 1.2) and tlacua.hitbox.shape.radius == 24.0)
		var cuache: CharacterBody2D
		if number > 1:
			cuache = scene.enemies[1]
			assert(cuache.kind == "cuache")
			assert(is_equal_approx(cuache._base_scale(), 1.14) and cuache.hitbox.shape.radius == 24.0)
			assert(cuache.guard_post == scene.get_node("Salida").global_position)
			assert(cuache.global_position.distance_to(cuache.guard_post) < 200.0)
			assert(cuache.max_health == [500, 1000, 2000][number - 1])
			assert(cuache.guard_radius == (690.0 if number == 2 else 940.0))
		for step in range(65):
			await physics_frame
			await process_frame
		var entrance: Vector2 = shelter.entry_direction
		var side := entrance.orthogonal()
		for direction in [side, -side, -entrance]:
			assert(player.test_move(player.global_transform, direction * 130.0), "Shelter prop did not block walking in level %d" % number)
		assert(not player.test_move(player.global_transform, entrance * 150.0), "Shelter entrance was blocked in level %d" % number)
		assert(player.health == 100, "Tocino was attacked at spawn in level %d" % number)
		assert(not tlacua._can_see_target())
		if cuache != null:
			assert(cuache.global_position.distance_to(cuache.guard_post) <= cuache.guard_radius)
		player.global_position = spawn + entrance * 185.0
		for step in range(3):
			await physics_frame
			await process_frame
		assert(not player.spawn_sheltered, "Shelter did not release Tocino in level %d" % number)
		var distance_before: float = tlacua.global_position.distance_to(player.global_position)
		for step in range(38):
			await physics_frame
			await process_frame
		var distance_after: float = tlacua.global_position.distance_to(player.global_position)
		assert(tlacua.pursuit_time > 0.0, "Tlacua did not pursue Tocino in level %d" % number)
		assert(distance_after < distance_before or tlacua.action_state.begins_with("charge"), "Tlacua did not approach or charge in level %d" % number)
		if cuache != null:
			player.health = 100
			player.invulnerability = 0.0
			var inward: Vector2 = scene.get_node("Salida").inward
			player.global_position = cuache.global_position + inward * 160.0
			for step in range(70):
				await physics_frame
				await process_frame
			assert(player.health < 100, "Cuache did not defend the exit in level %d" % number)
			assert(cuache.global_position.distance_to(cuache.guard_post) <= cuache.guard_radius)
		for index in range(scene.enemies.size()):
			_check_regeneration(scene.enemies[index], [0, 5, 8][number - 1])
			assert(scene.finished == (index == scene.enemies.size() - 1))
		assert(scene.won, "Defeating all enemies did not win the level")
		print("Level %d: spawn safe; Tlacua pursued%s" % [number, "; Cuache defended exit" if cuache != null else ""])
		scene.queue_free()
		await process_frame
	print("ENEMY ROLES OK")
	quit()


func _check_regeneration(enemy: CharacterBody2D, expected: int) -> void:
	var damaged_health: int = enemy.max_health - 100
	enemy.take_hit(100)
	enemy._regenerate_health(4.0)
	assert(enemy.health == damaged_health)
	enemy.enabled = false
	enemy._process(1.0)
	assert(enemy.health == damaged_health, "An inactive enemy regenerated")
	enemy.enabled = true
	enemy._regenerate_health(1.0)
	assert(enemy.health == damaged_health + expected)
	assert(enemy.get_node("VidaBarra").value == enemy.health)
	enemy.take_hit(enemy.max_health)
	enemy._regenerate_health(30.0)
	assert(enemy.defeated and enemy.health == 0, "Regeneration revived a defeated enemy")


func _check_wall_detour() -> void:
	var level: Node2D = preload("res://nivel_2.tscn").instantiate()
	level.get_node("Escenario/RefugioInicial").selected_index = 0
	root.add_child(level)
	var wall := level.get_node("Limites/TabiqueDelCarrilSur") as StaticBody2D
	var player: CharacterBody2D = level.player
	var tlacua: CharacterBody2D = level.enemies[0]
	tlacua.global_position = wall.global_position + Vector2(-220, -200)
	player.global_position = wall.global_position + Vector2(440, -200)
	player.controls_enabled = false
	await physics_frame
	await process_frame
	assert(not tlacua._can_see_target(), "Vision passed through the warehouse wall")
	tlacua.pursuit_time = 5.0
	tlacua.last_seen_position = player.global_position
	tlacua.oil_cooldown = 8.0
	tlacua.attack_cooldown = 8.0
	for step in range(160):
		await physics_frame
		await process_frame
		if tlacua.global_position.x > wall.global_position.x + 100.0:
			break
	assert(tlacua.global_position.x > wall.global_position.x + 100.0, "Tlacua got stuck behind an interior wall")
	level.queue_free()
	await process_frame


func _check_charge_ranges() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	var player: CharacterBody2D = preload("res://tocino.tscn").instantiate()
	player.controls_enabled = false
	player.position = Vector2(900, 100)
	arena.add_child(player)
	var tlacua: CharacterBody2D = preload("res://enemigo.tscn").instantiate()
	tlacua.position = Vector2(100, 100)
	tlacua.target = player
	arena.add_child(tlacua)
	for step in range(4):
		await physics_frame
		await process_frame
		if tlacua.action_state == "charge_windup":
			break
	assert(tlacua.action_state == "charge_windup" and tlacua.charge_remaining == 1160.0)
	player.position.y += 500.0
	var first_charge_frame := -1
	for step in range(135):
		await physics_frame
		await process_frame
		if tlacua.action_state == "charge" and first_charge_frame < 0:
			first_charge_frame = Engine.get_physics_frames()
		if tlacua.action_state == "charge_recovery":
			break
	assert(absf(tlacua.position.x - 1260.0) < 1.0 and player.health == 100)
	var duration := float(Engine.get_physics_frames() - first_charge_frame) / Engine.physics_ticks_per_second
	assert(first_charge_frame >= 0 and absf(duration - 1.5) < 0.05, "The charge did not last 1.5 seconds")

	tlacua.position = Vector2(100, 100)
	tlacua.action_state = ""
	tlacua.attack_cooldown = 0.0
	player.position = Vector2(1600, 100)
	for step in range(4):
		await physics_frame
		await process_frame
		if tlacua.action_state == "charge_windup":
			break
	assert(tlacua.action_state == "charge_windup" and tlacua.charge_remaining == 1740.0)
	for step in range(135):
		await physics_frame
		await process_frame
		if tlacua.action_state == "charge_recovery":
			break
	assert(player.health == 82 and absf(tlacua.position.distance_to(player.position) - 176.0) < 1.0)
	arena.queue_free()
	await process_frame


func _check_safe_positions() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	var player: CharacterBody2D = preload("res://tocino.tscn").instantiate()
	player.position = Vector2(500, 500)
	player.controls_enabled = false
	arena.add_child(player)
	var tlacua: CharacterBody2D = preload("res://enemigo.tscn").instantiate()
	tlacua.position = player.position + Vector2(0, 45)
	tlacua.target = player
	arena.add_child(tlacua)
	var cuache: CharacterBody2D = preload("res://cuache_enemigo.tscn").instantiate()
	cuache.position = player.position + Vector2(55, 0)
	cuache.target = player
	arena.add_child(cuache)

	tlacua.pursuit_time = 5.0
	tlacua._start_charge()
	cuache._start_ranged_attack()
	assert(tlacua.action_state == "charge_windup" and cuache.action_state == "ranged")
	player.is_hidden = true
	player.take_damage(18)
	for step in range(85):
		await physics_frame
		await process_frame
	assert(player.health == 100, "Hidden Tocino took damage")
	assert(tlacua.pursuit_time == 0.0)
	assert(tlacua.global_position.distance_to(player.global_position) >= 250.0)
	assert(cuache.global_position.distance_to(player.global_position) >= 250.0)
	assert(cuache.action_state == "")
	tlacua._search_hidden_target(5.0)
	assert(not player.is_hidden and player.hide_recovery == 3.0 and tlacua.pursuit_time > 0.0)
	player.is_hidden = true

	tlacua._start_oil_throw()
	cuache._start_ranged_attack()
	await physics_frame
	await process_frame
	assert(tlacua.action_state == "" and not tlacua.pending_oil)
	assert(cuache.action_state == "")
	assert(arena.get_child_count() == 3)

	var platform := StaticBody2D.new()
	platform.position = Vector2(650, 500)
	platform.collision_layer = 16
	var platform_shape := CollisionShape2D.new()
	var footprint := RectangleShape2D.new()
	footprint.size = Vector2(145, 155)
	platform_shape.shape = footprint
	platform.add_child(platform_shape)
	arena.add_child(platform)
	player.global_position = Vector2(550, 500)
	player.controls_enabled = true
	player.is_hidden = false
	player.facing = "right"
	tlacua.enabled = false
	cuache.enabled = false
	await physics_frame
	await process_frame
	assert(player.test_move(player.global_transform, Vector2(110, 0)), "Walking must stop at the obstacle")
	player._start_leap(true)
	for step in range(38):
		await physics_frame
		await process_frame
	assert(player.is_on_obstacle and player.jump_time == 0.0, "Jump did not land on the obstacle")
	assert(player.collision_mask == 2 and player.sprite.position.y < -20.0)
	assert(not tlacua._target_exposed() and not cuache._target_exposed(), "Enemies can target Tocino on the obstacle")
	player.take_damage(18)
	assert(player.health == 100, "Tocino took damage on the obstacle")
	Input.action_press("move_right")
	for step in range(30):
		await physics_frame
		await process_frame
	Input.action_release("move_right")
	assert(not player.is_on_obstacle and player.collision_mask == 18, "Walking off must restore floor collisions")
	assert(tlacua._target_exposed() and cuache._target_exposed())
	player.take_damage(18)
	assert(player.health == 82, "Tocino was still protected after leaving the obstacle")
	arena.queue_free()
	await process_frame
