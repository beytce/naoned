// Décor fusionné : couleur par sommet + motif dessiné selon la position (dalles, pavés, bitume,
// herbe, tuiles, crépi, bois, feuillage), ombrage doux de figurine, lumières du soir.
// UV.x = motif (MeshKit.PATTERN), UV.y = 1 pour ce qui s'allume la nuit.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform float night = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.84, 0.55);

varying vec3 wpos;
varying vec3 wnrm;
varying float pat;
varying float glowf;
varying float groundy;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pat = UV.x;
	glowf = UV.y;
	groundy = UV2.x;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 c = COLOR.rgb;
	float rough = 0.85;
	int p = int(pat + 0.5);
	vec2 g = wpos.xz;
	float up = step(0.7, wnrm.y);
	float n = noise(g * 1.3) * 0.5 + noise(g * 4.0) * 0.3 + noise(g * 11.0) * 0.2;
	if (p == 1) {
		// Dalles de trottoir (75 cm), joints plus sombres, chaque dalle un peu différente.
		vec2 t = g / 0.75;
		vec2 f = fract(t);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float grout = 1.0 - smoothstep(0.025, 0.07, edge);
		c *= (0.95 + 0.08 * hash(floor(t))) * (1.0 - 0.2 * grout * up) * (0.97 + 0.06 * n);
	} else if (p == 2) {
		// Pavés en quinconce, bombés.
		vec2 t = g / 0.45;
		t.x += 0.5 * mod(floor(t.y), 2.0);
		float d = length((fract(t) - 0.5) * vec2(1.0, 1.1));
		float stone = 1.0 - smoothstep(0.3, 0.48, d);
		c *= mix(1.0, mix(0.78, 0.98 + 0.08 * hash(floor(t)), stone), up);
	} else if (p == 3) {
		// Bitume : grain fin et taches.
		c *= 0.92 + 0.1 * n + 0.06 * (hash(floor(g * 16.0)) - 0.5);
	} else if (p == 4) {
		// Herbe : deux verts mêlés, plus clair au soleil.
		c *= 0.82 + 0.32 * n;
		c = mix(c, c * vec3(1.1, 1.12, 0.82), noise(g * 0.5));
		rough = 0.95;
	} else if (p == 5) {
		// Tuiles : rangées en écailles.
		float row = wpos.y * 3.4;
		float f = fract(row);
		float h = hash(vec2(floor(row), floor((wpos.x + wpos.z) * 2.4 + floor(row) * 0.5)));
		c *= (0.84 + 0.16 * smoothstep(0.0, 0.3, f)) * (0.94 + 0.1 * h);
	} else if (p == 6) {
		// Crépi des façades.
		c *= 0.95 + 0.08 * noise(vec2(wpos.x + wpos.z, wpos.y) * 3.0) + 0.03 * (hash(floor(vec2(wpos.x + wpos.z, wpos.y) * 30.0)) - 0.5);
	} else if (p == 7) {
		// Bois : veines.
		c *= 0.9 + 0.14 * noise(vec2((wpos.x + wpos.z) * 0.8, wpos.y * 14.0));
	} else if (p == 9) {
		// Pierres de taille (murs de soutènement, quais) : assises décalées, joints creusés.
		vec2 t = vec2(wpos.x + wpos.z, wpos.y) / vec2(0.9, 0.45);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 f = fract(t);
		float edge = min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y));
		c *= (0.86 + 0.16 * hash(floor(t))) * mix(0.72, 1.0, smoothstep(0.02, 0.1, edge));
		if (up > 0.5) { c *= 0.96 + 0.08 * n; }
	} else if (p == 10) {
		// Marches d'escalier : nez de marche clair tous les 40 cm.
		float f = fract(wpos.y / 0.18);
		c *= mix(1.08, 0.86, smoothstep(0.0, 0.25, f)) * (0.96 + 0.06 * n);
	} else if (p == 8) {
		// Feuillage : touffes plus claires et plus sombres, dessous à l'ombre.
		float l = noise(vec2(wpos.x + wpos.y, wpos.z - wpos.y) * 2.6);
		c *= (0.72 + 0.42 * l) * mix(0.8, 1.05, clamp(wnrm.y * 0.5 + 0.5, 0.0, 1.0));
		rough = 0.95;
	}
	// Ombre douce au pied des murs (occlusion façon maquette).
	if (wnrm.y < 0.5) {
		c *= mix(0.75, 1.0, smoothstep(0.0, 1.0, wpos.y - groundy));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	// Liseré clair sur les bords (effet figurine), lumières du soir.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = warm * night * glowf * 1.6 + c * rim * 0.1;
}
