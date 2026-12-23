// Empreintes et flaques laissées au sol (étape 40, morceau 4). Chaque exemplaire porte sa naissance (INSTANCE_CUSTOM.x),
// sa durée (.y) et sa forme (.z : 0 semelle, 1 flaque) ; COLOR : ce par quoi le sol est multiplié, et sa force (.a).
// Multiplier plutôt que peindre : la trace reste juste au soleil comme à l'ombre. Rien n'est recalculé ensuite.
shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float now = 0.0;

varying flat vec4 who;
varying flat vec4 tint;

void vertex() {
	who = INSTANCE_CUSTOM;
	tint = COLOR;
}

float oval(vec2 p, vec2 at, vec2 r) {
	return length((p - at) / r);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float age = (now - who.x) / max(0.1, who.y);
	float fade = smoothstep(0.0, 0.02, age) * (1.0 - smoothstep(0.45, 1.0, age));
	float shape;
	float edge = 0.0;
	if (who.z < 0.5) {
		// Avant du pied large et rond, talon plus petit : une semelle de figurine.
		float d = min(oval(p, vec2(0.34, 0.0), vec2(0.6, 0.8)), oval(p, vec2(-0.5, 0.0), vec2(0.42, 0.56)));
		shape = 1.0 - smoothstep(0.78, 1.0, d);
		// Le bord du creux prend la lumière du côté opposé au soleil.
		edge = smoothstep(0.62, 0.85, d) * shape * step(0.0, -p.y);
	} else {
		float a = atan(p.y, p.x);
		float r = 0.74 + 0.1 * sin(a * 3.0 + who.x) + 0.06 * sin(a * 7.0 + who.x * 2.0);
		shape = 1.0 - smoothstep(r - 0.12, r, length(p) + 0.35 * age);
	}
	vec3 mark = mix(tint.rgb, vec3(1.14), edge * 0.8 * (1.0 - who.z));
	ALBEDO = mix(vec3(1.0), mark, clamp(shape * fade * tint.a, 0.0, 1.0));
}
