extends SceneTree

var elapsed := 0.0


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 14.0:
		push_error("Hazard verification timed out")
		quit(1)
	return false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fogata: Node2D = await _load_level(1)
	var campfire := fogata.get_node("Escenario/Fogata") as Node2D
	await _place_player(fogata.player, campfire.global_position + Vector2(0, 168))
	assert(fogata.player.health == 88, "Campfire heat did not damage Tocino")
	var shelter := fogata.get_node("Escenario/RefugioInicial") as Node2D
	await _place_player(fogata.player, shelter.global_position - Vector2(0, 170))
	var tlacua: CharacterBody2D = fogata.enemies[0]
	tlacua.global_position = fogata.player.global_position + Vector2(0, -70)
	tlacua.enabled = true
	fogata.player.health = 100
	fogata.player.invulnerability = 0.0
	for step in range(45):
		await physics_frame
		await process_frame
		if tlacua.action_state == "charge_recovery":
			break
	assert(fogata.player.health == 82, "Tlacua's charge did not damage Tocino")
	assert(tlacua.action_state == "charge_recovery" and tlacua.action_timer >= 0.45)
	var stopped: Vector2 = tlacua.global_position
	fogata.player.global_position += Vector2(200, 0)
	await create_timer(0.37).timeout
	assert(tlacua.global_position == stopped and tlacua.action_state == "charge_recovery", "Tlacua moved during charge recovery")
	await create_timer(0.27).timeout
	assert(tlacua.global_position.distance_to(stopped) > 20.0 and tlacua.pursuit_time > 0.0, "Tlacua did not resume pursuit")
	fogata.queue_free()
	await process_frame

	var bodegon: Node2D = await _load_level(2)
	var player: CharacterBody2D = bodegon.player
	var oil := bodegon.get_node("Escenario/Aceite_0")
	player.jump_time = 0.4
	await _place_player(player, oil.global_position)
	assert(player.oil_contacts > 0 and player.health == 100, "Airborne Tocino took damage from oil")
	player.jump_time = 0.0
	await create_timer(0.10).timeout
	assert(player.health == 88, "Oil did not damage Tocino after landing")

	var platform := bodegon.get_node("Escenario/PasarelaFragilBodegon")
	player.health = 100
	await _place_player(player, platform.global_position)
	player.invulnerability = 0.0
	assert(platform.elapsed >= 0.0 and player.health == 100, "Platform should begin safe")
	await create_timer(0.35).timeout
	bodegon._toggle_pause()
	var paused_elapsed: float = platform.elapsed
	await create_timer(0.25).timeout
	assert(platform.elapsed == paused_elapsed, "Platform timer ran while paused")
	bodegon._toggle_pause()
	player.controls_enabled = false
	await create_timer(platform.collapse_delay - paused_elapsed + 0.12).timeout
	assert(platform.elapsed >= platform.collapse_delay and player.health == 88, "Collapsed platform did not damage Tocino")
	await _place_player(player, platform.global_position + Vector2(-110, 0))
	await create_timer(platform.FALL_TIME + platform.REBUILD_TIME + 0.15).timeout
	assert(platform.elapsed < 0.0, "Platform did not recover after Tocino left")
	bodegon.queue_free()
	await process_frame

	var cocina: Node2D = await _load_level(3)
	var vent := cocina.get_node("Escenario/PasajeSubterraneo/RejillaEntrada")
	vent.phase = 1.15
	await _place_player(cocina.player, vent.global_position)
	assert(cocina.underground and cocina.player.health == 100, "Steam warning should be safe inside the passage")
	await create_timer(0.60).timeout
	assert(cocina.player.health == 84, "Active steam did not damage Tocino")
	await _check_torch_and_lightning(cocina)
	cocina.queue_free()
	await process_frame
	print("HAZARDS OK: campfire, charge recovery, oil, collapsing platform, steam, torch and lightning")
	quit()


func _check_torch_and_lightning(level: Node2D) -> void:
	var player: CharacterBody2D = level.player
	player.global_position = Vector2(4182, 9300)
	player.action_state = ""
	player.controls_enabled = true
	assert(player.collect_item("torch"))
	Input.action_press("drop_torch")
	await physics_frame
	await process_frame
	await physics_frame
	Input.action_release("drop_torch")
	assert(player.torches == 0 and level.torch_positions.size() == 1, "F did not place a torch")
	var material: ShaderMaterial = level.fog_overlay.material
	assert(material.get_shader_parameter("torch_count") == 1)
	var flame_position: Vector2 = level.torch_positions[0]
	player.global_position += Vector2(400, 0)
	await process_frame
	assert(level.torch_positions[0] == flame_position)

	level.time_until_lightning = 15.0
	level._update_lightning(14.95)
	assert(is_zero_approx(material.get_shader_parameter("lightning")))
	level._update_lightning(0.20)
	assert(material.get_shader_parameter("lightning") > 0.60 and level.thunder_pending)
	level._update_lightning(0.10)
	assert(not level.thunder_pending)
	level._update_lightning(0.405)
	assert(material.get_shader_parameter("lightning") > 0.30)
	level._update_lightning(0.62)
	assert(material.get_shader_parameter("lightning") > 0.35)
	level._update_lightning(0.30)
	assert(is_zero_approx(material.get_shader_parameter("lightning")))


func _load_level(number: int) -> Node2D:
	var level: Node2D = load("res://nivel_%d.tscn" % number).instantiate()
	level.get_node("Escenario/RefugioInicial").selected_index = 0
	root.add_child(level)
	if number == 1:
		level._close_tutorial()
	for enemy in level.enemies:
		enemy.enabled = false
	level.player.controls_enabled = false
	await physics_frame
	await process_frame
	return level


func _place_player(player: CharacterBody2D, at: Vector2) -> void:
	player.global_position = at - player.hitbox.position
	await create_timer(0.12, true, true).timeout
	await create_timer(0.04).timeout
