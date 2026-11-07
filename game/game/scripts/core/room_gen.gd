## room_gen.gd
## Generador procedural de obstáculos estáticos para la arena de juego.
##
## Responsabilidades:
##   · Generar entre MIN_OBSTACLES y MAX_OBSTACLES instancias de StaticBody2D
##     con CollisionShape2D (rectángulo) y Polygon2D (visual) dentro de la arena.
##   · Garantizar una zona segura sin obstáculos alrededor del origen (spawn del jugador).
##   · Evitar que los obstáculos se superpongan entre sí mediante validación de distancia.
##   · Usar una semilla (seed) para reproducibilidad: la misma semilla → misma arena.
##
## Concepto de graficación (Unidad I — Generación procedural y transformaciones):
##   Cada obstáculo es un rectángulo con posición y tamaño aleatorio controlados
##   por la semilla. Se aplican transformaciones afines (traslación + escalamiento)
##   al definir position, width y height de cada bloque en coordenadas de mundo.
##
## Algoritmo de validación de distancia (separación entre obstáculos y zona segura):
##   Para cada candidato de posición P_c:
##     1. dist_centro = |P_c| ≥ SAFE_RADIUS           → zona segura alrededor del jugador
##     2. ∀ P_i ya colocado: |P_c - P_i| ≥ MIN_SEP    → sin superposición
##   Si alguna condición falla, se descarta el candidato y se genera otro.
##   Se limita a MAX_ATTEMPTS intentos por obstáculo para evitar bucles infinitos.
class_name RoomGen
extends Node

# ─────────────────────────────────────────────────────────────────────────────
# Parámetros de la arena (deben coincidir con los de main.gd)
# ─────────────────────────────────────────────────────────────────────────────
const ARENA_HALF_W: float = 800.0
const ARENA_HALF_H: float = 600.0

# ─────────────────────────────────────────────────────────────────────────────
# Parámetros de generación — ajustables desde el Inspector
# ─────────────────────────────────────────────────────────────────────────────

## Semilla del generador pseudoaleatorio. Cambiar para obtener arena diferente.
@export var generation_seed: int = 42

## Número mínimo de obstáculos a generar.
@export var min_obstacles: int = 6

## Número máximo de obstáculos a generar.
@export var max_obstacles: int = 10

## Radio de la zona segura centrada en el origen (spawn del jugador).
## Ningún obstáculo aparecerá dentro de este círculo.
@export var safe_radius: float = 180.0

## Distancia mínima entre los centros de dos obstáculos cualesquiera.
## Evita que se superpongan o queden demasiado juntos.
@export var min_separation: float = 130.0

## Semiaristas de los obstáculos (px). Cada obstáculo es un rectángulo
## con half_w ∈ [OBS_MIN_HW, OBS_MAX_HW] y half_h ∈ [OBS_MIN_HH, OBS_MAX_HH].
@export var obs_min_half_w: float = 30.0
@export var obs_max_half_w: float = 90.0
@export var obs_min_half_h: float = 20.0
@export var obs_max_half_h: float = 70.0

## Máximo de intentos para colocar un obstáculo antes de rendirse.
## Previene bucles infinitos si la arena está muy llena.
@export var max_attempts: int = 60

# ─────────────────────────────────────────────────────────────────────────────
# Color visual de los obstáculos
# ─────────────────────────────────────────────────────────────────────────────
const OBS_COLOR: Color = Color(0.45, 0.30, 0.65, 1.0)   # violeta oscuro


# ─────────────────────────────────────────────────────────────────────────────
## Genera los obstáculos y los añade como hijos de `parent`.
##
## Parámetros:
##   parent (Node2D): Nodo al que se agregarán los StaticBody2D generados.
##                    Normalmente es un nodo contenedor "ObstacleRoot" en Main.
##
## Retorna:
##   int: Número de obstáculos efectivamente colocados.
func generate(parent: Node2D) -> int:
	# ── 1. Inicializar el generador con la semilla ────────────────────────────
	# RandomNumberGenerator es determinista: misma seed → misma secuencia.
	var rng := RandomNumberGenerator.new()
	rng.seed = generation_seed

	# ── 2. Determinar cuántos obstáculos colocar ─────────────────────────────
	var count: int = rng.randi_range(min_obstacles, max_obstacles)

	# ── 3. Lista de posiciones ya aceptadas (para validar separación) ─────────
	# Almacenamos el centro de cada obstáculo colocado.
	var placed_centers: Array[Vector2] = []

	var placed: int = 0  # contador de obstáculos realmente colocados

	# ── 4. Bucle de generación ────────────────────────────────────────────────
	for _i in range(count):
		var accepted: bool = false

		for _attempt in range(max_attempts):
			# ── 4a. Generar dimensiones aleatorias del obstáculo ──────────────
			var hw: float = rng.randf_range(obs_min_half_w, obs_max_half_w)
			var hh: float = rng.randf_range(obs_min_half_h, obs_max_half_h)

			# ── 4b. Generar posición candidata dentro de la arena ─────────────
			# Margen: el obstáculo debe caber completamente dentro de la arena.
			var margin_x: float = ARENA_HALF_W - hw - 10.0
			var margin_y: float = ARENA_HALF_H - hh - 10.0

			# Si los márgenes son negativos (arena demasiado pequeña) omitir
			if margin_x <= 0.0 or margin_y <= 0.0:
				continue

			var cx: float = rng.randf_range(-margin_x, margin_x)
			var cy: float = rng.randf_range(-margin_y, margin_y)
			var candidate: Vector2 = Vector2(cx, cy)

			# ── 4c. Validación 1: zona segura alrededor del jugador ───────────
			# Condición: distancia euclídea entre el candidato y el origen.
			# dist = √(cx² + cy²) ≥ safe_radius
			# Usamos length_squared para evitar la raíz cuadrada cuando es posible.
			# Comparamos: cx²+cy² ≥ safe_radius²
			if candidate.length_squared() < safe_radius * safe_radius:
				continue   # demasiado cerca del origen → descartar

			# ── 4d. Validación 2: separación mínima entre obstáculos ──────────
			# Para cada centro ya colocado P_i, comprobamos:
			#   |candidate - P_i|² ≥ min_separation²
			# Si alguno falla, descartamos el candidato.
			var too_close: bool = false
			for prev_center in placed_centers:
				var diff: Vector2 = candidate - prev_center
				if diff.length_squared() < min_separation * min_separation:
					too_close = true
					break

			if too_close:
				continue   # solapa con otro obstáculo → descartar

			# ── 4e. Candidato aceptado: crear el nodo ────────────────────────
			_create_obstacle(parent, candidate, hw, hh)
			placed_centers.append(candidate)
			placed += 1
			accepted = true
			break  # pasar al siguiente obstáculo

		# Si se agotaron los intentos sin éxito, simplemente se omite ese slot
		if not accepted:
			push_warning("RoomGen: no se pudo colocar el obstáculo %d tras %d intentos." % [_i, max_attempts])

	return placed


# ─────────────────────────────────────────────────────────────────────────────
## Construye un obstáculo estático y lo agrega a `parent`.
##
## Estructura del nodo generado en tiempo de ejecución:
##   StaticBody2D (posición = center)
##   ├─ CollisionShape2D  → RectangleShape2D (half_w × half_h)
##   └─ Polygon2D         → rectángulo con borde, mismo tamaño
##
## Parámetros:
##   parent (Node2D): Contenedor destino.
##   center (Vector2): Posición del centro en coordenadas de mundo.
##   hw     (float):   Semiancho del rectángulo (px).
##   hh     (float):   Semialtura del rectángulo (px).
func _create_obstacle(parent: Node2D, center: Vector2, hw: float, hh: float) -> void:
	# ── Nodo físico ───────────────────────────────────────────────────────────
	var body := StaticBody2D.new()
	body.position = center
	body.name = "Obstacle"
	# Capa 1 (world / obstáculos), sin máscara (objeto estático que no evalúa colisiones activas)
	body.collision_layer = 1
	body.collision_mask = 0

	# ── Forma de colisión ─────────────────────────────────────────────────────
	# RectangleShape2D usa semiancho/semialtura (igual que Godot internamente).
	var shape := RectangleShape2D.new()
	shape.size = Vector2(hw * 2.0, hh * 2.0)   # size = ancho total × alto total

	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)

	# ── Visual (Polygon2D en coordenadas locales del StaticBody2D) ────────────
	# Los vértices del rectángulo en coordenadas locales del body:
	#   (-hw, -hh) → (hw, -hh) → (hw, hh) → (-hw, hh)
	var poly := Polygon2D.new()
	poly.color = OBS_COLOR
	poly.polygon = PackedVector2Array([
		Vector2(-hw, -hh),
		Vector2( hw, -hh),
		Vector2( hw,  hh),
		Vector2(-hw,  hh),
	])
	body.add_child(poly)

	# ── Agregar al árbol ──────────────────────────────────────────────────────
	parent.add_child(body)
