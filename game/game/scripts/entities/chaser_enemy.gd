## chaser_enemy.gd
## Script del enemigo básico de tipo persecutor (Chaser Enemy).
##
## Conceptos de graficación por computadora aplicados:
##   - Unidad I (Geometría afín y transformaciones 2D):
##     · Traslación continua: P(t + Δt) = P(t) + v · Δt, resuelta mediante move_and_slide().
##     · Persecución vectorial: cálculo del vector diferencia d = P_target - P_actual
##       y normalización u = d / ||d|| para obtener la dirección en coordenadas de mundo.
##     · Rotación hacia el objetivo: orientación del eje local +X hacia el vector
##       de persecución mediante look_at(), equivalente a θ = atan2(dy, dx).
##   - Unidad I/II (Colisiones y planos de deslizamiento):
##     · move_and_slide() proyecta la velocidad sobre el plano tangente a los obstáculos
##       (StaticBody2D), permitiendo que el enemigo deslice alrededor de ellos.
class_name ChaserEnemy
extends CharacterBody2D

# ── Configuración exportable ──────────────────────────────────────────────────
## Rapidez de desplazamiento del enemigo en píxeles por segundo.
@export var speed: float = 140.0

## Referencia al nodo objetivo que el enemigo perseguirá (normalmente el Player).
var target: Node2D = null


func _physics_process(_delta: float) -> void:
	_handle_pursuit()


## Calcula el vector de persecución hacia el objetivo y ejecuta el desplazamiento físico.
##
## Matemática vectorial:
##   1. Vector desplazamiento: diff = target.global_position - global_position
##   2. Normalización: dir = diff / ||diff||
##   3. Velocidad afín: velocity = dir * speed
##   4. Orientación: look_at(target.global_position)
func _handle_pursuit() -> void:
	if target == null or not is_instance_valid(target):
		velocity = Vector2.ZERO
		return

	var diff: Vector2 = target.global_position - global_position

	# Umbral de parada mínima para evitar temblor o vibración numérica cerca del centro
	if diff.length_squared() > 16.0:
		var dir: Vector2 = diff.normalized()
		velocity = dir * speed
		# Orientar el frente local (+X) hacia la posición del objetivo
		look_at(target.global_position)
	else:
		velocity = Vector2.ZERO

	# move_and_slide ejecuta la traslación y resuelve colisiones contra StaticBody2D
	move_and_slide()
