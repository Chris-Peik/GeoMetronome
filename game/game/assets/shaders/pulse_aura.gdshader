shader_type canvas_item;

// ── Uniforms configurables y modulados externamente desde GDScript ─────────────
// Concepto Unidad II (Modelos de color):
// Vector cuatridimensional (R, G, B, A) con componentes en [0, 1].
// Durante el pulso musical, la emisión puede sobrepasar 1.0 para efecto de brillo.
uniform vec4 pulse_color : source_color = vec4(0.2, 0.85, 1.0, 1.0);

// Intensidad del pulso rítmico modulada dinámicamente con decaimiento suave (Tween).
uniform float pulse_intensity : hint_range(0.0, 2.5) = 0.0;

// Opacidad máxima para el cálculo de transparencia (Alpha Blending).
uniform float aura_alpha : hint_range(0.0, 1.0) = 0.8;

// Exponente de atenuación radial para el gradiente de borde (Fresnel 2D / Rim shading).
uniform float rim_exponent : hint_range(0.5, 4.0) = 1.8;


void fragment() {
	// ── 1. Espacio de coordenadas UV centrado en el origen del elemento ───────
	// Mapea UV de [0, 1] a [-1, 1], situando el centro del elemento en (0, 0).
	vec2 centered_uv = (UV - vec2(0.5)) * 2.0;
	float dist = length(centered_uv); // Distancia euclídea al centro

	// ── 2. Máscara perimetral suave (Antialiasing procedimental) ──────────────
	// Transición suave en el borde del radio unitario para evitar cortes duros.
	float circle_mask = smoothstep(1.0, 0.82, dist);

	// ── 3. Sombreado de borde radial (Rim Lighting 2D) ────────────────────────
	// El brillo base se concentra en la periferia del círculo (aro de energía).
	float ring = pow(dist, rim_exponent) * (0.5 + pulse_intensity * 1.5);

	// Resplandor interior que se intensifica transitoriamente con el pulso BPM.
	float center_glow = (1.0 - dist) * 0.35 * pulse_intensity;

	float combined_radiance = (ring + center_glow) * circle_mask;

	// ── 4. Modelo de color y transparencia (Alpha Blending) ──────────────────
	// Ganancia cromática: aumenta el valor de emisión multiplicando el tinte RGB.
	vec3 emission = pulse_color.rgb * (1.0 + pulse_intensity * 1.2);

	// Canal alfa dependiente de la luminosidad radial y la intensidad modulada.
	float alpha = clamp(combined_radiance * aura_alpha * (0.35 + pulse_intensity * 0.65), 0.0, 1.0);

	COLOR = vec4(emission, alpha);
}
