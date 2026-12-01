extends Node2D

const ENEMY_REGENERATION_RATES := {2: 5.0, 3: 8.0}

const PICKUP_SCRIPT := preload("res://scripts/recogible.gd")
const OIL_SCRIPT := preload("res://scripts/charco_aceite.gd")
const HIDE_ZONE_SCRIPT := preload("res://scripts/zona_escondite.gd")
const ENEMY_ROUTES := preload("res://scripts/rutas_enemigos.gd")
const TUTORIAL := preload("res://assets/menu/tutorial.tscn")
const HUD_THEME := preload("res://assets/menu/tema_menu.tres")
const SHELTER_ATLAS := preload("res://assets/sprites/objetos-escenario.png")
const SHELTER_CRATE := Rect2(45, 80, 350, 370)
const SHELTER_FENCE := Rect2(1320, 520, 435, 350)

var remaining := 60.0
var finished := false
var won := false
var paused := false
var intro_visible := false
var enemies: Array[CharacterBody2D] = []
var notice_timer := 0.0

@onready var player: CharacterBody2D = $Tocino
@onready var timer_label: Label = $HUD/Barra/Fila/Tiempo
@onready var health_bar: ProgressBar = $HUD/Barra/Fila/VidaBarra
@onready var pause_panel: ColorRect = $HUD/PausaPanel
@onready var result: ColorRect = $HUD/Resultado

var inventory_label: Label
var notice_label: Label
var intro_panel: ColorRect


func _ready() -> void:
	$Salida.prepare()
	_prepare_enemies()
	player.aim_hit_chance = 0.70 if _level_number() == 3 else 0.50
	get_node("/root/Musica").poner_tema(_level_number())
	player.health_changed.connect(_update_health)
	player.inventory_changed.connect(_update_inventory)
	player.time_bonus_requested.connect(_add_time)
	player.item_notice.connect(_show_notice)
	player.defeated.connect(func() -> void: _finish(false, "¡Te atraparon!"))
	$Salida.body_entered.connect(_on_exit_entered)
	$HUD/Barra/Fila/Pausa.pressed.connect(_toggle_pause)
	$HUD/PausaPanel/Caja/Reanudar.pressed.connect(_toggle_pause)
	$HUD/PausaPanel/Caja/Reiniciar.pressed.connect(_restart)
	$HUD/PausaPanel/Caja/Volver.pressed.connect(_go_to_menu)
	$HUD/Resultado/Caja/Volver.pressed.connect(_go_to_menu)
	_result_button().pressed.connect(_result_action)
	$Tocino/Camera2D.make_current()
	$Tocino/Camera2D.reset_smoothing()
	_create_hud_additions()
	_update_health(player.health)
	_update_inventory()
	_update_timer()
	if _level_number() == 1:
		_show_tutorial()
	elif _level_number() == 2:
		_show_notice("Cuache: ¡Ahora sí estamos los dos!")
	else:
		_show_notice("Tlacua: Esta vez no se nos escapa.")


func _prepare_enemies() -> void:
	var shelter := $Escenario/RefugioInicial
	var routes: RefCounted
	var map_size := Vector2($Pisos.columns, $Pisos.rows) * 102.0
	for child in get_children():
		if child is not CharacterBody2D or child == player:
			continue
		var enemy := child as CharacterBody2D
		if routes == null:
			routes = ENEMY_ROUTES.new(self, map_size, enemy.hitbox.position)
		enemy.target = player
		enemy.configure_level(_level_number())
		enemy.defeated_in_combat.connect(_check_enemy_victory)
		enemy.regeneration_rate = ENEMY_REGENERATION_RATES.get(_level_number(), 0.0)
		enemy.routes = routes
		var patrol_offset: Vector2
		if enemy.kind == "cuache":
			enemy.guard_post = $Salida.global_position
			enemy.global_position = enemy.guard_post + $Salida.inward * 125.0
			patrol_offset = $Salida.inward * 60.0
		else:
			var distance := enemy.position.distance_to(shelter.candidates[0])
			enemy.global_position = shelter.global_position + shelter.entry_direction * distance
			patrol_offset = -shelter.entry_direction * 50.0
		var route: Array[Vector2] = [enemy.position, enemy.position + patrol_offset]
		enemy.patrol_points = route
		enemies.append(enemy)


func _process(delta: float) -> void:
	if paused or intro_visible or finished:
		return
	if notice_timer > 0.0:
		notice_timer -= delta
		if notice_timer <= 0.0:
			notice_label.hide()
	remaining = maxf(0.0, remaining - delta)
	_update_timer()
	if remaining <= 0.0:
		_finish(false, "Se acabó el tiempo")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if intro_visible:
			_close_tutorial()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()


func _level_number() -> int:
	return 1


func _create_hud_additions() -> void:
	var info := PanelContainer.new()
	info.name = "Inventario"
	info.theme = HUD_THEME
	info.theme_type_variation = &"HUDChip"
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.position = Vector2(16, 84)
	info.minimum_size_changed.connect(info.reset_size)
	$HUD.add_child(info)
	$HUD.move_child(info, 1)
	var fields := VBoxContainer.new()
	fields.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fields.add_theme_constant_override("separation", 3)
	info.add_child(fields)
	inventory_label = Label.new()
	inventory_label.theme_type_variation = &"HUDDetail"
	fields.add_child(inventory_label)
	notice_label = Label.new()
	notice_label.theme_type_variation = &"HUDNotice"
	notice_label.hide()
	fields.add_child(notice_label)

	var goal := PanelContainer.new()
	goal.name = "Objetivo"
	goal.theme = HUD_THEME
	goal.theme_type_variation = &"HUDChip"
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(goal)
	$HUD.move_child(goal, 2)
	goal.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	goal.offset_left = 16.0
	goal.offset_right = 400.0
	goal.offset_top = -52.0
	goal.offset_bottom = -16.0
	var objective := Label.new()
	objective.theme_type_variation = &"HUDDetail"
	objective.text = "Escapa por la salida o vence a los enemigos"
	goal.add_child(objective)


func _update_inventory() -> void:
	var selected := "Lata" if player.selected_weapon == "can" else "Cacerola"
	inventory_label.text = "Latas %d   ·   Cacerolas %d   ·   %s (Q)" % [player.cans, player.pans, selected]
	if _level_number() == 3:
		inventory_label.text += "   Antorchas: %d (F)" % player.torches


func _update_health(value: int) -> void:
	health_bar.value = value


func _update_timer() -> void:
	timer_label.text = "Tiempo: %d" % ceili(remaining)


func _add_time(seconds: float) -> void:
	remaining += seconds
	_update_timer()


func _show_notice(message: String) -> void:
	notice_label.text = message
	notice_label.show()
	notice_timer = 2.5


func spawn_pickup(kind: String, at: Vector2) -> void:
	var item: Area2D = PICKUP_SCRIPT.new()
	item.kind = kind
	item.position = at
	$Escenario.add_child(item)


func spawn_oil(at: Vector2, duration: float = 3.0) -> void:
	var pool: Area2D = OIL_SCRIPT.new()
	pool.position = at
	pool.lifetime = duration
	$Escenario.add_child(pool)


func spawn_hide_zone(at: Vector2, radius: float = 95.0) -> void:
	var zone: Area2D = HIDE_ZONE_SCRIPT.new()
	zone.name = "Escondite"
	zone.position = at
	zone.collision_layer = 0
	zone.collision_mask = 1
	var shape := CollisionShape2D.new()
	shape.name = "Colision"
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	zone.add_child(shape)
	$Escenario.add_child(zone)


func spawn_start_shelter() -> void:
	var shelter := Area2D.new()
	shelter.name = "RefugioInicial"
	shelter.position = player.position
	shelter.collision_layer = 0
	shelter.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 145.0
	shape.shape = circle
	shelter.add_child(shape)
	var fence := Sprite2D.new()
	fence.texture = _shelter_region(SHELTER_FENCE)
	fence.scale = Vector2(0.48, 0.25)
	fence.position = Vector2(0, 75)
	shelter.add_child(fence)
	for side in [-1, 1]:
		var crate := Sprite2D.new()
		crate.texture = _shelter_region(SHELTER_CRATE)
		crate.scale = Vector2.ONE * 0.30
		crate.position = Vector2(side * 100, 23)
		crate.z_index = 2
		shelter.add_child(crate)
	var label := Label.new()
	label.text = "REFUGIO"
	label.position = Vector2(-66, -101)
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.62))
	label.add_theme_color_override("font_outline_color", Color(0.15, 0.09, 0.04))
	label.add_theme_constant_override("outline_size", 4)
	shelter.add_child(label)
	shelter.body_exited.connect(func(body: Node2D) -> void:
		if body == player:
			player.spawn_sheltered = false
			player.is_hidden = false
	)
	$Escenario.add_child(shelter)
	player.spawn_sheltered = true
	player.is_hidden = true


func _shelter_region(region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = SHELTER_ATLAS
	texture.region = region
	return texture


func _set_action_enabled(value: bool) -> void:
	player.controls_enabled = value
	player.set_process(value)
	for enemy in enemies:
		enemy.enabled = value
		enemy.set_process(value)
	for projectile in get_tree().get_nodes_in_group("projectiles"):
		projectile.set_physics_process(value)
	for timed_node in get_tree().get_nodes_in_group("timed_world"):
		timed_node.set_process(value)


func _toggle_pause() -> void:
	if finished or intro_visible:
		return
	paused = not paused
	_set_action_enabled(not paused)
	pause_panel.visible = paused
	if paused:
		$HUD/PausaPanel/Caja/Reanudar.grab_focus()
	else:
		$HUD/Barra/Fila/Pausa.grab_focus()


func _on_exit_entered(body: Node2D) -> void:
	if body == player and not finished and player.health > 0:
		var message := "¡Tocino escapó!"
		if _level_number() == 2:
			message = "¡Saliste del Bodegón!"
		elif _level_number() == 3:
			message = "¡Escapaste de la Cocina!"
		_finish(true, message)


func _check_enemy_victory() -> void:
	if player.health > 0 and enemies.all(func(enemy: CharacterBody2D) -> bool: return enemy.defeated):
		_finish(true, "¡Enemigos vencidos!" if enemies.size() > 1 else "¡Tlacua vencido!")


func _finish(success: bool, message: String) -> void:
	if finished:
		return
	finished = true
	won = success
	get_node("/root/Musica").reproducir_resultado(success)
	_set_action_enabled(false)
	$HUD/Resultado/Caja/Mensaje.text = message
	_result_button().text = "Siguiente nivel" if success and _level_number() < 3 else ("Ver final" if success else "Reintentar")
	result.show()
	_result_button().grab_focus()


func _result_button() -> Button:
	return $HUD/Resultado/Caja/Reintentar if _level_number() == 1 else $HUD/Resultado/Caja/Accion


func _result_action() -> void:
	if won:
		if _level_number() == 3:
			get_tree().change_scene_to_file("res://final.tscn")
		else:
			get_tree().change_scene_to_file("res://nivel_%d.tscn" % (_level_number() + 1))
	else:
		_restart()


func _restart() -> void:
	get_tree().reload_current_scene()


func _go_to_menu() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")


func _show_tutorial() -> void:
	intro_visible = true
	_set_action_enabled(false)
	intro_panel = TUTORIAL.instantiate()
	$HUD.add_child(intro_panel)
	var start: Button = intro_panel.get_node("Caja/Empezar")
	start.pressed.connect(_close_tutorial)
	start.grab_focus()


func _close_tutorial() -> void:
	intro_visible = false
	intro_panel.queue_free()
	_set_action_enabled(true)
	_show_notice("Tlacua: ¡Corre, corre! A ver cuánto aguantas.")
	$HUD/Barra/Fila/Pausa.grab_focus()
