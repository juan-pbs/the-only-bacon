extends SceneTree

const STEP := 40.0
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var elapsed := 0.0


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 60.0:
		push_error("Route check timed out")
		quit(1)
	return false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for number in [1, 2, 3]:
		var scene_file: PackedScene = load("res://nivel_%d.tscn" % number)
		var first_scene := scene_file.instantiate()
		var exits: int = first_scene.get_node("Salida").candidates.size()
		var starts: int = first_scene.get_node("Escenario/RefugioInicial").candidates.size()
		for spawn_index in range(starts):
			for exit_index in range(exits):
				var scene: Node2D = first_scene if spawn_index == 0 and exit_index == 0 else scene_file.instantiate()
				var exit: Area2D = scene.get_node("Salida")
				var shelter: Area2D = scene.get_node("Escenario/RefugioInicial")
				exit.selected_index = exit_index
				shelter.selected_index = spawn_index
				root.add_child(scene)
				await physics_frame
				await process_frame
				assert(scene.player.global_position == shelter.global_position and scene.player.spawn_sheltered)
				assert(not scene.player.test_move(scene.player.global_transform, shelter.entry_direction * 150.0), "Blocked shelter entrance in level %d at %s" % [number, shelter.position])
				assert(_check_routes(scene, number, exit))
				scene.queue_free()
				await process_frame
		print("Level %d: %d starts × %d exits verified" % [number, starts, exits])
		var previous_exit := -1
		var previous_exit_position := Vector2.INF
		var previous_spawn := -1
		for attempt in range(3):
			var scene: Node2D = scene_file.instantiate()
			root.add_child(scene)
			var exit: Area2D = scene.get_node("Salida")
			var shelter: Area2D = scene.get_node("Escenario/RefugioInicial")
			assert(exit.selected_index != previous_exit, "Same exit opened on consecutive attempts")
			assert(exit.global_position != previous_exit_position, "The exit stayed in the same location")
			assert(shelter.selected_index != previous_spawn, "Same start on consecutive attempts")
			previous_exit = exit.selected_index
			previous_exit_position = exit.global_position
			previous_spawn = shelter.selected_index
			scene.queue_free()
			await process_frame
	quit()


func _check_routes(scene: Node2D, number: int, exit: Area2D) -> bool:
	var routes := _find_routes(scene)
	assert(routes.has("exit"), "No route to %s in level %d" % [exit.position, number])
	for item in scene.get_node("Escenario").get_children():
		if item.get_script() == preload("res://scripts/recogible.gd"):
			assert(routes.has(item.get_instance_id()), "No route to %s at %s in level %d" % [item.kind, item.position, number])
	for zone in get_nodes_in_group("hide_zones"):
		var cover: Sprite2D = zone.get_parent().get_node("Sprite2D")
		assert(cover.texture.resource_path.ends_with("::atlas_table") and zone.position.y > 0.0)
		assert(routes.has(zone.get_instance_id()), "No route to hiding zone at %s in level %d" % [zone.global_position, number])
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = scene.player.hitbox.shape
	query.collision_mask = 18
	var space := scene.get_world_2d().direct_space_state
	for index in range(exit.candidates.size()):
		var candidate: Vector2 = exit.candidates[index]
		query.transform = Transform2D(0, candidate + scene.player.hitbox.position)
		var blocked := not space.intersect_shape(query, 1).is_empty()
		assert(blocked == (index != exit.selected_index), "Wrong opening at %s in level %d" % [candidate, number])
	for depth in range(0, 131, 10):
		query.transform = Transform2D(0, exit.global_position + exit.inward * depth + scene.player.hitbox.position)
		assert(space.intersect_shape(query, 1).is_empty(), "Blocked corridor at %s in level %d" % [exit.position, number])
	for enemy in scene.enemies:
		query.shape = enemy.hitbox.shape
		for point in enemy.patrol_points:
			query.transform = Transform2D(0, point + enemy.hitbox.position)
			assert(space.intersect_shape(query, 1).is_empty(), "Blocked patrol in level %d at %s" % [number, point])
	return true


func _find_routes(scene: Node2D) -> Dictionary:
	# Keep the grid inside the shelter entrance when sampling a rotated start.
	var start: Vector2 = scene.player.global_position + Vector2(0, -8)
	var exit: Area2D = scene.get_node("Salida")
	var goals := {"exit": exit.global_position + exit.inward * 125.0}
	for item in scene.get_node("Escenario").get_children():
		if item.get_script() == preload("res://scripts/recogible.gd"):
			goals[item.get_instance_id()] = item.global_position
	for zone in get_nodes_in_group("hide_zones"):
		goals[zone.get_instance_id()] = zone.global_position
	var routes := {}
	var width: float = scene.get_node("Pisos").columns * 102.0
	var height: float = scene.get_node("Pisos").rows * 102.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = scene.player.get_node("CollisionShape2D").shape
	query.collision_mask = 18
	query.exclude = [scene.player.get_rid()]
	var frontier: Array[Vector2i] = [Vector2i.ZERO]
	var visited := {Vector2i.ZERO: true}
	var distance := {Vector2i.ZERO: 0}
	var index := 0
	while index < frontier.size():
		var cell: Vector2i = frontier[index]
		index += 1
		var position := start + Vector2(cell) * STEP
		for key in goals:
			if routes.has(key):
				continue
			if position.distance_to(goals[key]) <= 43.0:
				routes[key] = distance[cell]
		if routes.size() == goals.size():
			return routes
		for direction in DIRECTIONS:
			var next: Vector2i = cell + direction
			if visited.has(next):
				continue
			var candidate := start + Vector2(next) * STEP
			if candidate.x < 0.0 or candidate.y < 0.0 or candidate.x > width or candidate.y > height:
				continue
			query.transform = Transform2D(0.0, candidate + scene.player.get_node("CollisionShape2D").position)
			if not scene.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
				continue
			visited[next] = true
			distance[next] = distance[cell] + 1
			frontier.append(next)
	return routes
