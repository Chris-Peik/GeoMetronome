class_name ParticleManager
extends Node2D

@export var beat_clock_path: NodePath = ^"../BeatClock"
@export var player_path: NodePath = ^"../Player"

const IMPACT_TINT: Color = Color(0.45, 0.9, 1.0, 1.0)
const HURT_TINT: Color = Color(1.0, 0.35, 0.35, 1.0)

@onready var _beat_clock := get_node_or_null(beat_clock_path) as BeatClock
@onready var _player := get_node_or_null(player_path) as Node2D
@onready var _burst_pool: Node2D = $BurstPool
@onready var _pulse := get_node_or_null(^"Pulse") as CPUParticles2D

var _bursts: Array[CPUParticles2D] = []
var _next_burst: int = 0


func _ready() -> void:
	add_to_group("fx_manager")

	for child in _burst_pool.get_children():
		var emitter := child as CPUParticles2D
		if emitter != null:
			emitter.emitting = false
			_bursts.append(emitter)

	if _bursts.is_empty():
		push_warning("ParticleManager: BurstPool sin emisores CPUParticles2D.")
	if _pulse == null:
		push_warning("ParticleManager: nodo Pulse no disponible.")
	if _beat_clock == null:
		push_warning("ParticleManager: BeatClock no disponible; pulso rítmico desactivado.")
	else:
		_beat_clock.beat_occurred.connect(_on_beat_occurred)

	var per_burst := _bursts[0].amount if not _bursts.is_empty() else 0
	var pulse_amount := _pulse.amount if _pulse != null else 0
	var active_max := _bursts.size() * per_burst + pulse_amount
	print("ParticleManager: pool=%d x %d + pulso=%d (max %d particulas activas)" % [
		_bursts.size(), per_burst, pulse_amount, active_max,
	])


func spawn_impact(world_position: Vector2) -> void:
	_spawn_burst(world_position, IMPACT_TINT)


func spawn_hurt(world_position: Vector2) -> void:
	_spawn_burst(world_position, HURT_TINT)


func _spawn_burst(world_position: Vector2, tint: Color) -> void:
	if _bursts.is_empty():
		return

	var emitter := _bursts[_next_burst % _bursts.size()]
	_next_burst = (_next_burst + 1) % _bursts.size()
	emitter.global_position = world_position
	emitter.color = tint
	emitter.restart()


func _on_beat_occurred(_beat_index: int) -> void:
	if _pulse == null or _player == null:
		return

	_pulse.global_position = _player.global_position
	_pulse.restart()
