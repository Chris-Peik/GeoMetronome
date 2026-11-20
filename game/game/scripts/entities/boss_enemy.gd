class_name BossEnemy
extends CharacterBody2D

signal health_changed(current_health: int, max_health: int)
signal boss_died

@export var max_health: int = 300
@export var speed: float = 70.0
@export var contact_damage: int = 20
@export var preferred_distance: float = 340.0
@export var min_distance: float = 190.0
@export var arena_half_width: float = 760.0
@export var arena_half_height: float = 560.0
@export var volley_interval_beats: int = 4
@export var radial_bullet_count: int = 12
@export var fan_bullet_count: int = 7
@export var fan_spread_degrees: float = 70.0
@export var arc_bullet_count: int = 4
@export var projectile_damage: int = 12
@export var projectile_speed: float = 240.0
@export var arc_duration: float = 1.4

var current_health: int = max_health
var target: Node2D = null
var projectile_container: Node2D = null
var _pattern_step: int = 0
var _scale_tween: Tween = null
var _flash_tween: Tween = null

const EnemyProjectileScene: PackedScene = preload("res://scenes/projectiles/enemy_projectile.tscn")


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("rhythmic_shooters")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	current_health = max_health
	scale = Vector2(0.2, 0.2)
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().call_group("fx_manager", "spawn_hurt", global_position)


func _physics_process(_delta: float) -> void:
	_handle_maneuver()


func _handle_maneuver() -> void:
	if target == null or not is_instance_valid(target):
		velocity = Vector2.ZERO
		return

	var diff: Vector2 = target.global_position - global_position
	var dist: float = diff.length()
	look_at(target.global_position)

	if dist > preferred_distance:
		velocity = diff.normalized() * speed
	elif dist < min_distance:
		velocity = -diff.normalized() * (speed * 0.8)
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	position.x = clampf(position.x, -arena_half_width, arena_half_width)
	position.y = clampf(position.y, -arena_half_height, arena_half_height)

	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider != null and collider.is_in_group("player") and collider.has_method("take_damage"):
			collider.take_damage(contact_damage)
			break


func on_beat(beat_index: int) -> void:
	if beat_index <= 0 or beat_index % volley_interval_beats != 0:
		return

	_pattern_step += 1
	match _pattern_step % 3:
		1:
			_spawn_radial_volley()
		2:
			_spawn_fan_volley()
		0:
			_spawn_arc_volley()
	_pulse_body()


func _spawn_radial_volley() -> void:
	var count: int = maxi(1, radial_bullet_count)
	var phase: float = float(_pattern_step) * 0.17
	for i in range(count):
		var angle: float = TAU * float(i) / float(count) + phase
		_spawn_linear(Vector2.RIGHT.rotated(angle))


func _spawn_fan_volley() -> void:
	if target == null or not is_instance_valid(target):
		return

	var count: int = maxi(2, fan_bullet_count)
	var total_spread: float = deg_to_rad(fan_spread_degrees)
	var start_angle: float = (target.global_position - global_position).angle() - total_spread * 0.5
	var angle_step: float = total_spread / float(count - 1)
	for i in range(count):
		_spawn_linear(Vector2.RIGHT.rotated(start_angle + angle_step * float(i)))


func _spawn_arc_volley() -> void:
	if target == null or not is_instance_valid(target):
		return

	var to_player: Vector2 = target.global_position - global_position
	var distance: float = maxf(to_player.length(), 120.0)
	var base_dir: Vector2 = to_player.normalized()
	if base_dir.is_zero_approx():
		base_dir = Vector2.RIGHT
	var perp: Vector2 = Vector2(-base_dir.y, base_dir.x)
	var count: int = maxi(1, arc_bullet_count)

	for i in range(count):
		var offset: float = float(i) - float(count - 1) * 0.5
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var p0: Vector2 = global_position + base_dir * 44.0 + perp * (offset * 18.0)
		var p3: Vector2 = target.global_position + perp * (offset * 70.0)
		var p1: Vector2 = p0 + base_dir * (distance * 0.34) + perp * (offset * 48.0 + side * 90.0)
		var p2: Vector2 = p0 + base_dir * (distance * 0.68) + perp * (offset * 82.0 + side * 120.0)
		_spawn_bezier(p0, p1, p2, p3)


func _spawn_linear(direction: Vector2) -> void:
	var projectile: EnemyProjectile = EnemyProjectileScene.instantiate()
	var spawn_pos: Vector2 = global_position + direction * 46.0
	var container: Node = projectile_container if projectile_container != null else get_parent()
	container.add_child(projectile)
	projectile.speed = projectile_speed
	projectile.damage = projectile_damage
	projectile.init(spawn_pos, direction)


func _spawn_bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> void:
	var projectile: EnemyProjectile = EnemyProjectileScene.instantiate()
	var container: Node = projectile_container if projectile_container != null else get_parent()
	container.add_child(projectile)
	projectile.speed = projectile_speed
	projectile.damage = projectile_damage
	projectile.bezier_duration = arc_duration
	projectile.init_bezier(p0, p1, p2, p3)


func _pulse_body() -> void:
	if _scale_tween != null and _scale_tween.is_running():
		_scale_tween.kill()
	scale = Vector2(1.12, 1.12)
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func take_damage(amount: int) -> void:
	if current_health <= 0:
		return

	current_health = maxi(0, current_health - amount)
	emit_signal("health_changed", current_health, max_health)
	_flash_hit()

	if current_health <= 0:
		queue_free()
		emit_signal("boss_died")


func _flash_hit() -> void:
	if _flash_tween != null and _flash_tween.is_running():
		_flash_tween.kill()
	modulate = Color(2.5, 2.5, 2.5, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "modulate", Color.WHITE, 0.1)
