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
// Toits qui s'effacent (étape 20) : ce qui passe entre la caméra et le joueur, au-dessus de lui,
// disparaît en pointillé autour de la ligne de vue (le joueur reste toujours visible).
uniform vec3 cut_target = vec3(0.0, -1000.0, 0.0);
uniform float cut_radius = 6.0;
// Niveau de la mer (Terrain.WATER) et sa petite houle : écume peinte à la ligne d'eau.
uniform float water_level = -0.55;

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
	// Vent : le feuillage (et les touffes d'herbe) se balance, d'autant plus qu'il est haut.
	int vp = int(UV.x + 0.5);
	float h = wpos.y - groundy;
	if (vp == 8 || (vp == 4 && wnrm.y < 0.85 && h < 1.5)) {
		float reach = vp == 8 ? clamp((h - 0.8) / 5.0, 0.0, 1.0) : clamp(h / 0.5, 0.0, 1.0) * 0.6;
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

// Seuil de tramage ordonné 4×4 (fondu sans transparence ni tri).
float bayer4(vec2 fc) {
	ivec2 q = ivec2(mod(fc, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	if (cut_target.y > -999.0) {
		vec3 cam = INV_VIEW_MATRIX[3].xyz;
		vec3 to_t = cut_target - cam;
		float len_t = length(to_t);
		vec3 dir = to_t / len_t;
		vec3 rel = wpos - cam;
		float along = dot(rel, dir);
		float above = wpos.y - (cut_target.y + 2.0);
		if (along < len_t - 1.0 && above > 0.0) {
			float perp = length(rel - dir * along);
			float k = smoothstep(cut_radius, cut_radius * 0.55, perp) * smoothstep(0.0, 0.8, above);
			if (k > bayer4(FRAGCOORD.xy)) {
				discard;
			}
		}
	}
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
		// Feuillage sculpté : écailles de feuilles (bosse claire, bord sombre), dessous à l'ombre.
		vec2 t = vec2(wpos.x + wpos.z * 0.6, wpos.y * 1.3 - wpos.z * 0.4) * 3.2;
		float d = scales(t);
		float l = noise(vec2(wpos.x + wpos.y, wpos.z - wpos.y) * 1.4);
		c *= mix(1.12, 0.66, smoothstep(0.18, 0.62, d)) * (0.86 + 0.24 * l);
		c *= mix(0.82, 1.06, clamp(wnrm.y * 0.5 + 0.5, 0.0, 1.0));
		rough = 0.5;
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
		bool ground = up > 0.5 && (p == 0 || p == 1 || p == 2 || p == 3 || p == 9 || p == 10);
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
	// Écume à la ligne d'eau : liseré blanc festonné qui monte et descend sur les quais, les rochers
	// et le sable, là où le décor entre dans la mer.
	float wl = water_level + 0.05 * sin(TIME * 1.3 + (wpos.x + wpos.z) * 0.35);
	float dh = wpos.y - wl;
	if (dh > -0.6 && dh < 0.5 && p != 8) {
		float lace = noise(vec2(wpos.x + wpos.z, TIME * 0.5) * 1.7);
		float band = 0.1 + 0.14 * lace + (up > 0.5 ? 0.35 : 0.0);
		float f = smoothstep(band, band * 0.4, abs(dh + 0.04));
		c = mix(c, vec3(0.97, 0.98, 1.0), f * 0.85);
		rough = mix(rough, 0.3, f);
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
