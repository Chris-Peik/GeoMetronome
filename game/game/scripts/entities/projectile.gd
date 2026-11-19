## projectile.gd
## Proyectil disparado por el jugador (Area2D).
## Soporta dos modos de trayectoria:
##
##   MODO LINEAR  — el proyectil viaja en línea recta a velocidad constante.
##                  Transformación: traslación pura P(t) = P0 + dir·speed·t
##
##   MODO BEZIER  — el proyectil sigue una curva de Bézier cúbica.
##                  Posición: B(t_norm) calculada con BezierMath.cubic_bezier()
##                  Orientación: B'(t_norm) calculada con cubic_bezier_derivative()
##                  t_norm ∈ [0, 1] incrementa a ritmo constante en el tiempo.
##
## Conceptos de graficación aplicados (Unidades I y III):
##   - Traslación (modo lineal): posición = origen + velocidad·Δt_acumulado.
##   - Curva paramétrica (modo Bézier): posición = B(t) donde t ↑ con el tiempo.
##   - Rotación por tangente: θ = B'(t).angle() → se aplica como rotation.
##   - Sistema de coordenadas: los puntos de control se calculan en mundo (global).
##   - Detección de colisiones (Area2D):
##       Capa 4 (player_projectiles = 8), Máscara 1|4 (Mundo = 1, Enemigos = 4).
class_name Projectile
extends Area2D

## Enum de modos de trayectoria
enum TrajectoryMode { LINEAR, BEZIER }

# ── Configuración ─────────────────────────────────────────────────────────────
@export var trajectory_mode: TrajectoryMode = TrajectoryMode.LINEAR

## Velocidad en modo lineal (px/s)
@export var linear_speed: float = 500.0

## Duración total de la curva Bézier (segundos hasta llegar a t=1)
@export var bezier_duration: float = 1.2

## Tiempo de vida total en segundos; pasado este tiempo el nodo se elimina.
@export var lifetime: float = 2.5

## Daño que inflige a los enemigos al impactar
@export var damage: int = 15

# ── Estado interno ────────────────────────────────────────────────────────────
var _direction: Vector2 = Vector2.RIGHT   # Dirección lineal (normalizado)
var _origin: Vector2 = Vector2.ZERO       # Posición inicial en mundo

## Puntos de control Bézier en coordenadas de mundo
var _p0: Vector2
var _p1: Vector2
var _p2: Vector2
var _p3: Vector2

var _time_elapsed: float = 0.0            # Tiempo acumulado desde _ready
var _t_norm: float = 0.0                  # t ∈ [0,1] para Bézier


func _ready() -> void:
	# Capa 4: player_projectiles (bit 4 = valor 8)
	collision_layer = 8
	# Máscara: Capa 1 (Obstáculos = 1) + Capa 3 (Enemigos = 4) → valor 5
	collision_mask = 1 | 4
	body_entered.connect(_on_body_entered)


## Inicializa el proyectil lineal.
## Debe llamarse inmediatamente después de agregar el nodo al árbol.
func init_linear(spawn_pos: Vector2, shoot_dir: Vector2) -> void:
	trajectory_mode = TrajectoryMode.LINEAR
	global_position = spawn_pos
	_origin = spawn_pos
	_direction = shoot_dir.normalized()
	rotation = _direction.angle()


## Inicializa el proyectil con trayectoria Bézier cúbica.
func init_bezier(spawn_pos: Vector2, shoot_dir: Vector2, curve_side: int, total_dist: float = 450.0) -> void:
	trajectory_mode = TrajectoryMode.BEZIER
	global_position = spawn_pos
	_origin = spawn_pos

	_p0 = spawn_pos
	_p3 = spawn_pos + shoot_dir * total_dist

	var perp: Vector2 = Vector2(-shoot_dir.y, shoot_dir.x) * float(curve_side)
	var lateral_offset: float = total_dist * 0.35
	_p1 = spawn_pos + shoot_dir * (total_dist * 0.33) + perp * lateral_offset
	_p2 = spawn_pos + shoot_dir * (total_dist * 0.66) + perp * lateral_offset

	var initial_tangent: Vector2 = BezierMath.cubic_bezier_derivative(_p0, _p1, _p2, _p3, 0.0)
	if not initial_tangent.is_zero_approx():
		rotation = initial_tangent.angle()


func _process(delta: float) -> void:
	_time_elapsed += delta

	if _time_elapsed >= lifetime:
		queue_free()
		return

	match trajectory_mode:
		TrajectoryMode.LINEAR:
			_process_linear(delta)
		TrajectoryMode.BEZIER:
			_process_bezier()


## Actualiza la posición en modo lineal.
func _process_linear(delta: float) -> void:
	global_position += _direction * linear_speed * delta


## Actualiza la posición en modo Bézier.
func _process_bezier() -> void:
	_t_norm = clamp(_time_elapsed / bezier_duration, 0.0, 1.0)
	var new_pos: Vector2 = BezierMath.cubic_bezier(_p0, _p1, _p2, _p3, _t_norm)
	global_position = new_pos

	var tangent: Vector2 = BezierMath.cubic_bezier_derivative(_p0, _p1, _p2, _p3, _t_norm)
	if not tangent.is_zero_approx():
		rotation = tangent.angle()

	if _t_norm >= 1.0:
		queue_free()


## Gestiona el impacto con cuerpos físicos (Enemigos u Obstáculos del mundo).
func _on_body_entered(body: Node2D) -> void:
	# Se notifica antes de queue_free(): el gestor vive en Main, no en este proyectil.
	get_tree().call_group("audio_manager", "queue_impact")
	get_tree().call_group("fx_manager", "spawn_impact", global_position)

	if body.is_in_group("enemies") or body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()
	elif body is StaticBody2D:
		# Disipación contra obstáculos estáticos del entorno
		queue_free()
