// Véhicules : figurine sculptée et peinte, satinée mais jamais vernie (étape 33). Une seule matière pour toute la voiture ; chaque sommet dit ce
// qu'il est (UV2.x : peinture, chrome, caoutchouc, phare…), sa couleur (COLOR) et son ombre (UV.y).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Ciel vu dans les reflets (suit l'heure) ; phares et feux allumés la nuit.
uniform vec3 sky : source_color = vec3(0.72, 0.84, 0.95);
uniform float night = 0.0;

varying flat float kind;
varying flat float weave;
varying vec3 local;
varying vec3 lnormal;
varying float ao;
varying float mask;

const float PAINT = 1.0;
const float TRIM = 2.0;
const float CHROME = 3.0;
const float RUBBER = 4.0;
const float CLOTH = 5.0;
const float LIGHT_FRONT = 6.0;
const float LIGHT_REAR = 7.0;
const float PLATE = 8.0;
const float RIBBED = 9.0;
const float CHECKER = 10.0;
const float WHEEL_RIM = 11.0;
const float TURN = 12.0;
const float STRAW = 13.0;
// Calandre : le motif est dessiné ici (UV2.y : 0 alvéoles, 1 maille fine, 2 lames, 3 barreaux, 4 pointes chromées).
const float GRILLE = 14.0;

bool is(float k) {
	return abs(kind - k) < 0.5;
}

void vertex() {
	kind = UV2.x;
	weave = UV2.y;
	local = VERTEX;
	lnormal = NORMAL;
	mask = UV.x;
	ao = UV.y;
}

float digit(vec2 p, float seed) {
	// Un caractère de plaque, suggéré : quelques barres.
	float a = fract(sin(seed * 12.9898) * 43758.5453);
	float b = fract(sin(seed * 78.233) * 43758.5453);
	float on = step(abs(p.x + 0.26), 0.12) * step(0.25, a + b);
	on = max(on, step(abs(p.x - 0.26), 0.12) * step(0.5, a + 0.5 * b));
	on = max(on, step(abs(p.y - 0.34), 0.13) * step(abs(p.x), 0.36));
	on = max(on, step(abs(p.y), 0.12) * step(abs(p.x), 0.36) * step(0.4, b));
	on = max(on, step(abs(p.y + 0.34), 0.13) * step(abs(p.x), 0.36) * step(0.35, a));
	return on * step(abs(p.x), 0.4) * step(abs(p.y), 0.48);
}

// Calandre vue de face (p en mètres) : 1 sur la nervure, 0 dans le trou ; se fond en gris au loin.
float grille(vec2 p) {
	float rib;
	float cell = weave < 0.5 ? 0.052 : 0.03;
	if (weave < 1.5) {
		vec2 q = p / cell;
		vec2 s = vec2(1.0, 1.7320508);
		vec2 a = mod(q, s) - s * 0.5;
		vec2 b = mod(q - s * 0.5, s) - s * 0.5;
		vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
		rib = smoothstep(0.36, 0.44, max(dot(g, vec2(0.5, 0.8660254)), g.x));
	} else if (weave < 2.5) {
		cell = 0.036;
		rib = smoothstep(0.55, 0.8, abs(fract(p.y / cell) * 2.0 - 1.0));
	} else if (weave < 3.5) {
		cell = 0.06;
		rib = smoothstep(0.62, 0.8, abs(fract(p.x / cell) * 2.0 - 1.0));
	} else {
		cell = 0.05;
		vec2 q = p / vec2(cell, cell * 0.62);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		q = abs(fract(q) - 0.5);
		rib = 1.0 - smoothstep(0.24, 0.34, q.x + q.y);
	}
	float far = clamp(fwidth(p.x + p.y) / cell * 1.6, 0.0, 1.0);
	return mix(rib, weave > 3.5 ? 0.22 : 0.4, far);
}

void fragment() {
	vec3 c = mix(COLOR.rgb, COLOR.rgb * COLOR.rgb, is(PAINT) || is(RIBBED) ? 0.62 : 0.3);
	float rough = 0.6;
	float gloss = 0.0;
	vec3 n = NORMAL;
	bool paint = is(PAINT) || is(RIBBED);
	if (paint) {
		if (mask > 0.5) {
			// Dessous de la tôle : garniture intérieure mate.
			c = mix(vec3(0.075, 0.07, 0.068), c, 0.18);
		} else {
			rough = 0.5;
			// Teintes profondes : le blanc devient crème, les couleurs vives se patinent.
			float grey = dot(c, vec3(0.3, 0.55, 0.15));
			c = mix(vec3(grey), c, 0.88) * vec3(0.86, 0.79, 0.68);
			gloss = 0.3;
			if (is(RIBBED)) {
				// Tôle ondulée : nervures en relief dans la lumière.
				float s = (abs(lnormal.y) > 0.6 ? local.z : local.y) * 62.8;
				float far = clamp(1.4 - fwidth(s) * 0.7, 0.0, 1.0);
				vec3 along = (VIEW_MATRIX * MODEL_MATRIX * vec4(abs(lnormal.y) > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), 0.0)).xyz;
				n = normalize(n + normalize(along) * cos(s) * 0.38 * far);
				c *= 0.93 + 0.07 * sin(s) * far;
			}
		}
	} else if (is(CHROME)) {
		rough = 0.34;
		gloss = 1.5;
	} else if (is(RUBBER)) {
		rough = 0.85;
	} else if (is(TRIM)) {
		rough = 0.5;
		gloss = 0.25;
	} else if (is(WHEEL_RIM)) {
		rough = 0.3;
		gloss = 0.6;
	} else if (is(LIGHT_FRONT) || is(LIGHT_REAR) || is(TURN)) {
		rough = 0.08;
		gloss = 1.6;
		// Verre strié.
		c *= 0.86 + 0.14 * sin(local.z * 260.0) * clamp(1.5 - fwidth(local.z) * 200.0, 0.0, 1.0);
	} else if (is(PLATE)) {
		rough = 0.35;
		gloss = 0.3;
		float x = -local.z * sign(lnormal.x) / 0.235;
		vec2 q = vec2(x * 4.9, mask * 2.0 - 1.0);
		float id = floor(q.x);
		float ink = digit(vec2(fract(q.x) - 0.5, q.y * 0.72), id + 3.0) * step(abs(q.x), 4.0);
		ink *= abs(id - 1.0) < 0.5 || abs(id + 2.0) < 0.5 ? 0.35 : 1.0;
		c = mix(c, vec3(0.03, 0.035, 0.05), ink * clamp(1.6 - fwidth(q.x) * 1.5, 0.35, 1.0));
		c = mix(c, vec3(0.03, 0.09, 0.42), step(0.87, abs(x)));
	} else if (is(CHECKER)) {
		vec2 q = floor(vec2(local.x, local.y) / 0.062 + 100.0);
		c = mix(c, vec3(0.012), step(0.5, mod(q.x + q.y, 2.0)));
		rough = 0.25;
		gloss = 0.7;
	} else if (is(GRILLE)) {
		float rib = grille(vec2(abs(local.z), local.y));
		c = mix(vec3(0.006, 0.006, 0.007), weave > 3.5 ? vec3(0.5, 0.51, 0.53) : vec3(0.1, 0.102, 0.11), rib);
		rough = 0.35;
		gloss = 0.7 * rib;
	} else if (is(STRAW)) {
		float w = sin(local.y * 190.0) * sin((local.x + local.z) * 150.0);
		c *= 0.82 + 0.22 * w * clamp(1.5 - fwidth(local.y) * 150.0, 0.0, 1.0);
		rough = 0.8;
	}
	float o = clamp(ao, 0.0, 1.0);
	c *= mix(c / max(max(c.r, max(c.g, c.b)), 0.001) * 0.3 + 0.25, vec3(1.0), smoothstep(0.08, 0.8, o));
	NORMAL = n;
	ALBEDO = is(CHROME) ? c * 0.45 : c;
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	AO = mix(0.5, 1.0, o);
	AO_LIGHT_AFFECT = 0.3;
	// Reflets : un ciel clair au-dessus d'un horizon net, comme sur un jouet verni.
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float up = smoothstep(-0.04, 0.16, r.y);
	vec3 env = mix(vec3(0.16, 0.14, 0.12) * max(sky.g, 0.1), sky * (0.75 + 0.5 * smoothstep(0.2, 0.9, r.y)), up);
	float f = 0.03 + 0.7 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
	if (is(CHROME)) {
		EMISSION = env * c * mix(0.55, 0.95, f) * (0.35 + 0.65 * o);
	} else {
		EMISSION = env * f * gloss * (0.3 + 0.7 * o);
	}
	if (night > 0.0 && (is(LIGHT_FRONT) || is(LIGHT_REAR))) {
		EMISSION += c * night * (is(LIGHT_FRONT) ? 2.0 : 1.5);
	}
}

// Même lumière enveloppante que les figurines, avec l'éclat net du vernis.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.25) / 1.25, 0.0, 1.0);
	wrap *= wrap * (3.0 - 2.0 * wrap) * 0.35 + 0.65;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float g = exp2(10.0 * (1.0 - ROUGHNESS) + 1.0);
	float k = is(CHROME) ? 1.0 : ((is(PAINT) || is(RIBBED)) && mask < 0.5 ? 0.35 : (ROUGHNESS < 0.4 ? 0.9 : 0.12));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(clamp(dot(NORMAL, h), 0.0, 1.0), g) * k * smoothstep(-0.05, 0.2, ndl) / PI;
}
