class_name HUD
extends CanvasLayer

signal restart_requested

@onready var _time_label: Label = %TimeLabel
@onready var _wave_label: Label = %WaveLabel
@onready var _health_label: Label = %HealthLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _bpm_label: Label = %BpmLabel
@onready var _beat_indicator: ColorRect = %BeatIndicator
@onready var _boss_label: Label = %BossLabel
@onready var _boss_bar: ProgressBar = %BossBar
@onready var _game_over_overlay: ColorRect = %GameOverOverlay
@onready var _result_label: Label = %ResultLabel
@onready var _result_detail_label: Label = %ResultDetailLabel
@onready var _restart_button: Button = %RestartButton

var _beat_tween: Tween = null
var _is_game_over: bool = false


func _ready() -> void:
	_restart_button.pressed.connect(_request_restart)


func set_time(elapsed_seconds: float, duration_seconds: float) -> void:
	var safe_duration: float = maxf(duration_seconds, 0.0)
	var safe_elapsed: float = clampf(elapsed_seconds, 0.0, safe_duration)
	_time_label.text = "Tiempo: %s / %s" % [_format_time(safe_elapsed), _format_time(safe_duration)]


func set_health(current_health: int, max_health: int) -> void:
	var safe_max: int = maxi(1, max_health)
	var safe_current: int = clampi(current_health, 0, safe_max)
	_health_bar.max_value = float(safe_max)
	_health_bar.value = float(safe_current)
	_health_label.text = "Vida: %d / %d" % [safe_current, safe_max]


func set_boss_visible(is_visible: bool) -> void:
	_boss_label.visible = is_visible
	_boss_bar.visible = is_visible


func set_boss_health(current_health: int, max_health: int) -> void:
	var safe_max: int = maxi(1, max_health)
	var safe_current: int = clampi(current_health, 0, safe_max)
	_boss_bar.max_value = float(safe_max)
	_boss_bar.value = float(safe_current)
	_boss_label.text = "Jefe: %d / %d" % [safe_current, safe_max]


func show_game_over(result: String, detail: String) -> void:
	_is_game_over = true
	_result_label.text = result
	_result_detail_label.text = detail
	_game_over_overlay.visible = true
	_restart_button.grab_focus()


func set_bpm(bpm: float, beat_index: int) -> void:
	_bpm_label.text = "BPM: %d | Beat: %d" % [maxi(0, int(bpm)), maxi(0, beat_index)]
	_flash_beat_indicator()


func set_wave(wave_index: int, total_waves: int, status: String) -> void:
	var safe_total: int = maxi(0, total_waves)
	var shown_wave: int = 0
	if safe_total > 0:
		var safe_index: int = clampi(wave_index, 0, safe_total - 1)
		shown_wave = safe_index + 1
	_wave_label.text = "Oleada: %d/%d" % [shown_wave, safe_total]
	if not status.is_empty():
		_wave_label.text += " · " + status


func _input(event: InputEvent) -> void:
	if not _is_game_over:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R or event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_request_restart()
			get_viewport().set_input_as_handled()


func _request_restart() -> void:
	if not _is_game_over:
		return
	_is_game_over = false
	restart_requested.emit()


func _flash_beat_indicator() -> void:
	if _beat_tween and _beat_tween.is_valid():
		_beat_tween.kill()

	_beat_indicator.color = Color(0.2, 0.9, 1.0, 0.9)
	_beat_tween = create_tween()
	_beat_tween.tween_property(
		_beat_indicator,
		"color",
		Color(0.2, 0.9, 1.0, 0.12),
		0.24
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _format_time(seconds: float) -> String:
	var total_seconds: int = maxi(0, int(floor(seconds)))
	return "%02d:%02d" % [total_seconds / 60, total_seconds % 60]
