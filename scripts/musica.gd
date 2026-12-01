extends AudioStreamPlayer

const TEMAS := {
	0: "res://assets/audio/tema_campamento.wav",
	1: "res://assets/audio/tema_fogata.wav",
	2: "res://assets/audio/tema_bodegon.wav",
	3: "res://assets/audio/sigilo_en_la_cocina.wav",
}
const VICTORIA := "res://assets/audio/victoria.wav"
const DERROTA := "res://assets/audio/derrota.wav"
const VOLUMEN_MUSICA := -15.0

var efectos := AudioStreamPlayer.new()
var mezcla_efectos: AudioStreamPlaybackPolyphonic
var ajuste_volumen: Tween


func _ready() -> void:
	volume_db = VOLUMEN_MUSICA
	var polifonico := AudioStreamPolyphonic.new()
	polifonico.polyphony = 5
	efectos.stream = polifonico
	efectos.volume_db = -5.0
	add_child(efectos)
	poner_tema(0)


func poner_tema(nivel: int) -> void:
	if ajuste_volumen != null:
		ajuste_volumen.kill()
	volume_db = VOLUMEN_MUSICA
	var ruta: String = TEMAS[nivel]
	if stream == null or stream.resource_path != ruta:
		stream = load(ruta)
	if DisplayServer.get_name() == "headless":
		return
	efectos.stop()
	efectos.play()
	mezcla_efectos = efectos.get_stream_playback()
	if not playing:
		play()


func reproducir_efecto(sonido: AudioStream) -> void:
	if mezcla_efectos != null:
		mezcla_efectos.play_stream(sonido)


func reproducir_resultado(victoria: bool) -> void:
	ajuste_volumen = create_tween()
	ajuste_volumen.tween_property(self, "volume_db", -29.0, 0.16)
	reproducir_efecto(load(VICTORIA if victoria else DERROTA))
