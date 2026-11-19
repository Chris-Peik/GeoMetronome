## player.gd
## Script del jugador principal del prototipo bullet-hell.
##
## Conceptos de graficación aplicados (Unidades I y III):
##   - Traslación: se calcula el desplazamiento por frame como velocity = dir * speed.
##   - Rotación hacia el ratón: ángulo = atan2(dy, dx) → rotation = look_at(mouse_pos).
##   - Restricción de posición (clamp): mantiene al jugador dentro del rectángulo de la arena.
##   - Sistema de coordenadas mundo vs. pantalla: get_global_mouse_position().
##   - Capas de colisión física (Micro-paso 2C): Capa 2 (Player), Máscara 1|4 (Mundo y Enemigos).
##   - Temporizador de invulnerabilidad (i-frames): modulación alfa reactiva intermitente.
class_name Player
extends CharacterBody2D

# ── Configuración exportable ──────────────────────────────────────────────────
@export var speed: float = 280.0

## Salud máxima y actual del jugador
@export var max_health: int = 100
var current_health: int = max_health

## Duración en segundos del periodo de invulnerabilidad tras recibir daño
@export var invulnerability_duration: float = 0.8
var _invulnerability_timer: float = 0.0
var is_invulnerable: bool = false

## Semiaristas del rectángulo de la arena en coordenadas de mundo (1600×1200 centrada en origen).
@export var arena_half_width: float  = 800.0
@export var arena_half_height: float = 600.0

# ── Señales ───────────────────────────────────────────────────────────────────
## Emitida cuando el jugador dispara; entrega posición global y dirección.
signal fired(global_pos: Vector2, direction: Vector2)
## Emitida al cambiar la salud del jugador
signal health_changed(new_health: int, max_health: int)
## Emitida al agotarse la salud del jugador
signal player_died

# ── Shader de Aura Reactiva ───────────────────────────────────────────────────
var _aura_material: ShaderMaterial = null
var _aura_tween: Tween = null


func _ready() -> void:
	add_to_group("player")
	# Capa 2: Player (bit 2 = valor 2)
	collision_layer = 2
	# Máscara: Capa 1 (Obstáculos/Mundo = 1) + Capa 3 (Enemigos = 4) → valor 5
	collision_mask = 1 | 4
	current_health = max_health

	# Configurar instancia única del ShaderMaterial del aura si existe el nodo
	if has_node("Aura"):
		var aura_node := get_node("Aura") as Polygon2D
		if aura_node and aura_node.material is ShaderMaterial:
			_aura_material = aura_node.material.duplicate() as ShaderMaterial
			aura_node.material = _aura_material


func _physics_process(delta: float) -> void:
	_handle_movement()
	_handle_aim()
	_handle_invulnerability(delta)
	_check_enemy_contacts()


## Mueve al jugador en 8 direcciones y aplica clamp de arena.
func _handle_movement() -> void:
	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if dir.length_squared() > 1.0:
		dir = dir.normalized()

	velocity = dir * speed
	move_and_slide()

	position.x = clamp(position.x, -arena_half_width, arena_half_width)
	position.y = clamp(position.y, -arena_half_height, arena_half_height)


## Orienta la nave hacia el cursor del ratón.
func _handle_aim() -> void:
	var mouse_world: Vector2 = get_global_mouse_position()
	look_at(mouse_world)


## Controla el tiempo restante de invulnerabilidad y el parpadeo de transparencia (i-frames).
func _handle_invulnerability(delta: float) -> void:
	if not is_invulnerable:
		return

	_invulnerability_timer -= delta
	# Parpadeo rápido modulando la opacidad alfa cada ~80 ms
	modulate.a = 0.35 if fmod(_invulnerability_timer, 0.16) > 0.08 else 1.0

	if _invulnerability_timer <= 0.0:
		is_invulnerable = false
		modulate.a = 1.0


## Detecta contacto directo con enemigos mediante las colisiones físicas de move_and_slide().
func _check_enemy_contacts() -> void:
	if is_invulnerable or current_health <= 0:
		return

	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider != null and collider.is_in_group("enemies"):
			var dmg: int = collider.contact_damage if "contact_damage" in collider else 15
			take_damage(dmg)
			break


## Aplica daño al jugador respetando el estado de invulnerabilidad.
func take_damage(amount: int) -> void:
	if is_invulnerable or current_health <= 0:
		return

	current_health = max(0, current_health - amount)
	is_invulnerable = true
	_invulnerability_timer = invulnerability_duration

	# call_group sobre un grupo vacío no hace nada: la escena standalone sigue funcionando.
	get_tree().call_group("audio_manager", "queue_hurt")
	get_tree().call_group("fx_manager", "spawn_hurt", global_position)

	print("Jugador recibió %d de daño | Vida restante: %d/%d" % [amount, current_health, max_health])
	emit_signal("health_changed", current_health, max_health)

	if current_health <= 0:
		print("¡El jugador ha caído derrotado!")
		emit_signal("player_died")


## Llamado externamente (desde main.gd) al ocurrir un pulso BPM.
func shoot() -> void:
	var mouse_world: Vector2 = get_global_mouse_position()
	var dir: Vector2 = (mouse_world - global_position).normalized()

	if dir.is_zero_approx():
		dir = Vector2.UP

	emit_signal("fired", global_position, dir)


## Modula la intensidad del ShaderMaterial del aura reactiva con decaimiento suave (Tween).
##
## Concepto de Graficación (Unidades II y III):
##   - CPU a GPU: actualiza el uniform 'pulse_intensity' mediante set_shader_parameter().
##   - Decaimiento exponencial/cuadrático: interpolación temporal no lineal (Tween.TRANS_QUAD)
##     sincronizada con los pulsos musicales del BeatClock.
func pulse_aura(intensity: float = 1.0, duration: float = 0.22) -> void:
	if _aura_material == null:
		return

	if _aura_tween and _aura_tween.is_valid():
		_aura_tween.kill()

	_aura_material.set_shader_parameter("pulse_intensity", intensity)
	_aura_tween = create_tween()
	_aura_tween.tween_method(
		func(val: float): _aura_material.set_shader_parameter("pulse_intensity", val),
		intensity,
		0.0,
		duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
