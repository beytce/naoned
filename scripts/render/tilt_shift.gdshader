// Effet maquette discret : léger flou en haut et en bas de l'écran, contraste doux, léger vignettage.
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
	float band = smoothstep(0.26, 0.56, abs(uv.y - 0.52)) * strength;
	if (band > 0.01) {
		// Rayon du flou proportionnel à la hauteur de l'écran (même rendu quelle que soit la résolution).
		vec2 texel = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0) * band * 2.6 / 720.0;
		vec3 sum = col;
		for (int i = 0; i < 12; i++) {
			sum += texture(screen_tex, uv + TAPS[i] * texel).rgb;
		}
		col = sum / 13.0;
	}
	// Étalonnage : contraste en S léger, ombres à peine froides, lumières à peine chaudes.
	col = clamp(col, 0.0, 1.0);
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.3 * strength);
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col += (vec3(-0.006, 0.0, 0.012) * (1.0 - l) + vec3(0.018, 0.008, -0.012) * l) * strength;
	col = mix(vec3(l), col, 1.0 + 0.04 * strength);
	float vig = smoothstep(1.15, 0.35, length(uv - 0.5));
	col *= mix(0.9, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
