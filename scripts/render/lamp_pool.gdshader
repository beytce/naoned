// Halo doux au sol sous un réverbère (s'ajoute à la couleur du sol, seulement la nuit).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float night = 0.0;
uniform float strength = 1.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = 1.0 - smoothstep(0.0, 1.0, d);
	float k = strength;
	if (COLOR.g < 0.5) {
		// Reflet d'une lanterne dans l'eau : une traînée brisée par les vagues.
		float y = UV.y * 34.0;
		float band = sin(y + 1.6 * sin(TIME * 0.8 + UV.y * 11.0) + TIME * 1.1);
		k = 0.8 * smoothstep(-0.35, 0.75, band + 0.5 * a);
	}
	ALBEDO = vec3(1.0, 0.74, 0.42) * a * a * night * 1.05 * k;
}
