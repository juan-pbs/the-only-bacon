extends Area2D

static var previous_by_level: Dictionary[String, int] = {}

@export var candidates: PackedVector2Array
@export var candidate_angles: PackedFloat32Array

var selected_index := -1
var entry_direction := Vector2.UP


func _ready() -> void:
	var level := get_parent().get_parent()
	if selected_index < 0:
		var choices := range(candidates.size())
		choices.erase(previous_by_level.get(level.scene_file_path, -1))
		selected_index = choices.pick_random()
		previous_by_level[level.scene_file_path] = selected_index

	position = candidates[selected_index]
	if selected_index < candidate_angles.size():
		rotation_degrees = candidate_angles[selected_index]
		$Etiqueta.rotation = -rotation
	entry_direction = Vector2.UP.rotated(rotation).round()

	body_exited.connect(_exited)
	var player := level.get_node("Tocino")
	player.global_position = global_position
	player.spawn_sheltered = true
	player.is_hidden = true


func _exited(body: Node2D) -> void:
	if body == get_node("../../Tocino"):
		body.spawn_sheltered = false
		body.is_hidden = false
