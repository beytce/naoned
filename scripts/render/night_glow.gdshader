// Décor qui s'allume la nuit : éclairé comme le reste le jour, lumineux la nuit.
shader_type spatial;

uniform float night = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.84, 0.55);

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	EMISSION = warm * night * 1.6;
}
