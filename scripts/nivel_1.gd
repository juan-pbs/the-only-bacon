extends "res://scripts/nivel_base.gd"

const LEVEL_TIME := 60.0

var fire_glow: Polygon2D


func _ready() -> void:
	remaining = LEVEL_TIME
	fire_glow = $Escenario/ResplandorFogata
	super._ready()


func _process(delta: float) -> void:
	if fire_glow != null:
		fire_glow.modulate.a = 0.75 + 0.2 * sin(Time.get_ticks_msec() * 0.006)
	super._process(delta)
