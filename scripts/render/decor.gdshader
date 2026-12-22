// Décor fusionné : couleur par sommet + motif dessiné selon la position (dalles, pavés, bitume,
// herbe, tuiles, crépi, bois, feuillage), lumières du soir.
// Direction artistique « maquette en pâte à modeler / jouet en plastique » : surfaces un peu
// bosselées (modelées à la main), lumière qui enveloppe les formes, reflet doux et large de
// plastique satiné, feuillage en écailles sculptées.
// UV.x = motif (MeshKit.PATTERN), UV.y = 1 pour ce qui s'allume la nuit.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform float night = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.84, 0.55);
// Météo (étape 18) : sol mouillé 0…1, pluie qui tombe 0…1, vent 0…1, couleur du ciel (reflets).
uniform float wetness = 0.0;
uniform float rain = 0.0;
uniform float wind = 0.0;
uniform vec3 sky_tint : source_color = vec3(0.6, 0.7, 0.8);

#ifdef CUTAWAY
// Trouée vers le joueur : les bâtiments entre la caméra et lui s'effacent en pointillé.
uniform vec3 cut_focus = vec3(0.0);
uniform vec3 cut_cam = vec3(0.0, 50.0, 0.0);
uniform float cut_radius = 0.0;
#endif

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
	// Exemplaires répétés (MultiMesh, UV2.y > 0) : le sol est celui de chacun.
	groundy = UV2.x + (UV2.y > 0.5 ? MODEL_MATRIX[3].y : 0.0);
	// Vent : le feuillage (et les touffes d'herbe) se balance, d'autant plus qu'il est haut.
	int vp = int(UV.x + 0.5);
	float h = wpos.y - groundy;
	if (vp == 8 || (vp == 4 && wnrm.y < 0.85 && h < 1.5)) {
		float reach = vp == 8 ? (UV2.y > 1.5 ? clamp(h / 1.3, 0.0, 1.0) * 0.8 : clamp((h - 0.8) / 5.0, 0.0, 1.0)) : clamp(h / 0.5, 0.0, 1.0) * 0.6;
		float ph = TIME * (1.1 + wind * 1.6) + wpos.x * 0.31 + wpos.z * 0.23;
		float sway = (sin(ph) + 0.45 * sin(ph * 2.3 + 1.7)) * (0.03 + 0.16 * wind) * reach;
		vec3 d = vec3(0.8, 0.0, 0.6) * sway;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz;
	}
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

// Relief modelé : petites bosses douces (pâte à modeler), en espace monde.
vec3 clay_bump(vec2 g, float freq, float k) {
	float e = 0.08;
	float h0 = noise(g * freq);
	float hx = noise((g + vec2(e, 0.0)) * freq);
	float hz = noise((g + vec2(0.0, e)) * freq);
	return vec3(-(hx - h0), 0.0, -(hz - h0)) * k / e;
}

// Écailles de feuillage sculptées : une bosse par feuille, bord plus sombre.
float scales(vec2 t) {
	vec2 cell = floor(t);
	vec2 f = fract(t);
	float best = 9.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 c = o + vec2(hash(cell + o), hash(cell + o + 17.3)) * 0.7 + 0.15;
			best = min(best, length((f - c) * vec2(1.0, 1.25)));
		}
	}
	return best;
}

void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && cut_radius > 0.05 && wpos.y > cut_focus.y + 1.3) {
		vec3 ax = cut_focus - cut_cam;
		float len = length(ax);
		ax /= len;
		vec3 v = wpos - cut_cam;
		float t = dot(v, ax);
		if (t < len - 0.8) {
			float d = length(v - ax * t) / (cut_radius * t / len);
			if (d < 1.0) {
				// Trame régulière 4 × 4 : fondu sans transparence réelle.
				ivec2 q = ivec2(FRAGCOORD.xy) % 4;
				float bayer[16] = float[](0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34);
				if (smoothstep(0.6, 1.0, d) < bayer[q.y * 4 + q.x]) { discard; }
			}
		}
	}
#endif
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
		// Herbe : plaques de vert tendre et de vert profond, fins brins plus clairs.
		c *= 0.84 + 0.3 * n;
		c = mix(c, c * vec3(1.12, 1.12, 0.78), smoothstep(0.35, 0.75, noise(g * 0.45)));
		c *= 0.96 + 0.1 * hash(floor(g * 9.0));
		rough = 0.7;
	} else if (p == 5) {
		// Tuiles canal : rangs dans la pente, demi-tuiles bombées côte à côte, teintes mêlées.
		vec2 along = wnrm.y > 0.98 ? vec2(1.0, 0.0) : normalize(vec2(-wnrm.z, wnrm.x));
		float u = dot(g, along) / 0.34;
		float row = wpos.y / max(0.18, sqrt(1.0 - wnrm.y * wnrm.y)) / 0.55;
		float f = fract(row);
		float round_t = sin(fract(u) * 3.14159);
		float h = hash(vec2(floor(row), floor(u)));
		if (c.b > c.r) {
			// Ardoises : petites écailles plates en quinconce.
			float e = abs(fract(u * 1.3 + 0.5 * mod(floor(row * 2.0), 2.0)) - 0.5) * 2.0;
			round_t = 0.8 - 0.35 * smoothstep(0.86, 0.98, e);
			f = fract(row * 2.0);
			h = hash(vec2(floor(row * 2.0), floor(u * 1.3 + 0.5 * mod(floor(row * 2.0), 2.0))));
		}
		c *= (0.72 + 0.34 * round_t) * (0.86 + 0.14 * smoothstep(0.0, 0.25, f)) * (0.86 + 0.26 * h);
		c = mix(c, c * vec3(1.1, 1.22, 1.3), step(0.8, hash(vec2(floor(u), floor(row) + 9.0))) * 0.5);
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
		// Feuillage sculpté : écailles de feuilles (bosse claire, bord sombre), dessous à l'ombre.
		vec2 t = vec2(wpos.x + wpos.z * 0.6, wpos.y * 1.3 - wpos.z * 0.4) * 3.2;
		float d = scales(t);
		float l = noise(vec2(wpos.x + wpos.y, wpos.z - wpos.y) * 1.4);
		c *= mix(1.12, 0.66, smoothstep(0.18, 0.62, d)) * (0.86 + 0.24 * l);
		c *= mix(0.82, 1.06, clamp(wnrm.y * 0.5 + 0.5, 0.0, 1.0));
		rough = 0.5;
	} else if (p == 11) {
		// Gravier stabilisé : grain fin, quelques cailloux clairs.
		float g1 = hash(floor(g * 14.0));
		c *= 0.9 + 0.14 * n + 0.08 * (g1 - 0.5);
		c = mix(c, c * 1.18, step(0.93, g1));
	} else if (p == 12) {
		// Terre de jardin : mottes sombres.
		c *= 0.78 + 0.4 * noise(g * 5.0) + 0.08 * (hash(floor(g * 12.0)) - 0.5);
	} else if (p == 13) {
		// Tomettes : carreaux de terre cuite de 30 cm.
		vec2 t = g / 0.32;
		vec2 f = fract(t);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		c *= (0.88 + 0.2 * hash(floor(t))) * mix(0.78, 1.0, smoothstep(0.03, 0.09, edge));
	} else if (p == 14) {
		// Béton : grandes dalles, joints fins, taches d'usage.
		vec2 f = fract(g / 3.0);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		c *= (0.88 + 0.14 * n) * mix(0.82, 1.0, smoothstep(0.004, 0.016, edge));
		c *= 1.0 - 0.1 * smoothstep(0.6, 0.8, noise(g * 0.35));
	} else if (p == 15) {
		// Tôle ondulée : nervures verticales (murs) ou dans la pente (toits).
		float a = abs(wnrm.x) > abs(wnrm.z) ? wpos.z : wpos.x;
		c *= 0.86 + 0.16 * smoothstep(-0.6, 0.6, sin(a * 18.0));
		c *= 0.96 + 0.06 * noise(vec2(wpos.x + wpos.z, wpos.y) * 0.8);
	} else if (p == 16) {
		// Brique : assises de 12 cm, joints clairs.
		vec2 t = vec2(wpos.x + wpos.z, wpos.y) / vec2(0.5, 0.17);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 f = fract(t);
		float edge = min(min(f.x, 1.0 - f.x) * 2.6, min(f.y, 1.0 - f.y));
		c *= 0.84 + 0.24 * hash(floor(t));
		c = mix(mix(c, vec3(0.62, 0.55, 0.47), 0.45), c, smoothstep(0.06, 0.16, edge));
	}
	// Ombre douce au pied des murs (occlusion façon maquette).
	if (wnrm.y < 0.5) {
		c *= mix(0.75, 1.0, smoothstep(0.0, 1.0, wpos.y - groundy));
	}
	// Pâte à modeler : les grandes surfaces sont légèrement bosselées.
	if (p == 4 || p == 6 || p == 9) {
		vec2 bg = up > 0.5 ? g : vec2(wpos.x + wpos.z, wpos.y);
		vec3 b = clay_bump(bg, p == 4 ? 1.6 : 2.2, p == 4 ? 0.22 : 0.12);
		if (up < 0.5) { b = vec3(b.x, b.z, 0.0); }
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(b, 0.0)).xyz);
	}
	if (p == 0 || p == 5 || p == 6 || p == 7) {
		rough = min(rough, p == 6 ? 0.78 : (p == 5 ? 0.74 : 0.55));
	}
	// Pluie : le sol, les escaliers et les toits foncent et brillent ; des flaques se forment au sol
	// (elles reflètent le ciel), la pluie y dessine des ronds ; les murs se marbrent un peu.
	float puddle = 0.0;
	if (wetness > 0.001) {
		bool ground = up > 0.5 && (p == 0 || p == 1 || p == 2 || p == 3 || p == 9 || p == 10 || p >= 11);
		if (ground || p == 5) {
			c *= mix(1.0, 0.62, wetness);
			rough = mix(rough, 0.16, wetness);
		} else if (up < 0.5 && (p == 6 || p == 9)) {
			c *= mix(1.0, 0.86 + 0.08 * noise(vec2(wpos.x + wpos.z, wpos.y * 0.2) * 3.0), wetness);
		} else if (p == 4 || p == 8) {
			c *= mix(1.0, 0.85, wetness);
		}
		if (ground && p != 10) {
			float m = noise(g * 0.16) * 0.7 + noise(g * 0.9) * 0.3;
			puddle = smoothstep(0.6, 0.66, m - 0.18 * (1.0 - wetness)) * smoothstep(0.35, 0.9, wetness);
			if (puddle > 0.0) {
				c = mix(c, c * 0.5, puddle);
				rough = mix(rough, 0.03, puddle);
				if (rain > 0.01) {
					// Ronds de gouttes : anneaux qui s'élargissent, cellule par cellule.
					vec2 cell = floor(g * 2.5);
					float tt = fract(TIME * 0.9 + hash(cell) * 7.0);
					vec2 cc = (cell + vec2(hash(cell + 3.1), hash(cell + 5.7))) / 2.5;
					float r = length(g - cc);
					float ring = smoothstep(0.03, 0.0, abs(r - tt * 0.32)) * (1.0 - tt) * rain;
					c += vec3(0.25) * ring * puddle;
				}
			}
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	// Liseré clair sur les bords (effet figurine), lumières du soir.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = warm * night * glowf * 1.6 + c * rim * 0.12;
	// Reflet du ciel dans les flaques et sur le sol mouillé (sans réflexion réelle : un voile du ciel).
	if (wetness > 0.001 && up > 0.5) {
		float fres = 0.35 + 0.65 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		EMISSION += sky_tint * fres * (puddle * 0.55 + wetness * 0.06) * (1.0 - night * 0.7);
	}
}

// Lumière de jouet : elle enveloppe les formes (pas de bord dur entre ombre et lumière) et laisse
// un reflet large et doux, comme sur du plastique satiné ou de la pâte à modeler vernie.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.28) / 1.28, 0.0, 1.0);
	wrap = wrap * wrap * (3.0 - 2.0 * wrap);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float gloss = mix(48.0, 6.0, ROUGHNESS);
	float shine = (1.0 - ROUGHNESS) * 0.4;
	float sp = pow(clamp(dot(NORMAL, h), 0.0, 1.0), gloss) * shine * smoothstep(-0.1, 0.3, ndl);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sp / PI;
}
