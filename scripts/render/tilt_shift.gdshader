// Effet maquette : flou de profondeur marqué en haut et en bas de l'écran (comme une photo de
// maquette prise de près), couleurs vives et chaudes, contraste doux, léger vignettage.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 1.0;

const vec2 TAPS[12] = vec2[](
	vec2(-0.326, -0.406), vec2(-0.840, -0.074), vec2(-0.696, 0.457), vec2(-0.203, 0.621),
	vec2(0.962, -0.195), vec2(0.473, -0.480), vec2(0.519, 0.767), vec2(0.185, -0.893),
	vec2(0.507, 0.064), vec2(0.896, 0.412), vec2(-0.322, -0.933), vec2(-0.792, -0.598)
);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_tex, uv).rgb;
	// Plus flou vers le haut (le lointain) que vers le bas.
	float dy = uv.y - 0.54;
	float band = smoothstep(0.12, 0.42, dy < 0.0 ? -dy * 1.15 : dy) * strength;
	if (band > 0.01) {
		// Rayon du flou proportionnel à la hauteur de l'écran (même rendu quelle que soit la résolution).
		vec2 texel = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0) * band * 5.5 / 720.0;
		vec3 sum = col;
		for (int i = 0; i < 12; i++) {
			sum += texture(screen_tex, uv + TAPS[i] * texel).rgb;
			sum += texture(screen_tex, uv - TAPS[i].yx * texel * 0.5).rgb;
		}
		col = sum / 25.0;
	}
	// Étalonnage : couleurs vives, contraste en S doux, ombres un peu bleutées, lumières chaudes.
	col = clamp(col, 0.0, 1.0);
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.22 * strength);
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col += (vec3(-0.01, 0.0, 0.02) * (1.0 - l) + vec3(0.016, 0.008, -0.01) * l) * strength;
	// Saturation plus forte sur les couleurs ternes (vibrance) que sur les couleurs déjà vives.
	float sat = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
	// … et les teintes déjà très vives (tuiles, pelouses, façades ocre au soleil) sont calmées.
	col = mix(vec3(l), col, 1.0 + (0.1 - 0.34 * sat * sat) * strength);
	float vig = smoothstep(1.15, 0.35, length(uv - 0.5));
	col *= mix(0.9, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
