extends SceneTree

var elapsed := 0.0


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 9.0:
		push_error("Cuache attack test timed out")
		quit(1)
	return false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	var player: CharacterBody2D = load("res://tocino.tscn").instantiate()
	player.position = Vector2(500, 500)
	player.controls_enabled = false
	arena.add_child(player)
	var cuache: CharacterBody2D = load("res://cuache_enemigo.tscn").instantiate()
	cuache.position = Vector2(880, 500)
	cuache.target = player
	arena.add_child(cuache)
	for step in range(60):
		await physics_frame
		if not get_nodes_in_group("projectiles").is_empty():
			break
	assert(not get_nodes_in_group("projectiles").is_empty(), "Cuache did not launch at range")
	var pan = get_first_node_in_group("projectiles")
	assert(pan.control.distance_to(pan.origin.lerp(pan.destination, 0.5)) >= 20.0, "Cuache's pan did not curve")
	assert(pan.sprite.texture == preload("res://assets/sprites/recogibles/cacerola.png"))
	var wall := StaticBody2D.new()
	wall.position = Vector2(670, 522)
	wall.collision_layer = 2
	var hitbox := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(14, 130)
	hitbox.shape = rectangle
	wall.add_child(hitbox)
	arena.add_child(wall)
	for step in range(65):
		await physics_frame
		if get_nodes_in_group("projectiles").is_empty():
			break
	assert(get_nodes_in_group("projectiles").is_empty() and player.health == 100, "Cuache's projectile went through a wall")
	wall.queue_free()
	await process_frame
	cuache.ranged_cooldown = 0.0
	for step in range(95):
		await physics_frame
		if player.health < 100:
			break
	assert(player.health == 88, "Cuache's ranged hit did not damage Tocino")

	player.health = 100
	player.invulnerability = 0.0
	cuache.global_position = Vector2(680, 500)
	cuache.ranged_cooldown = 0.0
	var began_throw := false
	for step in range(90):
		await physics_frame
		await process_frame
		if cuache.action_state == "ranged":
			began_throw = true
		if player.health < 100:
			break
	assert(began_throw and player.health == 88, "Cuache did not use his pan at close range")
	assert(cuache.global_position == Vector2(680, 500), "Cuache rushed instead of throwing")

	player.health = 100
	player.invulnerability = 0.0
	cuache.global_position = Vector2(880, 500)
	cuache.ranged_cooldown = 0.0
	for step in range(10):
		await physics_frame
		await process_frame
		if cuache.action_state == "ranged":
			break
	assert(cuache.action_state == "ranged")
	player.global_position.y += 180.0
	for step in range(90):
		await physics_frame
		await process_frame
	assert(player.health == 100, "Cuache's pan tracked Tocino after the warning")

	print("CUACHE ATTACK OK: curved pans at both ranges, wall collisions and sidestepping")
	arena.queue_free()
	quit()
