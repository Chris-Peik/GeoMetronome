## shooter_enemy.gd
## Script del enemigo rítmico tirador (Shooter Enemy).
##
## Conceptos de graficación por computadora aplicados:
##   - Unidad I (Geometría afín y cinemática 2D):
##     · Maniobra con distancia de seguridad (*Standoff steering*): calcula la distancia
##       euclídea hacia el objetivo. Si dist > preferred_distance avanza; si dist < min_distance
##       retrocede afínmente sobre el vector director normalizado.
##     · Rotación continua hacia el objetivo: look_at() orienta el cañón en coordenadas de mundo.
##   - Unidad III (Reloj rítmico y animación sincronizada por tiempo):
##     · Sincronización rítmica cuantizada con BeatClock: responde a on_beat(beat_index).
##       Dispara periódicamente si beat_index % shoot_interval_beats == 0.
##     · Animación por Tween: micro-retroceso de escala al disparar para retroalimentación visual.
class_name ShooterEnemy
extends CharacterBody2D

# ── Configuración exportable ──────────────────────────────────────────────────
## Rapidez de desplazamiento del tirador en px/s
@export var speed: float = 95.0

## Distancia ideal que intenta mantener respecto al jugador (px)
@export var preferred_distance: float = 340.0

## Distancia mínima: si el jugador se acerca más, el tirador retrocede
@export var min_distance: float = 200.0

## Salud máxima y actual del enemigo
@export var max_health: int = 40
var current_health: int = max_health

## Daño por contacto físico directo
@export var contact_damage: int = 10

## Intervalo de disparo en pulsos (beats) de la música (ej. cada 2 o 4 pulsos)
@export var shoot_interval_beats: int = 4

## Referencias al jugador y al contenedor de proyectiles
var target: Node2D = null
var projectile_container: Node2D = null

# ── Escenas precargadas ───────────────────────────────────────────────────────
const EnemyProjectileScene: PackedScene = preload("res://scenes/projectiles/enemy_projectile.tscn")

# ── Señales ───────────────────────────────────────────────────────────────────
signal enemy_died(enemy: ShooterEnemy)


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("rhythmic_shooters")
	# Capa 3: Enemies (bit 3 = valor 4)
	collision_layer = 4
	# Máscara: Capa 1 (Obstáculos = 1) + Capa 2 (Jugador = 2) + Capa 3 (Enemigos = 4) → valor 7
	collision_mask = 1 | 2 | 4
	current_health = max_health


func _physics_process(_delta: float) -> void:
	_handle_maneuver()


## Maniobra para colocarse a distancia óptima de disparo respecto al objetivo.
func _handle_maneuver() -> void:
	if target == null or not is_instance_valid(target):
		velocity = Vector2.ZERO
		return

	var diff: Vector2 = target.global_position - global_position
	var dist: float = diff.length()

	# Orientar el frente local (+X) hacia la posición del jugador
	look_at(target.global_position)

	if dist > preferred_distance:
		# Acercarse al jugador
		velocity = diff.normalized() * speed
	elif dist < min_distance:
		# Retroceder suavemente si el jugador está demasiado cerca
		velocity = -diff.normalized() * (speed * 0.75)
	else:
		# En rango óptimo de disparo: mantener posición
		velocity = Vector2.ZERO

	move_and_slide()

	# Evaluar colisiones físicas directas con el jugador
	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider != null and collider.is_in_group("player") and collider.has_method("take_damage"):
			collider.take_damage(contact_damage)


## Callback ejecutado en cada beat musical mediante get_tree().call_group().
func on_beat(beat_index: int) -> void:
	if beat_index % shoot_interval_beats == 0:
		_shoot()


## Instancia y dispara un proyectil enemigo en dirección al jugador.
func _shoot() -> void:
	if target == null or not is_instance_valid(target):
		return

	var dir: Vector2 = (target.global_position - global_position).normalized()
	if dir.is_zero_approx():
		dir = Vector2.RIGHT

	var proj: EnemyProjectile = EnemyProjectileScene.instantiate()
	var spawn_pos: Vector2 = global_position + dir * 18.0

	var container: Node = projectile_container if projectile_container != null else get_parent()
	container.add_child(proj)
	proj.init(spawn_pos, dir)

	# Micro-retroceso visual reactivo al disparo
	scale = Vector2(1.2, 1.2)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.12)


## Aplica daño recibido de proyectiles del jugador.
func take_damage(amount: int) -> void:
	if current_health <= 0:
		return

	current_health -= amount
	print("Tirador recibió %d de daño | Vida restante: %d/%d" % [amount, max(0, current_health), max_health])
	_flash_hit()

	if current_health <= 0:
		print("¡Tirador enemigo destruido!")
		emit_signal("enemy_died", self)
		queue_free()


## Retroalimentación visual de impacto: destello brillante.
func _flash_hit() -> void:
	modulate = Color(2.5, 2.5, 2.5, 1.0)
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)
