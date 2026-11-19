shader_type canvas_item;

// ── Uniforms configurables y modulados externamente desde GDScript ─────────────
// Concepto Unidad II (Modelos de color): vector RGBA con componentes en [0, 1].
uniform vec4 pulse_color : source_color = vec4(0.2, 0.85, 1.0, 1.0);

// Intensidad del pulso rítmico modulada con decaimiento suave (Tween).
uniform float pulse_intensity : hint_range(0.0, 2.5) = 0.0;

// Opacidad máxima del anillo (Alpha Blending).
uniform float aura_alpha : hint_range(0.0, 1.0) = 0.8;

// Exponente de atenuación radial para el borde (Rim Lighting 2D).
uniform float rim_exponent : hint_range(0.5, 4.0) = 1.8;

// cos(22.5°): en un octágono regular el punto medio de cada arista está a esta
// distancia del centro, así que permite normalizar el borde a radio 1.0.
const float OCTAGON_EDGE_COS = 0.92388;


void fragment() {
	// ── 1. Radio normalizado en el espacio UV del Polygon2D ───────────────────
	// UV [0, 1] se centra en [-1, 1]; al dividir entre cos(22.5°) el perímetro
	// del octágono queda a radio 1.0 y no aparecen zonas más tenues en las aristas.
	vec2 centered_uv = (UV - vec2(0.5)) * 2.0;
	float dist = length(centered_uv) / OCTAGON_EDGE_COS;

	// ── 2. Máscara anular (antialiasing procedimental) ────────────────────────
	// El centro queda oculto tras la nave y el exterior se desvanece sin cortes.
	float inner_fade = smoothstep(0.48, 0.64, dist);
	float outer_fade = 1.0 - smoothstep(0.88, 1.0, dist);
	float ring_mask = inner_fade * outer_fade;

	// ── 3. Rim Lighting 2D con base visible en reposo ─────────────────────────
	// 0.28 sostiene el halo sin pulsos; el rim crece hacia la periferia y el
	// BeatClock aporta la ganancia en cada beat y half-beat.
	float rim = pow(dist, rim_exponent);
	float gain = 0.35 + pulse_intensity * 0.65;
	float alpha = clamp(ring_mask * (0.28 + rim * gain) * aura_alpha, 0.0, 1.0);

	// ── 4. Modelo de color y transparencia ────────────────────────────────────
	// Ganancia cromática moderada: realza el pulso sin saturar el canal RGB.
	vec3 emission = pulse_color.rgb * (1.0 + pulse_intensity * 0.25);
	COLOR = vec4(emission, alpha);
}
