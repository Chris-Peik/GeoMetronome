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
##   - Unidad I/II (Colisiones y capas de física 2D):
##     · Capa 3 (Enemies = 4), Máscara 1|2|4 = 7 (Mundo, Jugador y otros Enemigos).
##     · Resuelve colisión de contacto para infligir daño al jugador.
##     · Sistema de vida con retroalimentación visual (hit-flash) y destrucción a 0 HP.
class_name ChaserEnemy
extends CharacterBody2D

# ── Configuración exportable ──────────────────────────────────────────────────
## Rapidez de desplazamiento del enemigo en píxeles por segundo.
@export var speed: float = 140.0

## Salud máxima y actual del enemigo
@export var max_health: int = 30
var current_health: int = max_health

## Daño que inflige al jugador por contacto físico
@export var contact_damage: int = 15

## Referencia al nodo objetivo que el enemigo perseguirá (normalmente el Player).
var target: Node2D = null

# ── Señales ───────────────────────────────────────────────────────────────────
signal enemy_died(enemy: ChaserEnemy)


func _ready() -> void:
	add_to_group("enemies")
	# Capa 3: Enemies (bit 3 = valor 4)
	collision_layer = 4
	# Máscara: Capa 1 (Obstáculos = 1) + Capa 2 (Jugador = 2) + Capa 3 (Enemigos = 4) → valor 7
	collision_mask = 1 | 2 | 4
	current_health = max_health


func _physics_process(_delta: float) -> void:
	_handle_pursuit()


## Calcula el vector de persecución hacia el objetivo, ejecuta move_and_slide()
## y evalúa contactos físicos con el jugador para aplicar daño.
func _handle_pursuit() -> void:
	if target == null or not is_instance_valid(target):
		velocity = Vector2.ZERO
		return

	var diff: Vector2 = target.global_position - global_position

	# Umbral de parada mínima para evitar temblor numérico cerca del centro
	if diff.length_squared() > 16.0:
		var dir: Vector2 = diff.normalized()
		velocity = dir * speed
		look_at(target.global_position)
	else:
		velocity = Vector2.ZERO

	move_and_slide()

	# Evaluar colisión contra el jugador tras el movimiento
	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider != null and collider.is_in_group("player") and collider.has_method("take_damage"):
			collider.take_damage(contact_damage)


## Aplica daño recibido por proyectiles del jugador.
func take_damage(amount: int) -> void:
	if current_health <= 0:
		return

	current_health -= amount
	print("Enemigo recibió %d de daño | Vida restante: %d/%d" % [amount, max(0, current_health), max_health])
	_flash_hit()

	if current_health <= 0:
		print("¡Enemigo destruido!")
		emit_signal("enemy_died", self)
		queue_free()


## Retroalimentación visual de impacto: destello brillante mediante modulación de color.
func _flash_hit() -> void:
	modulate = Color(2.5, 2.5, 2.5, 1.0)
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)
