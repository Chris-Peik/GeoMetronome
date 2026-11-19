## audio_manager.gd
## Gestor ligero de audio del Micro-paso 3B:
##   1. Reproduce la pista base `assets/audio/edit.wav` con control de volumen.
##   2. Genera tres efectos PCM cortos de forma procedural (disparo, impacto, daño)
##      para no depender de assets de sonido que no existen en el proyecto.
##   3. Cuantiza y agrupa las peticiones de efectos en ventanas de medio beat del
##      BeatClock, con un límite de polifonía por reproductor y sin crear nodos.
##
## Conceptos aplicados:
##   Unidad III — Cuantización temporal: T_beat = 60 / BPM y T_medio = 30 / BPM.
##   Muestreo PCM: 22050 Hz cumple Nyquist para los tonos generados (< 660 Hz).

class_name AudioManager
extends Node

## Categorías de efectos; cada una tiene su propio AudioStreamPlayer persistente.
enum Sfx { SHOT, IMPACT, HURT }

@export var beat_clock_path: NodePath = ^"../BeatClock"
@export var music_volume_db: float = -18.0
@export var sfx_volume_db: float = -14.0

@onready var _music_player: AudioStreamPlayer = $MusicPlayer
@onready var _shot_player: AudioStreamPlayer = $ShotPlayer
@onready var _impact_player: AudioStreamPlayer = $ImpactPlayer
@onready var _hurt_player: AudioStreamPlayer = $HurtPlayer

var _beat_clock: BeatClock = null
var _players: Dictionary = {}
var _pending: Dictionary = {}
var _last_played_msec: Dictionary = {}
var _last_flush_msec: int = 0


func _ready() -> void:
	# Grupo global: las entidades piden efectos sin conocer la ruta del gestor.
	add_to_group("audio_manager")

	_players = {
		Sfx.SHOT: _shot_player,
		Sfx.IMPACT: _impact_player,
		Sfx.HURT: _hurt_player,
	}
	for kind in _players.keys():
		_pending[kind] = 0
		_last_played_msec[kind] = -1000000

	# Streams procedurales: se asignan una sola vez y se reutilizan.
	_shot_player.stream = _create_tone(660.0, 440.0, 0.09, 0.05)
	_impact_player.stream = _create_tone(180.0, 90.0, 0.12, 0.45)
	_hurt_player.stream = _create_tone(240.0, 110.0, 0.18, 0.12)

	set_music_volume_db(music_volume_db)
	set_sfx_volume_db(sfx_volume_db)

	# La cuantización se deriva del BPM real del BeatClock, no de un valor fijo.
	_beat_clock = get_node_or_null(beat_clock_path) as BeatClock
	if _beat_clock == null:
		push_warning("AudioManager: BeatClock no disponible; se usa un periodo fijo de 120 BPM.")
	else:
		_beat_clock.beat_occurred.connect(_on_beat_occurred)
		_beat_clock.half_beat_occurred.connect(_on_half_beat_occurred)

	_start_music()
	print("AudioManager: ventana de cuantización = %.3f s (BPM %.1f)" % [
		_quantization_window_seconds(),
		_beat_clock.bpm if _beat_clock != null else 120.0,
	])


func _process(_delta: float) -> void:
	# Modo degradado: sin BeatClock se mantiene la agrupación por tiempo fijo.
	if _beat_clock == null:
		_flush_pending()


# ── API pública para el resto del juego ──────────────────────────────────────

## Solicita el efecto de disparo. Llamado por main.gd en cada beat.
func queue_shot() -> void:
	_queue_sfx(Sfx.SHOT)


## Solicita un efecto de impacto. Puede recibir muchas llamadas por frame;
## todas se agrupan en una sola reproducción dentro de la ventana activa.
func queue_impact() -> void:
	_queue_sfx(Sfx.IMPACT)


## Solicita el efecto de daño del jugador (protegido además por i-frames).
func queue_hurt() -> void:
	_queue_sfx(Sfx.HURT)


func set_music_volume_db(value: float) -> void:
	music_volume_db = clampf(value, -60.0, 6.0)
	_music_player.volume_db = music_volume_db


func set_sfx_volume_db(value: float) -> void:
	sfx_volume_db = clampf(value, -60.0, 6.0)
	for player_value in _players.values():
		var player := player_value as AudioStreamPlayer
		if player != null:
			player.volume_db = sfx_volume_db


func stop_music() -> void:
	_music_player.stop()


# ── Audio base ───────────────────────────────────────────────────────────────

func _start_music() -> void:
	# Manejo seguro si el recurso no se importó o fue eliminado del Inspector.
	if _music_player.stream == null:
		push_warning("AudioManager: stream de música nulo; se omite la pista base.")
		return

	if not _music_player.finished.is_connected(_on_music_finished):
		_music_player.finished.connect(_on_music_finished)
	if not _music_player.playing:
		_music_player.play()


func _on_music_finished() -> void:
	# Reanuda sin duplicar el recurso de 36 MB ni mutar su loop de importación.
	_music_player.play()


# ── Cuantización y agrupación ────────────────────────────────────────────────

func _on_beat_occurred(_beat_index: int) -> void:
	_flush_pending()


func _on_half_beat_occurred(_step_index: int) -> void:
	_flush_pending()


func _quantization_window_seconds() -> float:
	var bpm := _beat_clock.bpm if _beat_clock != null else 120.0
	return 30.0 / maxf(bpm, 1.0)


func _queue_sfx(kind: int) -> void:
	# Contador acotado: nunca crece sin límite aunque haya muchas colisiones.
	_pending[kind] = mini(int(_pending.get(kind, 0)) + 1, 99)


func _flush_pending() -> void:
	var now := Time.get_ticks_msec()
	var window_ms := _quantization_window_seconds() * 1000.0

	# beat_occurred y half_beat_occurred pueden llegar en el mismo frame.
	# Esta compuerta garantiza como máximo una descarga por subtiempo.
	if now - _last_flush_msec < window_ms * 0.9:
		return
	_last_flush_msec = now

	for kind in _pending.keys():
		var count := int(_pending[kind])
		if count <= 0:
			continue

		# Agrupación: N impactos en la ventana producen un único sonido.
		_pending[kind] = 0

		# Salvaguarda adicional: no dos sonidos del mismo tipo muy seguidos.
		if now - int(_last_played_msec[kind]) < window_ms * 0.5:
			continue

		var player := _players[kind] as AudioStreamPlayer
		if player == null or player.stream == null:
			continue

		_last_played_msec[kind] = now
		player.play()


# ── Generación PCM procedural ────────────────────────────────────────────────

## Crea un AudioStreamWAV mono de 8 bits con envolvente cuadrática decreciente.
## `noise_mix = 0` da un tono puro; valores altos acercan el sonido a un golpe.
func _create_tone(start_hz: float, end_hz: float, duration: float, noise_mix: float) -> AudioStreamWAV:
	var mix_rate := 22050
	var sample_count := int(duration * mix_rate)
	var data := PackedByteArray()
	var phase := 0.0

	for i in range(sample_count):
		var u := float(i) / float(sample_count)
		phase += TAU * lerpf(start_hz, end_hz, u) / float(mix_rate)

		var envelope := (1.0 - u) * (1.0 - u)
		var sample := sin(phase) * (1.0 - noise_mix) + (randf() * 2.0 - 1.0) * noise_mix
		sample *= envelope

		# FORMAT_8_BITS espera PCM con signo: se codifica en complemento a 2.
		var byte_value := int(clampf(sample, -1.0, 1.0) * 120.0)
		data.append((byte_value + 256) % 256)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream
