extends Node
class_name BeatClock

signal beat_occurred(beat_index: int)
signal half_beat_occurred(step_index: int)

@export var bpm: float = 150.0
@export var is_playing: bool = true

var _beat_accumulator: float = 0.0
var _half_beat_accumulator: float = 0.0
var _beat_count: int = 0
var _half_beat_count: int = 0

func _process(delta: float) -> void:
	if not is_playing or bpm <= 0.0:
		return

	var beat_duration: float = 60.0 / bpm
	var half_beat_duration: float = beat_duration * 0.5

	_beat_accumulator += delta
	if _beat_accumulator >= beat_duration:
		_beat_accumulator -= beat_duration
		_beat_count += 1
		emit_signal("beat_occurred", _beat_count)

	_half_beat_accumulator += delta
	if _half_beat_accumulator >= half_beat_duration:
		_half_beat_accumulator -= half_beat_duration
		_half_beat_count += 1
		emit_signal("half_beat_occurred", _half_beat_count)
