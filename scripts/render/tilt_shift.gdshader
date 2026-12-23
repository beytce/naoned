// Photo de maquette (étape 33) : net au centre, flou doux vers le haut, le bas et les côtés, puis
// étalonnage franc (étape 35 : couleurs vives et propres, contraste net) et vignettage léger.
// Le flou suit le point de mise au point (le joueur) : lui et ce qui l'entoure restent nets.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// Force du flou choisie dans les options (0 : aucun).
uniform float blur = 1.0;
// Point de mise au point à l'écran (le joueur), 0…1 : la zone nette le suit.
uniform vec2 focus = vec2(0.5, 0.54);
// 0 le jour … 1 la nuit : les couleurs se calment, le contraste aussi.
uniform float night = 0.0;

// Dans une boutique (1) : la zone nette couvre toute la salle.
uniform float room = 0.0;

// Rendu du navigateur (1) : ses couleurs sont déjà plus dures, on les pousse moins.
uniform float soft = 0.0;

// Bandeau des armes ouvert (1) : tout l'écran se floute.
uniform float veil = 0.0;

const vec2 TAPS[16] = vec2[](
	vec2(0.177, 0.177), vec2(-0.424, 0.106), vec2(0.351, -0.429), vec2(0.057, 0.659),
	vec2(-0.541, -0.516), vec2(0.810, 0.177), vec2(-0.615, 0.644), vec2(0.103, -0.962),
	vec2(-0.25, 0.0), vec2(0.0, -0.32), vec2(0.45, 0.42), vec2(-0.92, 0.05),
	vec2(0.62, -0.62), vec2(-0.2, -0.75), vec2(0.45, 0.85), vec2(-0.75, -0.3)
);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = textureLod(screen_tex, uv, 0.0).rgb;
	float dy = uv.y - focus.y;
	float dx = abs(uv.x - focus.x);
	// Vers le haut (loin), le flou commence plus tôt et monte plus vite que vers le bas (étape 39).
	float up = smoothstep(mix(0.25, 0.42, room), mix(0.56, 0.85, room), -dy);
	float down = smoothstep(mix(0.3, 0.42, room), mix(0.72, 0.85, room), dy * mix(1.15, 1.35, room));
	float tall = max(up, down);
	float side = smoothstep(mix(0.4, 0.45, room), 0.7, dx) * 0.5;
	// Le joueur et ce qui l'entoure restent parfaitement nets.
	float band = clamp(length(vec2(tall, side)), 0.0, 1.0) * blur;
	band = max(band, veil);
	if (band > 0.01) {
		// Rayon proportionnel à la hauteur de l'écran (même rendu quelle que soit la résolution).
		float radius = band * 5.5 / 720.0;
		vec2 texel = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0) * radius;
		// Chaque prise lit une image déjà réduite : flou lisse, sans grain, en seize lectures.
		float lod = max(0.0, log2(radius / SCREEN_PIXEL_SIZE.y * 0.42));
		vec3 sum = vec3(0.0);
		float wsum = 0.0;
		for (int i = 0; i < 16; i++) {
			vec3 a = textureLod(screen_tex, uv + TAPS[i] * texel, lod).rgb;
			// Les points lumineux pèsent plus (ronds de lumière).
			float w = 1.0 + 3.0 * smoothstep(0.7, 1.0, dot(a, vec3(0.33)));
			sum += a * w;
			wsum += w;
		}
		col = mix(col, sum / wsum, smoothstep(0.0, 0.12, band));
	}
	col = clamp(col, 0.0, 1.0);
	// Étalonnage : contraste, un rien de bleu dans les ombres.
	col = mix(col, col * col * (3.0 - 2.0 * col), mix(mix(0.5, 0.2, night), 0.12, soft));
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 low = mix(vec3(0.0, 0.004, 0.014), vec3(0.0, 0.004, 0.024), night);
	col += low * pow(1.0 - l, 2.0) + vec3(0.012, 0.008, -0.004) * l * (1.0 - night * 0.6);
	// Couleurs franches : les teintes ternes gagnent un peu, celles qui crient sont calmées.
	float sat = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
	col = mix(vec3(l), col, mix(mix(1.24, 0.92, night), 0.9, soft) - 0.22 * sat * sat);
	float vig = smoothstep(1.05, 0.32, length((uv - 0.5) * vec2(1.0, 0.9)));
	col *= mix(vec3(0.8, 0.8, 0.84), vec3(1.0), vig);
	COLOR = vec4(col, 1.0);
}
