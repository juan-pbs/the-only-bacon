extends "res://scripts/nivel_base.gd"

const EXPLORATION_FOG := preload("res://shaders/exploration_fog.gdshader")
const MATCH_DARKNESS := preload("res://shaders/match_darkness.gdshader")
const TORCH_TEXTURE := preload("res://assets/sprites/recogibles/antorcha.svg")
const THUNDER := preload("res://assets/audio/trueno_cocina.wav")
const FOG_PIXEL_SIZE := 16.0
const FOG_REVEAL_RADIUS := 310.0
const MATCH_LIGHT_RADIUS := 145.0
const UNDERGROUND_MATCH_LIGHT_RADIUS := 110.0
const LEVEL_TIMES := {2: 120.0, 3: 240.0}
const MAX_PLACED_TORCHES := 12
const LIGHTNING_INTERVAL := 15.0
const LIGHTNING_DURATION := 1.5
const THUNDER_DELAY := 0.18

@export_range(2, 3) var level_number := 2

var fog_overlay: ColorRect
var fog_image: Image
var fog_texture: ImageTexture
var last_reveal_position := Vector2.INF
var underground := false
var torch_positions := PackedVector2Array()
var time_until_lightning := LIGHTNING_INTERVAL
var lightning_time := -1.0
var thunder_pending := false

func _ready() -> void:
	var width: float = $Pisos.columns * 102.0
	var height: float = $Pisos.rows * 102.0
	remaining = LEVEL_TIMES[level_number]
	$HUD/Barra/Fila/Titulo.text = "NIVEL 2 · EL BODEGÓN DE HUEVOS" if level_number == 2 else "NIVEL 3 · LA COCINA DEL DESAYUNO"
	if level_number == 2:
		_setup_exploration_fog(Vector2(width, height))
	else:
		_setup_match_darkness(Vector2(width, height))
	super._ready()
	if level_number == 3:
		_show_notice("Recoge antorchas y pulsa F para iluminar el camino")


func _level_number() -> int:
	return level_number


func _process(delta: float) -> void:
	if fog_overlay != null and not paused and not finished:
		if level_number == 2:
			_update_exploration_fog()
		else:
			fog_overlay.material.set_shader_parameter("flame_position", player.match_light_position())
			_update_underground_light()
			_update_lightning(delta)
	super._process(delta)


func _setup_exploration_fog(world_size: Vector2) -> void:
	fog_image = Image.create(ceili(world_size.x / FOG_PIXEL_SIZE), ceili(world_size.y / FOG_PIXEL_SIZE), false, Image.FORMAT_R8)
	fog_image.fill(Color.BLACK)
	fog_texture = ImageTexture.create_from_image(fog_image)
	fog_overlay = ColorRect.new()
	fog_overlay.name = "OscuridadExplorable"
	fog_overlay.size = world_size
	fog_overlay.z_index = 100
	fog_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = EXPLORATION_FOG
	material.set_shader_parameter("explored_map", fog_texture)
	material.set_shader_parameter("world_size", world_size)
	fog_overlay.material = material
	add_child(fog_overlay)
	_update_exploration_fog()


func _setup_match_darkness(world_size: Vector2) -> void:
	player.equip_match()
	fog_overlay = ColorRect.new()
	fog_overlay.name = "OscuridadDelCerillo"
	fog_overlay.size = world_size
	fog_overlay.z_index = 100
	fog_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = MATCH_DARKNESS
	material.set_shader_parameter("world_size", world_size)
	material.set_shader_parameter("flame_position", player.match_light_position())
	material.set_shader_parameter("light_radius", MATCH_LIGHT_RADIUS)
	material.set_shader_parameter("lightning", 0.0)
	fog_overlay.material = material
	add_child(fog_overlay)


func _update_underground_light() -> void:
	var passage := $Escenario/PasajeSubterraneo
	var inside: bool = passage.FLOOR.has_point(passage.to_local(player.global_position))
	if inside == underground:
		return
	underground = inside
	fog_overlay.material.set_shader_parameter("light_radius", UNDERGROUND_MATCH_LIGHT_RADIUS if inside else MATCH_LIGHT_RADIUS)
	if inside:
		_show_notice("Drenaje: esquiva el vapor y cruza antes de que cedan las tablas")


func place_torch(at: Vector2) -> bool:
	if level_number != 3 or paused or finished or torch_positions.size() >= MAX_PLACED_TORCHES:
		return false
	var flame := at + Vector2(0.0, -30.0)
	for existing in torch_positions:
		if existing.distance_squared_to(flame) < 1024.0:
			_show_notice("Ya hay una antorcha en este punto")
			return false
	torch_positions.append(flame)
	var torch := Sprite2D.new()
	torch.texture = TORCH_TEXTURE
	torch.z_index = 12
	torch.scale = Vector2.ONE * 0.39
	torch.position = $Escenario.to_local(at + Vector2(0.0, -21.0))
	$Escenario.add_child(torch)
	var positions := torch_positions.duplicate()
	positions.resize(MAX_PLACED_TORCHES)
	fog_overlay.material.set_shader_parameter("torch_positions", positions)
	fog_overlay.material.set_shader_parameter("torch_count", torch_positions.size())
	return true


func _update_lightning(delta: float) -> void:
	time_until_lightning -= delta
	if time_until_lightning <= 0.0:
		lightning_time = fposmod(-time_until_lightning, LIGHTNING_INTERVAL)
		time_until_lightning = LIGHTNING_INTERVAL - lightning_time
		thunder_pending = true
	elif lightning_time >= 0.0:
		lightning_time += delta
	if lightning_time < 0.0:
		return
	if thunder_pending and lightning_time >= THUNDER_DELAY:
		thunder_pending = false
		get_node("/root/Musica").reproducir_efecto(THUNDER)
	var first := _lightning_pulse(0.0, 0.30)
	var second := _lightning_pulse(0.52, 0.27)
	var third := _lightning_pulse(1.05, 0.45)
	fog_overlay.material.set_shader_parameter("lightning", first * 0.67 + second * 0.50 + third * 0.42)
	if lightning_time >= LIGHTNING_DURATION:
		lightning_time = -1.0
		fog_overlay.material.set_shader_parameter("lightning", 0.0)


func _lightning_pulse(start: float, duration: float) -> float:
	var pulse := sin(PI * clampf((lightning_time - start) / duration, 0.0, 1.0))
	return pulse * pulse


func _update_exploration_fog() -> void:
	fog_overlay.material.set_shader_parameter("explorer_position", player.global_position)
	if player.global_position.distance_to(last_reveal_position) < FOG_PIXEL_SIZE:
		return
	last_reveal_position = player.global_position
	var first_x := maxi(0, floori((player.global_position.x - FOG_REVEAL_RADIUS) / FOG_PIXEL_SIZE))
	var last_x := mini(fog_image.get_width() - 1, ceili((player.global_position.x + FOG_REVEAL_RADIUS) / FOG_PIXEL_SIZE))
	var first_y := maxi(0, floori((player.global_position.y - FOG_REVEAL_RADIUS) / FOG_PIXEL_SIZE))
	var last_y := mini(fog_image.get_height() - 1, ceili((player.global_position.y + FOG_REVEAL_RADIUS) / FOG_PIXEL_SIZE))
	for map_y in range(first_y, last_y + 1):
		for map_x in range(first_x, last_x + 1):
			var map_position := Vector2(map_x + 0.5, map_y + 0.5) * FOG_PIXEL_SIZE
			var distance := map_position.distance_to(player.global_position)
			if distance > FOG_REVEAL_RADIUS:
				continue
			var reveal := 1.0 - smoothstep(FOG_REVEAL_RADIUS * 0.72, FOG_REVEAL_RADIUS, distance)
			if reveal > fog_image.get_pixel(map_x, map_y).r:
				fog_image.set_pixel(map_x, map_y, Color(reveal, 0.0, 0.0))
	fog_texture.update(fog_image)
