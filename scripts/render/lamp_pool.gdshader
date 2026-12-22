// Halo doux au sol sous un réverbère (s'ajoute à la couleur du sol, seulement la nuit).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float night = 0.0;
uniform float strength = 1.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = 1.0 - smoothstep(0.0, 1.0, d);
	ALBEDO = vec3(1.0, 0.74, 0.42) * a * a * night * 1.05 * strength;
}
