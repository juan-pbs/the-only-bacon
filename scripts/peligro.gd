@tool
extends Area2D

@export var damage := 12


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return
	add_to_group("timed_world")


func _process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position)
