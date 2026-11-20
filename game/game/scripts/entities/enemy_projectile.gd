## enemy_projectile.gd
## Proyectil disparado por enemigos (Area2D).
##
## Conceptos de graficación aplicados (Unidades I y II):
##   - Traslación lineal afín continua: P(t + Δt) = P(t) + v · Δt.
##   - Rotación por vector director: θ = atan2(dy, dx).
##   - Capas de colisión física (Micro-paso 2D):
##       Capa 5 (enemy_projectiles = 16), Máscara 1|2 (Mundo = 1, Jugador = 2).
##       No colisiona con enemigos (Capa 3) ni con proyectiles del jugador (Capa 4).
class_name EnemyProjectile
extends Area2D

# ── Configuración exportable ──────────────────────────────────────────────────
## Velocidad de avance del proyectil en px/s
@export var speed: float = 260.0

## Daño que inflige al jugador al impactar
@export var damage: int = 10

## Tiempo de vida total antes de eliminarse de la escena
@export var lifetime: float = 3.5
@export var bezier_duration: float = 1.4

# ── Estado interno ────────────────────────────────────────────────────────────
var _direction: Vector2 = Vector2.RIGHT
var _time_elapsed: float = 0.0
var _uses_bezier: bool = false
var _curve_duration: float = 1.4
var _curve_t: float = 0.0
var _p0: Vector2 = Vector2.ZERO
var _p1: Vector2 = Vector2.ZERO
var _p2: Vector2 = Vector2.ZERO
var _p3: Vector2 = Vector2.ZERO


func _ready() -> void:
	# Capa 5: enemy_projectiles (bit 5 = valor 16)
	collision_layer = 16
	# Máscara: Capa 1 (Obstáculos = 1) + Capa 2 (Jugador = 2) → valor 3
	collision_mask = 1 | 2
	body_entered.connect(_on_body_entered)


## Inicializa posición y dirección del proyectil enemigo.
func init(spawn_pos: Vector2, shoot_dir: Vector2) -> void:
	global_position = spawn_pos
	_direction = shoot_dir.normalized()
	rotation = _direction.angle()
	_uses_bezier = false
	_curve_t = 0.0


func init_bezier(spawn_pos: Vector2, control_1: Vector2, control_2: Vector2, end_pos: Vector2) -> void:
	global_position = spawn_pos
	_uses_bezier = true
	_curve_duration = maxf(bezier_duration, 0.05)
	_curve_t = 0.0
	_p0 = spawn_pos
	_p1 = control_1
	_p2 = control_2
	_p3 = end_pos
	_direction = (end_pos - spawn_pos).normalized()
	if _direction.is_zero_approx():
		_direction = Vector2.RIGHT
	rotation = _direction.angle()


func _process(delta: float) -> void:
	_time_elapsed += delta
	if _time_elapsed >= lifetime:
		queue_free()
		return

	if _uses_bezier:
		_process_bezier(delta)
	else:
		global_position += _direction * speed * delta


func _process_bezier(delta: float) -> void:
	if _curve_t < 1.0:
		_curve_t = minf(_curve_t + delta / _curve_duration, 1.0)
		global_position = BezierMath.cubic_bezier(_p0, _p1, _p2, _p3, _curve_t)
		var tangent: Vector2 = BezierMath.cubic_bezier_derivative(_p0, _p1, _p2, _p3, _curve_t)
		if not tangent.is_zero_approx():
			rotation = tangent.angle()
		if _curve_t >= 1.0:
			_direction = tangent.normalized()
			if _direction.is_zero_approx():
				_direction = (_p3 - _p2).normalized()
			if _direction.is_zero_approx():
				_direction = Vector2.RIGHT
			return

	global_position += _direction * speed * delta


## Detección de impacto contra el jugador u obstáculos estáticos del mundo.
func _on_body_entered(body: Node2D) -> void:
	# Impacto agrupado: muchos impactos en una ventana producen un solo sonido.
	get_tree().call_group("audio_manager", "queue_impact")

	if body.is_in_group("player") or body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()
	elif body is StaticBody2D:
		# Disipación al colisionar con obstáculos
		get_tree().call_group("fx_manager", "spawn_impact", global_position)
		queue_free()
