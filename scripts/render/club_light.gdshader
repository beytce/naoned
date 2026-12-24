shader_type spatial;
// Lumières du Poulpe (étape 41, lot E) : faisceau d'un projecteur (0), sa tache sur la piste (1), éclat de la boule (2).
// Additif, sans ombre ni brouillard : rien n'est caché derrière.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tone : source_color = vec4(1.0);
uniform int kind = 0;
uniform float power = 0.6;

void fragment() {
	float a = 0.0;
	if (kind == 0) {
		// Dense près de la lampe, fondu vers le sol ; les bords s'effacent.
		float side = abs(dot(normalize(NORMAL), normalize(VIEW)));
		a = pow(side, 1.6) * mix(0.34, 0.03, smoothstep(0.0, 0.5, UV.y));
	} else if (kind == 1) {
		float d = length(UV - 0.5) * 2.0;
		a = 0.5 * (1.0 - smoothstep(0.35, 1.0, d));
	} else {
		vec2 q = abs(UV - 0.5) * 2.0;
		a = 0.55 * (1.0 - smoothstep(0.5, 1.0, max(q.x, q.y)));
	}
	ALBEDO = tone.rgb * a * power;
	ALPHA = 1.0;
}
