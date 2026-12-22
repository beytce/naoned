shader_type spatial;
render_mode specular_disabled, cull_back;
// La mer (étape 22) : une seule nappe pour toute la baie. De petites vagues douces, dessinées comme des
// coups de spatule clairs et foncés qui glissent lentement, et de larges nuances de fond.
// Passée deux fois en linéaire par le jeu : les surfaces transparentes ressortent trop claires sinon.
uniform vec3 deep : source_color = vec3(0.03, 0.37, 0.58);
uniform float strength = 1.0;
uniform float night = 0.0;
uniform float rain = 0.0;
varying vec3 wpos;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	// Vagues : deux trains croisés, déformés pour ne pas faire de lignes droites.
	vec2 q = p + 1.6 * vec2(noise(p * 0.16 + t * 0.05), noise(p * 0.16 + 7.0 - t * 0.04));
	float a = noise(vec2(q.x * 0.26, q.y * 0.9) + vec2(t * 0.10, t * 0.28));
	float b = noise(vec2(q.x * 0.34 + q.y * 0.2, q.y * 1.15) + vec2(-t * 0.14, t * 0.2) + 19.0);
	float w = a * b;
	float crest = smoothstep(0.42, 0.6, w);
	float hollow = 1.0 - smoothstep(0.05, 0.2, w);
	// Loin de la caméra, les vagues se fondent (pas de scintillement).
	float far = 1.0 - smoothstep(90.0, 190.0, length(VERTEX));
	float broad = noise(p * 0.018 + t * 0.01) - 0.5;
	vec3 c = deep * (1.0 + broad * 0.16);
	c = mix(c, deep * 1.5 + vec3(0.05), crest * 0.5 * strength * far);
	c *= 1.0 - hollow * 0.09 * strength * far;
	// La nuit, un bleu d'encre un peu gris ; le jour, un soupçon de vert.
	c = mix(c * vec3(1.0, 1.05, 0.9), vec3(dot(c, vec3(0.3, 0.45, 0.25))) * vec3(0.55, 0.85, 1.3), night * 0.7);
	// Scintillements de soleil : de petits points clairs qui s'allument et s'éteignent (jamais la nuit).
	vec2 sg = p * 2.5;
	float spot = 1.0 - smoothstep(0.08, 0.16, length(fract(sg) - 0.5));
	float sparkle = step(0.991, hash(floor(sg) + floor(t * 1.5))) * spot * (1.0 - night) * (1.0 - rain) * far;
	EMISSION = vec3(1.0, 0.97, 0.85) * sparkle * 0.7;
	ALBEDO = c;
	// Au large, le fond ne se voit plus du tout (le bord de la carte non plus).
	float open_sea = max(smoothstep(322.0, 334.0, p.y), max(smoothstep(856.0, 868.0, p.x), 1.0 - smoothstep(-238.0, -226.0, p.x)));
	ALPHA = mix(0.93, 1.0, open_sea);
	ROUGHNESS = 0.65;
}
