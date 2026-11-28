# Prototipo 2D de Supervivencia Rítmica

Videojuego 2D tipo *arcade* desarrollado en **Godot Engine 4.7** para la asignatura **Graficación por Computadora**. El prototipo integra en una sola escena jugable los fundamentos prácticos del curso: transformaciones afines 2D, generación procedural de obstáculos con restricciones espaciales, sombreado mediante *shaders*, sistemas de partículas, sincronización por tiempo musical (BPM) y trayectorias basadas en curvas de Bézier cúbicas.

## Integrante

* **Autor:** Christopher Dennis Núñez Ramírez
* **Asignatura:** Graficación por Computadora

## Tecnologías y herramientas

* **Motor gráfico:** Godot Engine 4.7
* **Lenguajes:** GDScript y Godot Shading Language (`.gdshader`)
* **Nodos y sistemas empleados:** `CharacterBody2D`, `Area2D`, `StaticBody2D`, `Camera2D`, `CanvasLayer`, `Polygon2D`, `CPUParticles2D`, `AudioStreamPlayer` y `Tween`
* **Arquitectura:** Comunicación desacoplada mediante señales, grupos y filtrado de colisiones por capas y máscaras

## Estructura del repositorio

* `game/game/`: Proyecto principal de Godot (escenas, scripts, *shaders* y recursos de audio).
* `docs/diagramas/`: Diagramas de arquitectura, orden de dibujo, flujo de señales BPM, máquina de estados y trayectoria Bézier.
* `docs/evidencias/`: Capturas de pantalla de la ejecución y depuración del prototipo.
* `docs/latex/`: Código fuente modular en LaTeX del documento técnico final.

## Instalación

1. Clona o descarga este repositorio en tu equipo.
2. Descarga e instala **Godot Engine 4.7**.
3. Abre el Gestor de Proyectos de Godot, selecciona **Importar** y elige el archivo `game/game/project.godot`.

No se requiere instalar dependencias ni complementos externos.

## Ejecución y controles

1. Con el proyecto abierto en Godot, pulsa `F5` para iniciar el juego desde el menú principal y presiona el botón de inicio para cargar la arena (`res://scenes/main/main.tscn`).
2. Si deseas probar directamente la escena de combate, abre `game/game/scenes/main/main.tscn` y pulsa `F6`.

| Acción | Control |
| :--- | :--- |
| Movimiento en 8 direcciones | `W`, `A`, `S`, `D` o flechas de dirección |
| Apuntar | Cursor del ratón |
| Disparar | Clic izquierdo |
| Reiniciar partida (en Victoria o Derrota) | `R`, `Enter`, `Espacio` o botón en pantalla |

## Evidencias visuales

### Diagramas de diseño

* [Arquitectura general](docs/diagramas/diagrama_08_01_arquitectura.png)
* [Orden de dibujo (Stack Z y CanvasLayer)](docs/diagramas/diagrama_08_02_stack_dibujo.png)
* [Flujo de señales BPM](docs/diagramas/diagrama_08_03_flujo_bpm.png)
* [Máquina de estados de partida](docs/diagramas/diagrama_08_04_maquina_estados.png)
* [Trayectoria Bézier cúbica y tangente](docs/diagramas/diagrama_08_05_trayectoria_bezier.png)

### Capturas de funcionamiento

#### Arena procedural y zona segura
![Arena generada con obstáculos y zona segura](docs/evidencias/figura_10_01_arena.png)

#### Interfaz (HUD) durante combate
![HUD en combate](docs/evidencias/figura_10_02_hud_combate.png)

#### Aura con shader y partículas reactivas al beat
![Aura y partículas rítmicas](docs/evidencias/figura_10_03_aura_particulas.png)

#### Jefe final y proyectiles con curvas Bézier
![Jefe final y arcos Bézier](docs/evidencias/figura_10_04_jefe_bezier.png)

#### Estado final y reinicio
![Pantalla de estado final](docs/evidencias/figura_10_05_estado_final.png)

#### Entidades y capas de colisión
![Entidades y colisiones](docs/evidencias/figura_10_06_entidades_colisiones.png)

#### Panel de salida y depuración en Godot 4.7
![Depurador sin errores](docs/evidencias/figura_10_07_depurador.png)

## Pruebas y validación

El funcionamiento del prototipo se validó mediante una matriz de 14 casos de prueba (`TC-01` a `TC-14`) que cubren límites de arena, generación procedural, colisiones por capas, sincronización BPM, patrones del jefe, transiciones de Victoria/Derrota y estabilidad de nodos en ejecución. El detalle de los casos y las correcciones aplicadas se encuentra documentado en la sección de pruebas del reporte técnico (`docs/latex/`).