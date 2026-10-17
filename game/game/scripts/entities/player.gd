## player.gd
## Script del jugador principal del prototipo bullet-hell.
##
## Conceptos de graficación aplicados (Unidades I y III):
##   - Traslación: se calcula el desplazamiento por frame como velocity = dir * speed * delta.
##   - Rotación hacia el ratón: ángulo = atan2(dy, dx) → rotation = look_at(mouse_pos).
##   - Restricción de posición (clamp): mantiene al jugador dentro del rectángulo
##     de la arena usando clamp() sobre cada componente del vector posición.
##   - Sistema de coordenadas mundo vs. pantalla: get_global_mouse_position()
##     devuelve la posición del cursor en coordenadas del mundo (descontando
##     la traslación y zoom de la Camera2D), no en píxeles de pantalla.
class_name Player
extends CharacterBody2D

# ── Configuración exportable ──────────────────────────────────────────────────
@export var speed: float = 280.0

## Semiaristas del rectángulo de la arena en coordenadas de mundo.
## La arena es de 1600×1200 centrada en el origen, por lo tanto:
##   x ∈ [-800, 800]  y  y ∈ [-600, 600]
@export var arena_half_width: float  = 800.0
@export var arena_half_height: float = 600.0

# ── Señales ───────────────────────────────────────────────────────────────────
## Emitida cuando el jugador dispara; entrega posición global y dirección.
signal fired(global_pos: Vector2, direction: Vector2)

# ── Nodos hijos ───────────────────────────────────────────────────────────────
# (BodyPolygon se anima desde fuera o en etapas futuras; no se referencia aquí)


func _physics_process(_delta: float) -> void:
	_handle_movement()
	_handle_aim()


## Mueve al jugador en 8 direcciones, normaliza el vector de entrada para que
## la velocidad diagonal sea igual a la velocidad axial, y aplica clamp
## sobre la posición resultante para confinarlo dentro de la arena.
##
## Transformación afín involucrada:
##   posición_nueva = posición_actual + velocidad · Δt
## que es una traslación pura en 2D.
## Nota: en Godot 4, move_and_slide() consume velocity en px/s y aplica
## delta internamente, por lo que esta función no recibe delta.
func _handle_movement() -> void:
	# Input.get_vector devuelve un Vector2 ya normalizado si la magnitud > deadzone
	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# Normalización explícita para garantizar magnitud 1 en diagonales
	if dir.length_squared() > 1.0:
		dir = dir.normalized()

	velocity = dir * speed

	# move_and_slide aplica la velocidad, resuelve colisiones y actualiza position
	move_and_slide()

	# Restricción de arena: clamp component-wise en coordenadas de mundo
	position.x = clamp(position.x, -arena_half_width, arena_half_width)
	position.y = clamp(position.y, -arena_half_height, arena_half_height)


## Orienta el sprite del jugador hacia el cursor del ratón.
##
## Transformación afín involucrada:
##   θ = atan2(Δy, Δx)  →  aplicamos rotation = θ al nodo.
## look_at() es una traslación + rotación en el espacio 2D que alinea
## el eje local +X del nodo con el vector (mouse_pos - global_position).
func _handle_aim() -> void:
	var mouse_world: Vector2 = get_global_mouse_position()
	look_at(mouse_world)


## Llamado externamente (desde main.gd) al ocurrir un pulso BPM.
## Emite la señal 'fired' con la posición actual y la dirección hacia el ratón.
func shoot() -> void:
	var mouse_world: Vector2 = get_global_mouse_position()
	var dir: Vector2 = (mouse_world - global_position).normalized()

	# Si el cursor está exactamente sobre el jugador, dispara hacia arriba
	if dir.is_zero_approx():
		dir = Vector2.UP

	emit_signal("fired", global_position, dir)
