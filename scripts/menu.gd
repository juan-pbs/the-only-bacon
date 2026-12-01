extends Control


func _ready() -> void:
	get_node("/root/Musica").poner_tema(0)
	$Centro/Niveles/Nivel1.pressed.connect(_play_level_1)
	$Centro/Niveles/Nivel2.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://nivel_2.tscn"))
	$Centro/Niveles/Nivel3.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://nivel_3.tscn"))
	$Centro/Salir.pressed.connect(_quit)
	$Centro/Niveles/Nivel1.grab_focus()


func _play_level_1() -> void:
	get_tree().change_scene_to_file("res://nivel_1.tscn")


func _quit() -> void:
	get_tree().quit()
