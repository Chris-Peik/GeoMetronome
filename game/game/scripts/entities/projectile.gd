## projectile.gd
## Proyectil disparado por el jugador.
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
class_name Projectile
extends Node2D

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

# ── Nodos hijos ───────────────────────────────────────────────────────────────
# (Visual se tinta desde fuera en etapas futuras; no se referencia aquí)


## Inicializa el proyectil lineal.
## Debe llamarse inmediatamente después de agregar el nodo al árbol.
##
## Parámetros:
##   spawn_pos  (Vector2): Posición global de origen (jugador).
##   shoot_dir  (Vector2): Vector unitario de la dirección de disparo.
func init_linear(spawn_pos: Vector2, shoot_dir: Vector2) -> void:
	trajectory_mode = TrajectoryMode.LINEAR
	global_position = spawn_pos
	_origin = spawn_pos
	_direction = shoot_dir.normalized()
	rotation = _direction.angle()


## Inicializa el proyectil con trayectoria Bézier cúbica.
##
## Los puntos de control P1 y P2 se calculan desplazando la dirección
## principal 90° a izquierda o derecha, creando curvatura visible.
##
## Parámetros:
##   spawn_pos    (Vector2): Posición global de origen.
##   shoot_dir    (Vector2): Vector unitario de la dirección de disparo.
##   curve_side   (int):     +1 = curvatura a la derecha, -1 = a la izquierda.
##   total_dist   (float):   Distancia aproximada que recorrerá la curva (px).
func init_bezier(spawn_pos: Vector2, shoot_dir: Vector2, curve_side: int, total_dist: float = 450.0) -> void:
	trajectory_mode = TrajectoryMode.BEZIER
	global_position = spawn_pos
	_origin = spawn_pos

	# P0: origen
	_p0 = spawn_pos

	# P3: destino estimado (en la dirección de disparo a 'total_dist' px)
	_p3 = spawn_pos + shoot_dir * total_dist

	# Vector perpendicular a shoot_dir; curve_side controla el sentido
	# Perpendicular de (dx, dy) → (-dy, dx) rotado por curve_side
	var perp: Vector2 = Vector2(-shoot_dir.y, shoot_dir.x) * float(curve_side)

	# P1 y P2 se colocan a 1/3 y 2/3 de la distancia con desviación lateral
	# El desplazamiento lateral (~35% de total_dist) produce curvatura notable
	var lateral_offset: float = total_dist * 0.35
	_p1 = spawn_pos + shoot_dir * (total_dist * 0.33) + perp * lateral_offset
	_p2 = spawn_pos + shoot_dir * (total_dist * 0.66) + perp * lateral_offset

	# Orientación inicial: tangente en t=0 = 3*(P1-P0)
	var initial_tangent: Vector2 = BezierMath.cubic_bezier_derivative(_p0, _p1, _p2, _p3, 0.0)
	if not initial_tangent.is_zero_approx():
		rotation = initial_tangent.angle()


func _process(delta: float) -> void:
	_time_elapsed += delta

	# Expiración por tiempo de vida
	if _time_elapsed >= lifetime:
		queue_free()
		return

	match trajectory_mode:
		TrajectoryMode.LINEAR:
			_process_linear(delta)
		TrajectoryMode.BEZIER:
			_process_bezier()


## Actualiza la posición en modo lineal.
## Transformación: traslación por velocidad × delta sobre el eje de dirección.
func _process_linear(delta: float) -> void:
	# Traslación: posición += velocidad × Δt
	global_position += _direction * linear_speed * delta
	# Rotación ya fijada en init_linear; no cambia en trayectoria recta


## Actualiza la posición en modo Bézier.
## Avanza t_norm con el tiempo y evalúa B(t) y B'(t).
## Nota: delta no se necesita aquí porque _time_elapsed ya se acumuló
## en _process(); t_norm se deriva de él directamente.
func _process_bezier() -> void:
	# Avanzar el parámetro t de forma proporcional a delta / duración total
	_t_norm = clamp(_time_elapsed / bezier_duration, 0.0, 1.0)

	# Evaluar posición sobre la curva (en coordenadas de mundo)
	var new_pos: Vector2 = BezierMath.cubic_bezier(_p0, _p1, _p2, _p3, _t_norm)
	global_position = new_pos

	# Evaluar tangente para orientar el proyectil a lo largo de la curva
	var tangent: Vector2 = BezierMath.cubic_bezier_derivative(_p0, _p1, _p2, _p3, _t_norm)
	if not tangent.is_zero_approx():
		# rotation = ángulo del vector tangente en radianes
		# Concepto: θ = atan2(tangent.y, tangent.x)
		rotation = tangent.angle()

	# Si llegamos al final de la curva, eliminamos el proyectil
	if _t_norm >= 1.0:
		queue_free()
