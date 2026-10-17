## bezier.gd
## Módulo matemático puro para curvas de Bézier cúbicas.
##
## Concepto de graficación (Unidad III): Curvas paramétricas de Bézier cúbicas.
## La curva se define por cuatro puntos de control P0, P1, P2, P3 y un
## parámetro t ∈ [0, 1] que recorre la curva de inicio a fin.
##
## Fórmula de Bernstein:
##   B(t) = (1-t)³·P0 + 3(1-t)²t·P1 + 3(1-t)t²·P2 + t³·P3
##
## Derivada (tangente/velocidad):
##   B'(t) = 3(1-t)²·(P1-P0) + 6(1-t)t·(P2-P1) + 3t²·(P3-P2)
class_name BezierMath

## Evalúa la posición B(t) sobre la curva Bézier cúbica definida por
## los puntos de control p0, p1, p2, p3 para el parámetro t ∈ [0, 1].
##
## Parámetros:
##   p0 (Vector2): Punto de inicio de la curva.
##   p1 (Vector2): Primer punto de control (tangente saliente desde p0).
##   p2 (Vector2): Segundo punto de control (tangente entrante hacia p3).
##   p3 (Vector2): Punto final de la curva.
##   t  (float):   Parámetro paramétrico, 0.0 = inicio, 1.0 = fin.
##
## Retorna:
##   Vector2: Posición interpolada sobre la curva.
static func cubic_bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	# Precalcular factores del polinomio de Bernstein de grado 3
	var mt: float = 1.0 - t          # (1 - t)
	var mt2: float = mt * mt         # (1 - t)²
	var mt3: float = mt2 * mt        # (1 - t)³
	var t2: float = t * t            # t²
	var t3: float = t2 * t           # t³

	# B(t) = (1-t)³·P0 + 3(1-t)²t·P1 + 3(1-t)t²·P2 + t³·P3
	return (mt3 * p0) + (3.0 * mt2 * t * p1) + (3.0 * mt * t2 * p2) + (t3 * p3)


## Evalúa la derivada B'(t) (vector tangente) de la curva Bézier cúbica.
##
## La derivada indica la dirección y velocidad instantánea del movimiento
## sobre la curva. Se usa para orientar el proyectil en cada fotograma:
##   rotation = B'(t).angle()
##
## Fórmula:
##   B'(t) = 3[(1-t)²·(P1-P0) + 2(1-t)t·(P2-P1) + t²·(P3-P2)]
##
## Parámetros:
##   p0, p1, p2, p3 (Vector2): Mismos puntos de control que cubic_bezier().
##   t  (float): Parámetro paramétrico en [0, 1].
##
## Retorna:
##   Vector2: Vector tangente (NO normalizado). Usar .normalized() o .angle()
##            para orientación; la magnitud indica la rapidez de recorrido.
static func cubic_bezier_derivative(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var mt: float = 1.0 - t          # (1 - t)
	var mt2: float = mt * mt         # (1 - t)²
	var t2: float = t * t            # t²

	# B'(t) = 3[(1-t)²(P1-P0) + 2(1-t)t(P2-P1) + t²(P3-P2)]
	return 3.0 * (mt2 * (p1 - p0) + 2.0 * mt * t * (p2 - p1) + t2 * (p3 - p2))
