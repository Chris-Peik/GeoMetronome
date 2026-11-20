## main.gd
## Escena raíz del prototipo. Gestiona:
##   1. Instancia del jugador y proyectiles.
##   2. Dibuja el borde de la arena (1600×1200 px centrada en origen).
##   3. Camera2D con seguimiento suave (lerp) y pulso de zoom al ritmo BPM.
##   4. Conexión de BeatClock.beat_occurred para disparar proyectiles.
##   5. (Micro-paso 2A) Generación procedural de obstáculos estáticos via RoomGen.
##   6. (Micro-paso 3B) Audio base y efectos cuantizados vía AudioManager.
##   7. (Micro-paso 3C) Partículas one_shot y pulso rítmico vía ParticleManager.
##
## Conceptos de graficación aplicados:
##   Unidad I  — Transformaciones 2D:
##     · Traslación de cámara hacia el jugador usando interpolación lineal (lerp).
##     · Escalamiento de zoom reactivo al pulso BPM (Camera2D.zoom).
##   Unidad II — Sistema de cámara 2D:
##     · Camera2D define un espacio de vista que traslada y escala el mundo.
##       La proyección ortográfica 2D de Godot mapea coordenadas de mundo
##       a coordenadas NDC (Normalized Device Coordinates) según:
##         x_ndc = (x_mundo - cam_x) / (viewport_w / 2 · zoom_x)
##     · Los límites de cámara (limit_left, etc.) restringen el rectángulo de
##       vista para no mostrar el exterior de la arena.
##   Unidad III — Curvas Bézier:
##     · Disparo alternante beat par → lineal, beat impar → Bézier.
##     · La curvatura alterna cada disparo para generar patrón visual.
extends Node2D

# ── Constantes de arena ───────────────────────────────────────────────────────
const ARENA_W: float = 1600.0
const ARENA_H: float = 1200.0
const ARENA_HALF_W: float = ARENA_W * 0.5
const ARENA_HALF_H: float = ARENA_H * 0.5

# ── Configuración de cámara ───────────────────────────────────────────────────
## Factor de suavizado del seguimiento; mayor → más rápido (8.0 recomendado)
const CAM_LERP_SPEED: float = 6.0

## Zoom base y zoom pico en el pulso BPM
const CAM_ZOOM_BASE: float  = 1.0
const CAM_ZOOM_BEAT: float  = 1.04   # 4% más cerca en el pulso

const WAVE_NAMES = ["Calentamiento", "Presión", "Clímax"]
const WAVE_THRESHOLDS = [0.0, 0.33, 0.66]

enum GameState { PLAYING, VICTORY, DEFEAT }

# ── Escenas externas (precarga) ───────────────────────────────────────────────
const ProjectileScene: PackedScene = preload("res://scenes/projectiles/projectile.tscn")
const ChaserEnemyScene: PackedScene = preload("res://scenes/enemies/chaser_enemy.tscn")
const ShooterEnemyScene: PackedScene = preload("res://scenes/enemies/shooter_enemy.tscn")
const BossEnemyScene: PackedScene = preload("res://scenes/enemies/boss_enemy.tscn")

# ── Parámetros de generación de enemigos ──────────────────────────────────────
## Límite de enemigos activos simultáneos en la arena
@export var max_active_enemies: int = 12
## Intervalo en beats del BeatClock para generar un nuevo enemigo
@export var enemy_spawn_beat_interval: int = 4
## Distancia mínima del jugador para posicionar un nuevo enemigo (evita spawns sorpresa)
@export var min_spawn_distance_from_player: float = 400.0
@export_range(30.0, 180.0, 1.0) var survival_duration: float = 75.0
@export_range(60.0, 220.0, 1.0) var boss_bpm: float = 168.0

# ── Nodos hijos ───────────────────────────────────────────────────────────────
@onready var _beat_clock: BeatClock   = $BeatClock
@onready var _camera: Camera2D        = $Camera2D
@onready var _player: Player          = $Player
@onready var _projectile_root: Node2D = $ProjectileRoot
@onready var _obstacle_root: Node2D   = $ObstacleRoot
@onready var _room_gen: RoomGen       = $RoomGen
@onready var _enemy_root: Node2D      = $EnemyRoot
@onready var _audio_manager: AudioManager = $AudioManager
@onready var _hud: HUD = $HUD

# ── Estado de disparo ─────────────────────────────────────────────────────────
## Contador de beats para alternar modo de proyectil y curvatura
var _beat_count: int = 0
## Curvatura alternante: +1 derecha / -1 izquierda
var _curve_side: int = 1
var _survival_elapsed: float = 0.0
var _current_wave_index: int = -1
var _boss_spawned: bool = false
var _game_state: int = GameState.PLAYING


# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	# ── Generar obstáculos ─────────────────────────────────────────────────
	# Se llama primero para que los obstáculos existan antes de posicionar
	# la cámara o conectar señales.
	var placed: int = _room_gen.generate(_obstacle_root)
	print("RoomGen: %d obstáculos colocados." % placed)

	# ── Configurar cámara ──────────────────────────────────────────────────
	# Posición inicial alineada con el jugador
	_camera.position = _player.position

	# Límites de la cámara: coinciden con la arena para no mostrar el vacío
	# El límite en píxeles es la semiarista (en coordenadas de mundo)
	_camera.limit_left   = int(-ARENA_HALF_W)
	_camera.limit_right  = int( ARENA_HALF_W)
	_camera.limit_top    = int(-ARENA_HALF_H)
	_camera.limit_bottom = int( ARENA_HALF_H)

	# Zoom base
	_camera.zoom = Vector2(CAM_ZOOM_BASE, CAM_ZOOM_BASE)

	# ── Conectar señales del BeatClock ─────────────────────────────────────
	_beat_clock.beat_occurred.connect(_on_beat_occurred)
	_beat_clock.half_beat_occurred.connect(_on_half_beat_occurred)

	_player.health_changed.connect(_on_player_health_changed)
	_player.player_died.connect(_on_player_died)
	_hud.restart_requested.connect(_restart_game)
	_hud.set_time(0.0, survival_duration)
	_hud.set_health(_player.current_health, _player.max_health)
	_hud.set_bpm(_beat_clock.bpm, 0)
	_update_wave()

	# ── Instanciar enemigos de prueba (Micro-paso 2B) ───────────────────────
	_spawn_test_enemies()


# ─────────────────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	_update_camera(delta)
	_update_survival_timer(delta)


## Seguimiento suave de la cámara hacia el jugador usando lerp.
##
## Matemática de interpolación:
##   cam_pos_nueva = cam_pos_actual + (target - cam_pos_actual) · (speed · Δt)
## con speed·Δt ≤ 1 esto garantiza convergencia sin sobrepasar el objetivo.
##
## Se llama cada frame (en _process) para suavizar el movimiento.
func _update_camera(delta: float) -> void:
	var target_pos: Vector2 = _player.global_position
	_camera.position = _camera.position.lerp(target_pos, CAM_LERP_SPEED * delta)


func _update_survival_timer(delta: float) -> void:
	if _game_state != GameState.PLAYING:
		return

	if _survival_elapsed < survival_duration:
		_survival_elapsed = minf(_survival_elapsed + delta, survival_duration)
		_update_wave()
		_hud.set_time(_survival_elapsed, survival_duration)

	if _survival_elapsed >= survival_duration and not _boss_spawned:
		_spawn_boss()


func _update_wave() -> void:
	var progress: float = _survival_elapsed / maxf(survival_duration, 0.001)
	var next_index: int = 0
	for index in range(WAVE_THRESHOLDS.size()):
		if progress >= float(WAVE_THRESHOLDS[index]):
			next_index = index

	if next_index == _current_wave_index:
		return

	_current_wave_index = next_index
	var status: String = str(WAVE_NAMES[_current_wave_index])
	_hud.set_wave(_current_wave_index, WAVE_NAMES.size(), status)
	print("Oleada %d/%d: %s" % [_current_wave_index + 1, WAVE_NAMES.size(), status])


func _get_spawn_interval_beats() -> int:
	return maxi(1, enemy_spawn_beat_interval - _current_wave_index)


func _on_player_health_changed(new_health: int, max_health: int) -> void:
	_hud.set_health(new_health, max_health)


func _spawn_boss() -> void:
	if _boss_spawned:
		return

	_boss_spawned = true
	var boss: BossEnemy = BossEnemyScene.instantiate()
	boss.position = _get_valid_spawn_position()
	boss.target = _player
	boss.projectile_container = _projectile_root
	boss.health_changed.connect(_on_boss_health_changed)
	boss.boss_died.connect(_on_boss_died)
	_enemy_root.add_child(boss)

	_beat_clock.bpm = boss_bpm
	_hud.set_wave(maxi(0, WAVE_NAMES.size() - 1), WAVE_NAMES.size(), "Jefe final")
	_hud.set_boss_visible(true)
	_hud.set_boss_health(boss.current_health, boss.max_health)
	_hud.set_bpm(_beat_clock.bpm, _beat_count)
	print("Jefe final apareció en ", boss.position, " | BPM ", _beat_clock.bpm)


func _on_boss_health_changed(current_health: int, max_health: int) -> void:
	_hud.set_boss_health(current_health, max_health)


func _on_boss_died() -> void:
	_hud.set_boss_visible(false)
	_end_game(GameState.VICTORY)


func _on_player_died() -> void:
	_end_game(GameState.DEFEAT)


func _end_game(result: int) -> void:
	if _game_state != GameState.PLAYING:
		return

	_game_state = result
	_stop_combat()

	if result == GameState.VICTORY:
		_hud.show_game_over("VICTORIA", "El jefe final ha sido derrotado.")
	else:
		_hud.show_game_over("DERROTA", "La vida del jugador llegó a cero.")

	get_tree().paused = true
	print("Fin de partida: ", result)


func _stop_combat() -> void:
	_beat_clock.set_process(false)
	_beat_clock.set_physics_process(false)
	_player.set_process(false)
	_player.set_physics_process(false)

	for enemy in _enemy_root.get_children():
		enemy.set_process(false)
		enemy.set_physics_process(false)
		if not enemy.is_queued_for_deletion():
			enemy.queue_free()

	for projectile in _projectile_root.get_children():
		projectile.set_process(false)
		projectile.set_physics_process(false)
		if not projectile.is_queued_for_deletion():
			projectile.queue_free()


func _restart_game() -> void:
	if _game_state == GameState.PLAYING:
		return

	get_tree().paused = false
	get_tree().reload_current_scene()


# ─────────────────────────────────────────────────────────────────────────────
## Callback del BeatClock: se llama en cada pulso BPM.
##
## Comportamiento:
##   1. Pulso de zoom: escala la cámara a CAM_ZOOM_BEAT y regresa a BASE
##      con un Tween para simular un "latido" visual.
##   2. Disparo: beat par → proyectil lineal, beat impar → proyectil Bézier.
func _on_beat_occurred(beat_index: int) -> void:
	if _game_state != GameState.PLAYING:
		return

	_beat_count = beat_index
	_hud.set_bpm(_beat_clock.bpm, beat_index)

	# ── Pulso de zoom en la cámara ─────────────────────────────────────────
	_camera.zoom = Vector2(CAM_ZOOM_BEAT, CAM_ZOOM_BEAT)
	var zoom_tween := create_tween()
	zoom_tween.tween_property(
		_camera, "zoom",
		Vector2(CAM_ZOOM_BASE, CAM_ZOOM_BASE),
		0.18
	)

	# ── Modulación reactiva del ShaderMaterial del aura (beat principal) ──
	_player.pulse_aura(1.3, 0.24)

	# ── Disparo rítmico del jugador ────────────────────────────────────────
	_spawn_projectile()

	# ── Sincronización rítmica de enemigos tiradores ───────────────────────
	get_tree().call_group("rhythmic_shooters", "on_beat", beat_index)

	# ── Generación periódica de enemigos fuera de la zona del jugador ─────
	if not _boss_spawned and beat_index > 0 and beat_index % _get_spawn_interval_beats() == 0:
		_spawn_periodic_enemy()


## Callback del BeatClock en cada medio pulso (half beat).
## Modula el aura con un pulso secundario sincopado en contratiempo con decaimiento rápido.
func _on_half_beat_occurred(step_index: int) -> void:
	# Los índices impares corresponden a los medios tiempos intercalados
	if step_index % 2 != 0:
		_player.pulse_aura(0.5, 0.12)


## Instancia y configura un proyectil según el beat actual.
## Los beats pares generan tiro lineal; los impares, curva Bézier.
## La curvatura alterna de lado en cada disparo Bézier.
func _spawn_projectile() -> void:
	var proj: Projectile = ProjectileScene.instantiate()

	# Añadir al contenedor de proyectiles (hijo de la escena principal)
	_projectile_root.add_child(proj)

	# Obtener datos del jugador
	var spawn_pos: Vector2 = _player.global_position
	var mouse_world: Vector2 = _player.get_global_mouse_position()
	var shoot_dir: Vector2 = (mouse_world - spawn_pos).normalized()

	if shoot_dir.is_zero_approx():
		shoot_dir = Vector2.UP

	# Alternar modo: par = lineal, impar = Bézier
	if _beat_count % 2 == 0:
		proj.init_linear(spawn_pos, shoot_dir)
	else:
		proj.init_bezier(spawn_pos, shoot_dir, _curve_side)
		# Alternar curvatura izquierda/derecha en cada disparo Bézier
		_curve_side = -_curve_side

	# El disparo ya nace en un beat; el gestor lo cuantiza con el resto de FX.
	_audio_manager.queue_shot()


## Instancia enemigos de prueba iniciales (Chaser y Shooter) en la periferia
## de la arena para validar persecución, disparo y colisión contra obstáculos.
func _spawn_test_enemies() -> void:
	# Chaser 1
	var chaser1: ChaserEnemy = ChaserEnemyScene.instantiate()
	chaser1.position = Vector2(-500.0, -350.0)
	chaser1.target = _player
	_enemy_root.add_child(chaser1)

	# Shooter 1 (tirador rítmico)
	var shooter: ShooterEnemy = ShooterEnemyScene.instantiate()
	shooter.position = Vector2(500.0, -300.0)
	shooter.target = _player
	shooter.projectile_container = _projectile_root
	_enemy_root.add_child(shooter)

	# Chaser 2
	var chaser2: ChaserEnemy = ChaserEnemyScene.instantiate()
	chaser2.position = Vector2(0.0, 420.0)
	chaser2.target = _player
	_enemy_root.add_child(chaser2)


## Genera periódicamente un enemigo (Chaser o Shooter alternado) en una posición
## válida y lejana del jugador calculada por muestreo por rechazo.
func _spawn_periodic_enemy() -> void:
	if _enemy_root.get_child_count() >= max_active_enemies:
		return

	var spawn_pos: Vector2 = _get_valid_spawn_position()

	var spawn_cycle: int = _beat_count / _get_spawn_interval_beats()
	var shooter_every_spawns: int = maxi(2, WAVE_NAMES.size() + 1 - _current_wave_index)
	var is_shooter: bool = spawn_cycle > 0 and spawn_cycle % shooter_every_spawns == 0
	if is_shooter:
		var shooter: ShooterEnemy = ShooterEnemyScene.instantiate()
		shooter.position = spawn_pos
		shooter.target = _player
		shooter.projectile_container = _projectile_root
		_enemy_root.add_child(shooter)
		print("Spawn rítmico: Tirador enemigo en ", spawn_pos)
	else:
		var chaser: ChaserEnemy = ChaserEnemyScene.instantiate()
		chaser.position = spawn_pos
		chaser.target = _player
		_enemy_root.add_child(chaser)
		print("Spawn rítmico: Persecutor enemigo en ", spawn_pos)


## Algoritmo de muestreo por rechazo (Rejection Sampling en espacio afín 2D):
## Genera posiciones candidatas dentro de la arena y rechaza aquellas cuya distancia
## euclídea al jugador sea menor a min_spawn_distance_from_player.
func _get_valid_spawn_position() -> Vector2:
	var player_pos: Vector2 = _player.global_position
	var margin: float = 70.0
	var min_dist_sq: float = min_spawn_distance_from_player * min_spawn_distance_from_player

	for _attempt in range(25):
		var rx: float = randf_range(-ARENA_HALF_W + margin, ARENA_HALF_W - margin)
		var ry: float = randf_range(-ARENA_HALF_H + margin, ARENA_HALF_H - margin)
		var candidate := Vector2(rx, ry)

		# Comparación eficiente por distancia al cuadrado (evita sqrt)
		if candidate.distance_squared_to(player_pos) >= min_dist_sq:
			return candidate

	# Fallback geométrico: proyectar lejos del jugador y mantener dentro de la arena.
	var fallback_dir: Vector2 = (Vector2.ZERO - player_pos).normalized()
	if fallback_dir.is_zero_approx():
		fallback_dir = Vector2.UP
	var fallback_pos: Vector2 = player_pos + fallback_dir * min_spawn_distance_from_player
	fallback_pos.x = clampf(fallback_pos.x, -ARENA_HALF_W + margin, ARENA_HALF_W - margin)
	fallback_pos.y = clampf(fallback_pos.y, -ARENA_HALF_H + margin, ARENA_HALF_H - margin)
	return fallback_pos


# ─────────────────────────────────────────────────────────────────────────────
## _draw() se llama automáticamente por Godot cada frame de renderizado.
## Dibujamos el borde de la arena y una cuadrícula de referencia.
##
## Concepto: draw_rect() en Node2D trabaja en coordenadas locales del nodo
## (que para la raíz Main coinciden con las coordenadas de mundo).
func _draw() -> void:
	# Rectángulo de la arena
	var arena_rect := Rect2(
		Vector2(-ARENA_HALF_W, -ARENA_HALF_H),
		Vector2(ARENA_W, ARENA_H)
	)

	# Fondo oscuro semitransparente dentro de la arena
	draw_rect(arena_rect, Color(0.05, 0.07, 0.12, 0.92), true)

	# Borde visible de la arena (dibujado después para no quedar cubierto)
	draw_rect(arena_rect, Color(0.25, 0.35, 0.55, 1.0), false, 3.0)

	# ── Cuadrícula de referencia (cada 200 px) ─────────────────────────────
	var grid_color := Color(0.15, 0.20, 0.30, 0.6)
	var grid_step: float = 200.0

	# Líneas verticales
	var x: float = -ARENA_HALF_W + grid_step
	while x < ARENA_HALF_W:
		draw_line(Vector2(x, -ARENA_HALF_H), Vector2(x, ARENA_HALF_H), grid_color, 1.0)
		x += grid_step

	# Líneas horizontales
	var y: float = -ARENA_HALF_H + grid_step
	while y < ARENA_HALF_H:
		draw_line(Vector2(-ARENA_HALF_W, y), Vector2(ARENA_HALF_W, y), grid_color, 1.0)
		y += grid_step

	# Cruz de ejes del origen (referencia del sistema de coordenadas)
	draw_line(Vector2(-40, 0), Vector2(40, 0), Color(1, 0.3, 0.3, 0.8), 2.0)  # eje X
	draw_line(Vector2(0, -40), Vector2(0, 40), Color(0.3, 1, 0.3, 0.8), 2.0)  # eje Y
