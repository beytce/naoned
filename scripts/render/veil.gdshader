// Ce qui devient transparent sans être du décor fusionné (Veil) : façade, porte, mur… Mêmes réglages que la matière
// d'origine (couleur, grain du reflet, lueur), plus une opacité. VEIL_DEPTH : la passe de profondeur, sans couleur.
shader_type spatial;
render_mode blend_mix, cull_back;

uniform vec4 tone : source_color = vec4(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 0.0;
uniform float painted = 0.0;
uniform float rough = 0.8;
uniform float shine = 0.5;
uniform float edge = 0.0;
uniform float veil = 1.0;
varying vec3 at;
#include "res://scripts/render/veil_near.gdshaderinc"

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
#ifdef VEIL_DEPTH
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
#else
	ALBEDO = tone.rgb * mix(vec3(1.0), COLOR.rgb, painted);
	ROUGHNESS = rough;
	SPECULAR = shine;
	RIM = edge;
	RIM_TINT = 0.5;
	EMISSION = glow * glow_power;
	ALPHA = tone.a * clear_near(veil, at, CAMERA_POSITION_WORLD);
#endif
}
