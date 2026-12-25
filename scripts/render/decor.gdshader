// Décor fusionné : couleur par sommet + motif dessiné selon la position (dalles, pavés, bitume,
// herbe, tuiles, crépi, bois, feuillage), lumières du soir.
// Direction artistique « maquette en pâte à modeler / jouet en plastique » : surfaces un peu
// bosselées (modelées à la main), lumière qui enveloppe les formes, reflet doux et large de
// plastique satiné, feuillage en écailles sculptées.
// UV.x = motif (MeshKit.PATTERN), UV.y = 1 pour ce qui s'allume la nuit.
// Sols détaillés (motifs 3, 4 et 11 et plus) : UV.y, UV2.x, UV2.y = repères de la surface (le long de la
// rue, en travers…, voir CityBuilder._coords), COLOR.a = distance au mur ou au bord de la chaussée.
// Chaque sol a sa fonction : elle donne la couleur et une hauteur h, dont on tire le relief.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform float night = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.72, 0.38);
// Météo (étape 18) : sol mouillé 0…1, pluie qui tombe 0…1, vent 0…1, couleur du ciel (reflets).
uniform float wetness = 0.0;
// Qualité basse : les tuiles sculptées sont cachées, la pente du dessous reprend leur couleur.
uniform float bare_roofs = 0.0;
uniform float rain = 0.0;
uniform float wind = 0.0;
// Pas et roues dans l'herbe (GroundTouch) : x, z, rayon, force.
uniform vec4 treads[6];
uniform int tread_count = 0;
uniform vec3 sky_tint : source_color = vec3(0.6, 0.7, 0.8);
// Niveau de la mer (Terrain.WATER) et sa petite houle : écume peinte à la ligne d'eau.
uniform float water_level = -0.55;

#ifdef CUTAWAY
// Trouée vers le joueur : le feuillage entre la caméra et lui s'efface en pointillé (les maisons deviennent transparentes).
uniform vec3 cut_focus = vec3(0.0);
uniform vec3 cut_cam = vec3(0.0, 50.0, 0.0);
uniform float cut_radius = 0.0;
#endif
// Trame des sols (tools/make_ground_noise.gd) : r, g = taches douces, b = fissures, a = grain.
uniform sampler2D ground_tex : repeat_enable, filter_linear_mipmap;

// Part effacée de chaque maison (HouseVeil), une case par maison : 0 pleine … 1 invisible. Une maison qui s'efface
// quitte le décor plein ; elle est redessinée à part, transparente (VEIL), après être passée dans la profondeur
// (VEIL_DEPTH) : on n'en voit que la peau, jamais les cloisons ni les murs du fond.
uniform sampler2D houses : filter_nearest, repeat_disable, hint_default_black;
#ifdef VEIL
// Ce qui se voit d'un objet seul (Veil) ; négatif : le maillage d'un carreau, chaque maison a sa part.
uniform float veil = -1.0;
varying flat float shown;
#include "res://scripts/render/veil_near.gdshaderinc"
#endif

varying vec3 wpos;
varying vec3 wnrm;
varying float pat;
varying float glowf;
varying float groundy;
varying vec3 at;
varying float near;
varying flat int numbered;

void vertex() {
	int house = int(round(abs(CUSTOM0.x)));
	numbered = house;
	float faded = house > 0 ? texelFetch(houses, ivec2(house % 64, house / 64), 0).r : 0.0;
#ifdef VEIL
	shown = veil >= 0.0 ? veil : 1.0 - faded;
	if (veil < 0.0 && faded < 0.001) { VERTEX = vec3(0.0); }
#else
	// (Son ombre reste : la rue ne s'éclaire pas d'un coup.)
	if (faded > 0.001 && !IN_SHADOW_PASS) { VERTEX = vec3(0.0); }
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pat = UV.x;
	glowf = UV.y;
	// Exemplaires répétés (MultiMesh, UV2.y > 0) : le sol est celui de chacun.
	groundy = UV2.x + (UV2.y > 0.5 ? MODEL_MATRIX[3].y : 0.0);
	at = vec3(UV.y, UV2);
	near = COLOR.a;
	// Vent : le feuillage (et les touffes d'herbe) se balance, d'autant plus qu'il est haut.
	int vp = int(UV.x + 0.5);
	float h = wpos.y - groundy;
	if (vp == 8 || vp == 39 || (vp == 4 && wnrm.y < 0.85 && h < 1.5)) {
		float reach = vp == 8 ? (UV2.y > 1.5 ? clamp(h / 1.3, 0.0, 1.0) * 0.8 : clamp((h - 0.8) / 5.0, 0.0, 1.0)) : clamp(h / 0.5, 0.0, 1.0) * (vp == 39 ? 1.1 : 0.6);
		float ph = TIME * (1.1 + wind * 1.6) + wpos.x * 0.31 + wpos.z * 0.23;
		float sway = (sin(ph) + 0.45 * sin(ph * 2.3 + 1.7)) * (0.03 + 0.16 * wind) * reach;
		vec3 d = vec3(0.8, 0.0, 0.6) * sway;
		if (vp != 8 || UV2.y > 1.5) {
			for (int i = 0; i < tread_count; i++) {
				vec2 away = wpos.xz - treads[i].xy;
				float gap = length(away);
				if (gap < treads[i].z) {
					float q = 1.0 - gap / treads[i].z;
					q = q * q * (3.0 - 2.0 * q) * treads[i].w;
					float tall = clamp(h, 0.0, 1.2);
					d.xz += away / max(gap, 0.05) * q * 0.7 * tall;
					d.y -= q * 0.55 * tall;
				}
			}
		}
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

// Écailles en rangs qui se recouvrent, comme des tuiles rondes, réparties autour d'une forme bombée
// (la normale donne la place : haut-bas = le rang, tour = la feuille). x : relief, y : tirage par feuille.
vec2 leaf_rows(vec3 n) {
	float phi = acos(clamp(n.y, -1.0, 1.0)) / PI * 13.0;
	float turn = atan(n.z, n.x) / TAU;
	vec2 best = vec2(0.0);
	// La feuille du rang du dessus recouvre celle du dessous : on regarde deux rangs.
	for (int i = 0; i < 2; i++) {
		float row = floor(phi) - float(i);
		float cols = max(5.0, floor(26.0 * sin(clamp((row + 0.8) / 13.0, 0.03, 0.97) * PI)));
		float u = turn * cols + 0.5 * mod(row, 2.0);
		float k = hash(vec2(mod(floor(u), cols), row));
		vec2 f = vec2(fract(u) - 0.5, phi - row);
		// Bout arrondi, un peu pointu.
		float tip = 1.28 + 0.24 * (k - 0.5) - 2.3 * f.x * f.x - 0.35 * abs(f.x);
		if (f.y < tip) {
			best = vec2(0.25 + 0.75 * smoothstep(0.0, 1.2, f.y) - 0.5 * f.x * f.x - 0.5 * smoothstep(tip - 0.12, tip, f.y), k);
		}
	}
	return best;
}

// ———————————————————————— Les sols ————————————————————————

// Trame lue au bon niveau de détail (px : taille d'un pixel au sol, en mètres), sans dépendre des
// dérivées : on peut l'appeler dans un « if ».
vec4 tex(vec2 uv, float freq, float px) {
	return textureLod(ground_tex, uv * freq, max(0.0, log2(max(px * freq * 256.0, 1e-4))));
}

// Taches contrastées : 0 → 1 autour de t.
float blot(float v, float t, float soft) {
	return smoothstep(t - soft, t + soft, v);
}

// Pierre arrondie : distance au bord (positive dedans, en mètres), f = position dans la case (m),
// size = taille de la case, r = rayon des coins, gap = demi-joint.
float stone(vec2 f, vec2 size, float r, float gap) {
	vec2 q = abs(f - size * 0.5) - (size * 0.5 - gap - r);
	return r - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0);
}

// Teinte de pierre : gris bleuté, crème, rosé, ocre — chaque pierre tire la sienne.
vec3 stone_tint(float h) {
	vec3 t = mix(vec3(0.93, 0.97, 1.04), vec3(1.03, 1.0, 0.95), smoothstep(0.0, 0.45, h));
	t = mix(t, vec3(1.05, 0.96, 0.92), smoothstep(0.62, 0.85, h));
	return mix(t, vec3(0.87, 0.87, 0.89), smoothstep(0.9, 0.97, h));
}

// Part gardée des motifs détaillés de sol (étape 20 bis) : 1 = tout, 0 = aplat.
const float SIMPLE = 0.48;
// Usure (fissures, rustines, dalles cassées) : aucune depuis l'étape 35, la ville est un jouet propre.
const float WORN = 0.0;

const vec3 MOSS = vec3(0.13, 0.2, 0.05);
const vec3 EARTH = vec3(0.24, 0.16, 0.09);
const vec3 TAR = vec3(0.055, 0.055, 0.062);

// Joint entre les pierres : sombre, un peu de terre, de la mousse là où m est grand.
vec3 grout(vec3 c, float m) {
	return mix(c * vec3(0.55, 0.52, 0.5), MOSS * 1.3, m * 0.6);
}

// Trottoir : dalles posées dans le sens de la rue, chacune sa teinte, son inclinaison ; certaines
// remplacées, fendues ; crasse et mousse au pied des murs.
void ground_sidewalk(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.21, px);
	vec4 fine = tex(g, 0.7, px);
	vec2 size = vec2(1.02, 0.68);
	vec2 p = vec2(at.x, at.y - 0.28);
	float row = floor(p.y / size.y);
	p.x += size.x * (0.5 * mod(row, 2.0) + 0.12 * hash(vec2(row, 4.0)));
	vec2 id = vec2(floor(p.x / size.x), row);
	vec2 f = p - id * size;
	float k = hash(id);
	float k2 = hash(id + 31.7);
	float d = stone(f, size, 0.07, 0.022);
	float on = smoothstep(-px * 0.5, 0.02 + px, d);
	float wall = 1.0 - near;
	vec3 slab = c * stone_tint(k) * (0.86 + 0.22 * k2) * (0.9 + 0.2 * mid.g) * (0.95 + 0.1 * fine.a);
	h += 0.03 * smoothstep(0.0, 0.1, d) + 0.05 * dot(f / size - 0.5, vec2(k - 0.5, k2 - 0.5)) + 0.008 * fine.r;
	if (k2 > 0.93) {
		// Dalle remplacée : ciment gris, plus basse.
		slab = mix(slab, vec3(0.46, 0.44, 0.4) * (0.85 + 0.25 * fine.g), 0.7);
	} else if (k > 0.86 && WORN > 0.0) {
		// Dalle fendue.
		float line = abs(dot(f - size * 0.5, normalize(vec2(k2 - 0.45, 0.7))) + 0.12 * (mid.a - 0.5) + 0.1 * (fine.r - 0.5));
		float crack = 1.0 - smoothstep(0.006, 0.02 + px, line);
		slab *= 1.0 - 0.45 * crack;
		h -= 0.02 * crack;
	}
	float moss = blot(mid.r + 0.5 * wall, 0.72, 0.12);
	c = mix(grout(c, moss), slab, on);
	// Salissures : grandes coulures ternes, crasse contre les murs, usure claire au milieu.
	c *= 1.0 - 0.07 * blot(big.r, 0.56, 0.14);
	c *= 1.0 - 0.4 * pow(wall, 3.0) * (0.6 + 0.8 * mid.g);
	c = mix(c, MOSS * 1.3, blot(mid.r + 0.9 * wall * wall, 1.12, 0.1) * 0.55);
	rough = 0.72 + 0.2 * fine.g;
}

// Bordure de granit : blocs d'un mètre, piquetés, arêtes adoucies.
void ground_curb(vec2 g, float px, inout vec3 c, inout float h) {
	vec4 fine = tex(g, 1.1, px);
	float id = floor(at.x / 1.1);
	float f = at.x - id * 1.1;
	float d = min(f, 1.1 - f);
	c *= vec3(0.86, 0.86, 0.88) * (0.88 + 0.22 * hash(vec2(id, 2.0))) * (0.86 + 0.28 * fine.a);
	c *= mix(0.5, 1.0, smoothstep(0.012, 0.03 + px, d));
	h += 0.03 * smoothstep(0.0, 0.07, d) + 0.03 * smoothstep(0.0, 0.1, at.y) * smoothstep(0.0, 0.06, 0.3 - at.y) + 0.006 * fine.r;
}

// Pavage : pierres rondes bombées ; p = (le long du rang, en travers des rangs), size = taille.
vec3 setts(vec2 p, vec2 size, vec3 base, float moss, float px, float seed, inout float h) {
	float row = floor(p.y / size.y);
	p.x += size.x * (0.5 * mod(row, 2.0) + 0.3 * hash(vec2(row, seed)));
	vec2 id = vec2(floor(p.x / size.x), row);
	vec2 f = p - id * size;
	float k = hash(id + seed);
	float k2 = hash(id + seed + 13.1);
	// Chaque pavé est un peu plus petit ou décalé que son voisin.
	float d = stone(f + (vec2(k, k2) - 0.5) * 0.03, size, min(size.x, size.y) * 0.32, 0.018 + 0.016 * k2);
	float on = smoothstep(-px * 0.4, 0.025 + px * 0.6, d);
	h += 0.06 * smoothstep(0.0, 0.13, d) + 0.035 * (k2 - 0.5) * on;
	vec3 st = base * stone_tint(k) * (0.8 + 0.34 * k2) * (0.92 + 0.1 * smoothstep(0.02, 0.12, d));
	return mix(grout(base, moss), st, on);
}

// Bitume : usure des roues, crasse du caniveau, rustines, fissures, taches d'huile.
// soft : 0 bitume de ville, 1 enrobé chaud des quartiers refaits (usure peinte, peu de fissures).
void ground_road(vec2 g, float px, vec4 big, float soft, inout vec3 c, inout float h, inout float rough) {
	float s = at.x;
	float lat = at.y;
	vec4 mid = tex(g.yx, 0.19, px);
	vec4 fine = tex(g, 0.9, px);
	// Loin des carrefours seulement : traces de roues, taches d'huile, rustines (sens de la rue).
	float lane = smoothstep(4.0, 9.0, at.z);
	float half_w = abs(lat) + near * 4.0;
	c *= 0.84 + 0.34 * big.r;
	c *= mix(mix(vec3(0.97, 0.98, 1.03), vec3(1.0, 0.97, 0.97), soft), vec3(1.06, 1.01, 0.94), big.g);
	c *= 0.93 + 0.16 * mid.g;
	// Coups de brosse larges, comme une route peinte à la main.
	c *= 1.0 + soft * 0.22 * (tex(vec2(s * 0.35, lat), 0.21, px).r - 0.5);
	// Gravillons clairs et sombres pris dans le bitume.
	c *= 1.0 + 0.5 * (fine.a - 0.5);
	h += 0.01 * fine.a + 0.022 * mid.r;
	float lc = abs(lat) - half_w * 0.5;
	if (near < 0.99) {
		float wheel = exp(-pow((abs(lc) - 0.78) / 0.24, 2.0)) * lane;
		c *= 1.0 - 0.16 * wheel * (0.5 + mid.g);
		h -= 0.02 * wheel;
	}
	float drip = exp(-pow(lc / 0.3, 2.0)) * lane * blot(tex(vec2(s, lat), 0.13, px).g, 0.62, 0.08);
	c *= 1.0 - 0.28 * drip * WORN;
	// Rustines : rectangles de bitume refait, plus sombre et bordé de goudron.
	vec2 cell = vec2(floor(s / 9.0), sign(lat));
	float rh = hash(cell + 3.7);
	if (lane > 0.5 && rh < 0.36 * WORN) {
		vec2 size = vec2(1.6 + 3.8 * hash(cell + 9.1), 1.0 + 1.0 * hash(cell + 5.3));
		vec2 o = vec2((cell.x + 0.5) * 9.0 + 2.4 * (hash(cell + 1.9) - 0.5), sign(lat) * (0.5 + size.y * 0.5 + 0.7 * hash(cell + 7.7)));
		vec2 q = abs(vec2(s, lat) - o) - size * 0.5 + 0.12 + 0.05 * (fine.r - 0.5);
		float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.12;
		float inside = 1.0 - smoothstep(-0.01, 0.02 + px, d);
		float seam = 1.0 - smoothstep(0.03, 0.07 + px, abs(d));
		c = mix(c, c * mix(rh < 0.2 ? 0.7 : 1.2, rh < 0.2 ? 0.86 : 1.1, soft) * (0.95 + 0.1 * fine.r), inside);
		c = mix(c, TAR, seam * mix(0.6, 0.22, soft));
		h += 0.025 * inside + 0.012 * seam;
	}
	// Fissures en réseau, par endroits.
	float crack = 1.0 - smoothstep(0.02, 0.09 + px * 1.2, tex(g + 0.4 * mid.rg, 0.05, px).b);
	crack *= blot(big.g + 0.2 * (mid.r - 0.5), 0.66, 0.06);
	crack *= WORN;
	c = mix(c, TAR, crack * mix(0.6, 0.18, soft));
	h -= 0.03 * crack;
	// Caniveau : poussière claire, puis crasse contre la bordure.
	float edge = near * 4.0;
	float dust = 1.0 - smoothstep(0.25, 1.1 + 0.8 * mid.g, edge);
	c = mix(c, vec3(0.3, 0.26, 0.2) * (0.8 + 0.4 * fine.g), dust * 0.38);
	c *= 1.0 - 0.42 * (1.0 - smoothstep(0.0, 0.32 + 0.2 * mid.r, edge));
	if (soft > 0.5 && edge < 0.62 && at.z > 0.4) {
		// Caniveau pavé, comme dans les rues anciennes.
		h = 0.0;
		c = setts(vec2(s, edge + 0.02), vec2(0.5, 0.31), vec3(0.4, 0.31, 0.22), 0.2 * mid.r, px, 5.0, h);
		c *= 0.8 + 0.3 * smoothstep(0.0, 0.5, edge);
	}
	rough = 0.8 + 0.15 * fine.a;
}

// Ruelle : calade de pavés en travers de la rue, rigole centrale, mousse le long des murs.
void ground_alley(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.23, px);
	float wall = 1.0 - near;
	float side = abs(at.y) / max(at.z, 0.5);
	float moss = blot(mid.r + 0.35 * side + 0.3 * wall, 0.82, 0.14);
	vec3 base = c;
	if (abs(at.y) < 0.3) {
		// Rigole : deux rangs de pierres longues, plus claires, creusées.
		c = setts(vec2(at.x, at.y + 0.3), vec2(0.62, 0.3), base * vec3(1.1, 1.08, 1.06), moss * 0.5, px, 7.0, h);
		h -= 0.05 * (1.0 - abs(at.y) / 0.3);
		c *= 0.84;
	} else {
		c = setts(vec2(at.y, at.x), vec2(0.36, 0.27), base, moss, px, 3.0, h);
	}
	c *= 0.86 + 0.28 * big.r;
	c *= 1.0 - 0.38 * pow(wall, 3.0);
	c = mix(c, MOSS * 1.4, blot(mid.g + 0.6 * wall * wall, 1.08, 0.1) * 0.5);
	rough = 0.62 + 0.2 * mid.a;
}

// Pierre calme de l'étape 39 : à peine une teinte par dalle, bord adouci, joint fin.
vec3 quiet_stone(vec2 p, vec2 size, vec3 base, float px, float seed, inout float h) {
	float row = floor(p.y / size.y);
	// Longueurs inégales d'un rang à l'autre, joints décalés.
	size.x *= 0.8 + 0.5 * hash(vec2(row, seed + 5.0));
	p.x += size.x * (0.5 * mod(row, 2.0) + 0.6 * hash(vec2(row, seed)));
	vec2 id = vec2(floor(p.x / size.x), row);
	float k = hash(id + seed);
	float k2 = hash(id + seed + 13.1);
	vec2 f = p - id * size;
	float d = stone(f, size, 0.16, 0.014 + 0.008 * k2);
	float on = smoothstep(-px * 0.5, 0.03 + px, d);
	h += 0.02 * smoothstep(0.0, 0.16, d);
	vec3 st = base * mix(vec3(1.0), stone_tint(k), 0.55) * (0.94 + 0.11 * k2);
	return mix(base * vec3(0.82, 0.78, 0.76), st, on);
}

// Chaussée de grandes dalles : la moitié du personnage, presque unies, une rangée de bordure plus claire.
void ground_slabs(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.11, px);
	float edge = near * 4.0;
	vec3 base = c;
	if (edge < 0.62 && at.z > 0.4) {
		c = quiet_stone(vec2(at.x, edge), vec2(1.25, 0.62), base * vec3(1.38, 1.35, 1.28), px, 5.0, h);
	} else {
		c = quiet_stone(vec2(at.x, at.y + 0.6), vec2(1.55, 1.2), base, px, 3.0, h);
		// Joint contre la rangée claire (sinon le relief saute d'une pierre à l'autre).
		float seam = at.z > 0.4 ? smoothstep(0.0, 0.08 + px, edge - 0.62) : 1.0;
		h *= seam;
		c *= mix(0.84, 1.0, seam);
	}
	// Larges taches claires, comme du soleil resté dans la pierre ; un voile sombre au pied des trottoirs.
	c *= mix(vec3(0.93, 0.94, 0.98), vec3(1.13, 1.09, 1.0), blot(0.7 * big.r + 0.3 * mid.r, 0.52, 0.12));
	c *= 1.0 - 0.1 * (1.0 - smoothstep(0.0, 0.3, edge));
	rough = 0.8;
}

// Trottoir calme : dalles d'un mètre et quelque, claires, sans salissure ; un peu d'ombre contre les murs.
void ground_flags(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.13, px);
	c = quiet_stone(vec2(at.x, at.y - 0.28), vec2(1.3, 0.92), c, px, 9.0, h);
	c *= mix(vec3(0.95, 0.95, 0.98), vec3(1.07, 1.05, 1.0), blot(0.6 * big.r + 0.4 * mid.g, 0.52, 0.14));
	c *= 1.0 - 0.3 * pow(1.0 - near, 3.0);
	rough = 0.82;
}

// Calade chaude des rues refaites (étape 33) : rangs de pavés en travers, légèrement cintrés, deux
// bandes de roulement polies plus claires, caniveaux de pierres longues, terre et mousse au bord.
void ground_setts(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.23, px);
	vec4 fine = tex(g, 0.9, px);
	float edge = near * 4.0;
	vec3 base = c;
	float moss = blot(mid.r + 0.55 * (1.0 - smoothstep(0.2, 1.6, edge)), 0.92, 0.14);
	if (edge < 0.55 && at.z > 0.4) {
		c = setts(vec2(at.x, edge + 0.05), vec2(0.66, 0.3), base * vec3(1.12, 1.08, 1.02), moss * 0.7, px, 5.0, h);
		h -= 0.05 * (1.0 - edge / 0.55);
		c *= 0.88;
	} else {
		float bow = at.y * at.y * 0.035;
		c = setts(vec2(at.y, at.x + bow), vec2(0.44, 0.31), base, moss, px, 3.0, h);
	}
	// Passage des roues : pavés polis, plus clairs ; milieu et bords plus sombres.
	float lane = exp(-pow((abs(at.y) - 1.9) / 1.1, 2.0));
	c *= mix(0.88, 1.12, lane);
	c *= 0.8 + 0.4 * big.r;
	c *= mix(vec3(1.05, 0.98, 0.9), vec3(0.96, 0.98, 1.04), big.g);
	c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.5, edge));
	c *= 0.94 + 0.12 * fine.a;
	rough = 0.72 + 0.2 * mid.a - 0.1 * lane;
}

// Escalier : nez de marche clairs et usés au milieu, pierres jointées, crasse au fond des marches.
void ground_stairs(vec2 g, float px, vec4 big, inout vec3 c, inout float h) {
	vec4 mid = tex(g.yx, 0.23, px);
	vec4 fine = tex(g, 0.8, px);
	float y = wpos.y / 0.18;
	float step_id = floor(y);
	float f = fract(y);
	float len = 1.15;
	float x = at.y + len * hash(vec2(step_id, 1.0));
	float id = floor(x / len);
	float jx = min(x - id * len, (id + 1.0) * len - x);
	float k = hash(vec2(id, step_id));
	c *= stone_tint(k) * (0.84 + 0.24 * hash(vec2(step_id, id + 3.0))) * (0.92 + 0.16 * fine.a);
	c *= mix(0.62, 1.0, smoothstep(0.01, 0.03 + px, jx));
	// f = 0 : bord de la marche (nez clair), f proche de 1 : pied de la marche suivante (ombre).
	float worn = 1.0 - smoothstep(0.2, 0.75, abs(at.y) / max(at.z, 0.5));
	c *= mix(1.16 + 0.08 * worn, 1.0, smoothstep(0.0, 0.16, f));
	c *= mix(1.0, 0.5, smoothstep(0.78, 0.99, f));
	c = mix(c, MOSS * 1.2, smoothstep(0.55, 1.0, f) * blot(mid.r + 0.3 * (1.0 - worn), 0.72, 0.1) * 0.6);
	c *= 0.88 + 0.24 * big.r;
	h += 0.03 * smoothstep(0.0, 0.05, jx) + 0.012 * fine.r;
}

// Place : pavés en cercles autour de la fontaine, cercles et rayons de pierre claire.
void ground_plaza(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.17, px);
	float r = length(at.xy);
	float ang = atan(at.y, at.x);
	float w = 0.42;
	float ring = floor(r / w);
	vec3 base = c;
	float moss = blot(big.g + 0.3 * (mid.r - 0.5), 0.68, 0.08);
	// Douze rayons de dalles claires, un cercle clair tous les 4,2 m.
	float sect = TAU / 12.0;
	float ray = abs(mod(ang + sect * 0.5, sect) - sect * 0.5) * r;
	bool band = mod(ring, 10.0) < 1.5 && ring > 4.0;
	bool beam = ray < 0.42 && r > 4.2;
	float n = max(6.0, floor(TAU * (ring + 0.5) * w / (band ? 0.84 : 0.46)));
	if (beam && !band) {
		float side = sign(mod(ang + sect * 0.5, sect) - sect * 0.5);
		c = setts(vec2(r, side * ray + 0.42), vec2(0.62, 0.42), base * vec3(1.2, 1.2, 1.2), moss * 0.6, px, floor((ang + sect * 0.5) / sect) + 40.0, h);
	} else {
		// Rang de pavés le long du cercle ; un secteur sur deux tire vers le gris rosé.
		float a = (ang / TAU + 0.5) * n + 0.5 * mod(ring, 2.0);
		float idx = mod(floor(a), n);
		float size = TAU * r / n;
		vec2 f = vec2(fract(a) * size, r - ring * w);
		float k = hash(vec2(idx, ring));
		float k2 = hash(vec2(idx + 19.3, ring));
		float d = stone(f + (vec2(k, k2) - 0.5) * 0.03, vec2(size, w), band ? 0.08 : 0.14, 0.018 + 0.014 * k2);
		float on = smoothstep(-px * 0.4, 0.025 + px * 0.6, d);
		h += 0.06 * smoothstep(0.0, 0.14, d) + 0.03 * (k2 - 0.5) * on;
		float sector = floor((ang + PI) / sect) + floor(ring / 10.0);
		vec3 tone = band ? vec3(1.22, 1.22, 1.24) : (mod(sector, 2.0) < 0.5 ? vec3(0.98, 0.92, 0.9) : vec3(1.0, 1.02, 1.03));
		c = mix(grout(base, moss), base * tone * stone_tint(k) * (0.8 + 0.32 * k2), on);
	}
	// Passages usés plus clairs, vieilles taches.
	c *= 0.84 + 0.3 * big.r;
	c *= 1.0 - 0.2 * blot(mid.g, 0.66, 0.1);
	c *= 1.0 - 0.35 * pow(1.0 - near, 3.0);
	rough = 0.6 + 0.25 * mid.a;
}

// Terrain de sport : résine peinte, lignes, usure sous les paniers, éraflures.
void ground_court(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.15, px);
	vec4 fine = tex(g, 0.8, px);
	vec2 q = abs(at.xy);
	vec2 m = vec2(at.z - 2.0, 8.5);
	vec3 paint = c;
	// Dans le terrain : la couleur ; autour : plus sombre ; raquettes : ton chaud.
	float inside = step(q.x, m.x) * step(q.y, m.y);
	paint *= mix(0.72, 1.0, inside);
	float key_d = max(q.y - 2.45, m.x - 5.8 - q.x);
	paint = mix(paint, vec3(0.5, 0.17, 0.09), (1.0 - smoothstep(-px, px, key_d)) * inside);
	float l = abs(max(q.x - m.x, q.y - m.y));
	l = min(l, max(abs(at.x), q.y - m.y));
	l = min(l, abs(length(at.xy) - 1.8));
	l = min(l, max(abs(key_d), q.x - m.x));
	vec2 hoop = vec2(q.x - (m.x - 1.6), at.y);
	l = min(l, max(abs(length(hoop) - 6.75), q.x - m.x));
	l = min(l, abs(length(vec2(q.x - (m.x - 5.8), at.y)) - 1.8));
	float line = 1.0 - smoothstep(0.045, 0.06 + px, l);
	float wear = blot(0.7 * big.g + 0.3 * mid.g + 0.12 * (fine.r - 0.5) + 0.2 * exp(-dot(hoop, hoop) / 9.0) + 0.1 * exp(-dot(at.xy, at.xy) / 12.0), 0.74, 0.07);
	wear = max(wear, 0.35 * blot(mid.r, 0.72, 0.16));
	c = mix(paint, vec3(0.8, 0.79, 0.75), line * (0.92 - 0.5 * blot(fine.g, 0.62, 0.1)));
	c *= 0.88 + 0.24 * big.r;
	c = mix(c, vec3(0.33, 0.31, 0.29) * (0.85 + 0.3 * fine.a), wear * 0.7);
	float crack = (1.0 - smoothstep(0.015, 0.05 + px, tex(g + 0.3 * mid.rg, 0.028, px).b)) * blot(big.r, 0.62, 0.08);
	c *= 1.0 - 0.5 * crack;
	h += 0.01 * fine.a - 0.012 * wear - 0.02 * crack;
	rough = mix(0.5, 0.85, wear);
}

// Sable : rides du vent, creux et bosses, pas, sable mouillé et laisse de mer près de l'eau.
void ground_sand(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.16, px);
	vec4 fine = tex(g, 0.9, px);
	float y = wpos.y;
	float dry = smoothstep(0.1, 0.5, y + 0.25 * (mid.g - 0.5));
	// Rides : grandes ondulations souples, par nappes ; ailleurs le sable est lissé ou piétiné.
	float ph = dot(g, vec2(1.7, 7.4)) + 7.0 * noise(g * 0.21) + 1.6 * noise(g * 0.9);
	float wave = 0.5 + 0.5 * sin(ph);
	float windy = blot(big.g, 0.5, 0.12) * (y < -0.3 ? 1.0 : dry);
	h += 0.085 * wave * windy + 0.2 * noise(g * 0.8) + 0.05 * noise(g * 2.6) + 0.008 * fine.a;
	c *= 0.88 + 0.2 * big.r + 0.06 * mid.g;
	c *= mix(vec3(1.04, 0.98, 0.93), vec3(0.98, 1.0, 1.04), mid.r);
	c *= 1.0 + 0.13 * (wave - 0.55) * windy;
	c *= 1.0 + 0.16 * (fine.a - 0.5);
	// Traces de pas : des pistes qui serpentent, deux rangs décalés (gauche, droite).
	float col = floor(g.x / 15.0);
	float way = hash(vec2(col, 71.0));
	float foot = g.x - (col + 0.5) * 15.0 - 5.5 * sin(g.y * (0.07 + 0.09 * way) + way * 40.0) - 1.2 * sin(g.y * 0.31 + way * 9.0);
	if (abs(foot) < 0.5 && y > 0.0 && way > 0.25 && noise(vec2(g.y * 0.06, col * 3.7)) > 0.35) {
		float left = step(0.0, foot);
		float sy = g.y / 1.25 + 0.5 * left;
		vec2 o = vec2(abs(foot) - 0.17, (fract(sy) - 0.5) * 1.25);
		float d = length(o * vec2(1.0, 0.52));
		float hole = 1.0 - smoothstep(0.06, 0.13, d);
		h += 0.03 * smoothstep(0.22, 0.14, d) * smoothstep(0.09, 0.14, d) - 0.06 * hole;
		c *= 1.0 - 0.2 * hole;
	}
	if (y > -0.3) {
		// Vers l'eau : sable foncé et lissé, puis un liseré d'algues sèches.
		c *= mix(vec3(0.7, 0.62, 0.55), vec3(1.0), dry);
		rough = mix(0.45, 0.95, dry);
		float weed = exp(-pow((y - 0.42 - 0.3 * (big.g - 0.5)) / 0.07, 2.0)) * blot(fine.g + 0.4 * (mid.a - 0.5), 0.55, 0.08);
		c = mix(c, vec3(0.13, 0.09, 0.045), weed * 0.65);
		h += 0.03 * weed;
	}
}

// Planches : lames en travers du ponton, chacune sa teinte, veines, clous, bois grisé par le sel.
void ground_planks(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	float w = 0.3;
	float row = floor(g.y / w);
	float x = g.x + 5.0 * hash(vec2(row, 3.0));
	float len = 3.6;
	float id = floor(x / len);
	vec2 f = vec2(x - id * len, g.y - row * w);
	float k = hash(vec2(row, id));
	float k2 = hash(vec2(id + 7.0, row));
	float d = min(min(f.x, len - f.x), min(f.y, w - f.y));
	vec4 vein = tex(vec2(g.x * 0.16 + k * 3.0, g.y * 1.6), 0.9, px);
	vec3 grey = vec3(0.36, 0.33, 0.29);
	vec3 plank = mix(c, grey, 0.15 + 0.55 * k * (0.5 + big.r)) * (0.74 + 0.42 * k2);
	plank *= 0.78 + 0.44 * vein.r;
	vec2 nail = vec2(min(f.x, len - f.x) - 0.09, abs(f.y - w * 0.5) - 0.07);
	plank *= 1.0 - 0.55 * (1.0 - smoothstep(0.012, 0.03 + px * 0.5, length(nail)));
	c = mix(c * 0.13, plank, smoothstep(0.006, 0.022 + px * 0.7, d));
	h += 0.04 * smoothstep(0.0, 0.035, d) + 0.03 * (k - 0.5) + 0.06 * (f.y / w - 0.5) * (k2 - 0.5) + 0.01 * vein.r;
	rough = 0.62 + 0.25 * vein.g;
}

// Cour de travail : grandes dalles de béton coulé, joints, fissures, huile, rouille.
void ground_yard(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.17, px);
	vec4 fine = tex(g, 0.8, px);
	vec2 size = vec2(3.6);
	vec2 id = floor(g / size);
	vec2 f = g - id * size;
	float d = min(min(f.x, size.x - f.x), min(f.y, size.y - f.y));
	float k = hash(id + 0.7);
	c *= (0.82 + 0.26 * k) * (0.84 + 0.32 * big.r) * (0.9 + 0.2 * fine.a);
	c *= mix(vec3(0.95, 0.98, 1.03), vec3(1.05, 1.0, 0.93), mid.g);
	float joint = smoothstep(0.015, 0.04 + px, d);
	c = mix(mix(c * 0.4, MOSS, blot(mid.r, 0.6, 0.1) * 0.7), c, joint);
	h += 0.03 * smoothstep(0.0, 0.08, d) + 0.05 * (k - 0.5) + 0.02 * mid.r + 0.008 * fine.a;
	float crack = (1.0 - smoothstep(0.015, 0.06 + px, tex(g + 0.4 * mid.rg, 0.04, px).b)) * step(0.8, hash(id + 4.4)) * WORN;
	c *= 1.0 - 0.5 * crack;
	h -= 0.03 * crack;
	c *= 1.0 - 0.2 * blot(0.6 * big.g + 0.4 * mid.g + 0.1 * (fine.r - 0.5), 0.66, 0.08);
	c = mix(c, vec3(0.34, 0.16, 0.07), blot(0.75 * tex(g, 0.045, px).g + 0.25 * mid.r, 0.76, 0.08) * 0.3 * WORN);
	rough = 0.82;
}

// Terre-plein du port (étape 36) : grandes dalles de 3 m aux coins ronds, certaines refaites en quatre
// petites ; chacune sa nuance, joints profonds. La peinture au sol suit les mêmes dalles.
void ground_dock(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.17, px);
	float size = 3.0;
	vec2 id = floor(g / size);
	if (hash(id + 2.3) < 0.24) {
		size = 1.5;
		id = floor(g / size) + 300.0;
	}
	vec2 f = g - floor(g / size) * size;
	vec2 q = abs(f - size * 0.5) - size * 0.5 + 0.22;
	float d = 0.22 - (length(max(q, 0.0)) + min(max(q.x, q.y), 0.0));
	float k = hash(id + 0.7);
	c *= (0.9 + 0.17 * k) * (0.92 + 0.16 * big.r) * (0.96 + 0.08 * mid.g);
	c *= mix(vec3(1.04, 0.98, 0.95), vec3(0.97, 1.0, 1.05), hash(id + 8.1));
	float on = smoothstep(0.02, 0.055 + px, d);
	// Liseré clair en haut de la dalle, comme une arête adoucie.
	c *= 1.0 + 0.1 * smoothstep(0.05, 0.08 + px, d) * (1.0 - smoothstep(0.1, 0.2 + px, d));
	c = mix(c * vec3(0.66, 0.6, 0.6), c, on);
	h += 0.05 * smoothstep(0.0, 0.12, d) + 0.02 * (k - 0.5);
	rough = 0.72;
}

// Quai : grosses pierres de taille usées, joints larges, algues vers l'eau.
void ground_quay(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.2, px);
	vec4 fine = tex(g, 0.8, px);
	vec2 size = vec2(1.5, 0.75);
	float row = floor(g.y / size.y);
	vec2 p = vec2(g.x + size.x * (0.5 * mod(row, 2.0) + 0.25 * hash(vec2(row, 9.0))), g.y);
	vec2 id = vec2(floor(p.x / size.x), row);
	vec2 f = p - id * size;
	float k = hash(id);
	float k2 = hash(id + 21.0);
	float d = stone(f, size, 0.1, 0.026);
	float on = smoothstep(-px * 0.4, 0.02 + px, d);
	h += 0.045 * smoothstep(0.0, 0.13, d) + 0.05 * dot(f / size - 0.5, vec2(k - 0.5, k2 - 0.5)) + 0.02 * mid.r + 0.01 * fine.a;
	vec3 st = c * stone_tint(k) * (0.8 + 0.3 * k2) * (0.88 + 0.24 * fine.a);
	c = mix(grout(c, blot(mid.r, 0.55, 0.12)), st, on);
	c *= (0.84 + 0.3 * big.r) * (1.0 - 0.22 * blot(mid.g, 0.64, 0.08));
	rough = 0.7;
}

// Talus et rochers : strates, éboulis, terre et herbe rase dans les creux.
void ground_rock(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.13, px);
	vec4 fine = tex(g, 0.6, px);
	float facet = tex(g + 0.8 * mid.rg, 0.07, px).b;
	float strata = noise(vec2(wpos.y * 3.2 + 1.5 * mid.r, 2.0));
	c *= (0.74 + 0.3 * strata) * (0.8 + 0.36 * big.r) * (0.88 + 0.24 * fine.a);
	c *= mix(vec3(1.05, 0.95, 0.86), vec3(0.94, 0.97, 1.0), mid.g);
	c *= mix(0.55, 1.0, smoothstep(0.02, 0.16, facet));
	h += 0.22 * smoothstep(0.0, 0.3, facet) + 0.12 * mid.r + 0.02 * fine.a;
	c = mix(c, mix(EARTH * 1.5, vec3(0.2, 0.25, 0.08), mid.g), blot(big.g + 0.4 * (0.35 - facet), 0.6, 0.07) * 0.8);
	rough = 0.9;
}

// Herbe : grandes nappes de verts, touffes bombées, brins, trèfles, terre battue par endroits.
void ground_grass(vec2 g, float px, vec4 big, inout vec3 c, inout float h, inout float rough) {
	// Étape 35 : un vert franc presque uni, taché de clair et de vert d'eau comme une peinture à l'éponge.
	vec4 mid = tex(g.yx, 0.13, px);
	vec4 fine = tex(g, 0.6, px);
	float m = 0.55 * big.r + 0.3 * mid.g + 0.15 * fine.r;
	c *= mix(vec3(0.6, 0.84, 1.0), vec3(1.2, 1.12, 0.95), smoothstep(0.34, 0.68, m));
	float dab = blot(0.6 * mid.r + 0.4 * fine.g, 0.56, 0.1);
	c *= mix(vec3(1.0), vec3(1.12, 1.08, 1.04), dab);
	// Terre nue, seulement au pied des murs.
	float bare = blot(pow(1.0 - near, 2.0) + 0.3 * (mid.r - 0.5), 0.72, 0.12);
	c = mix(c, vec3(0.4, 0.27, 0.13) * (0.9 + 0.2 * fine.a), bare * 0.6);
	h += 0.05 * mid.r + 0.012 * fine.r;
	rough = 0.6;
}

// Carreaux de boutique : un damier de petits carreaux, joints, quelques-uns ébréchés ou ternis.
void ground_tiles(vec2 g, float px, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g, 0.24, px);
	float w = 0.5;
	vec2 id = floor(g / w);
	vec2 f = g - id * w;
	float k = hash(id);
	float d = stone(f, vec2(w), 0.02, 0.008);
	c *= (0.95 + 0.08 * k) * mix(vec3(0.96, 0.98, 1.02), vec3(1.03, 1.0, 0.95), hash(id + 6.0));
	c *= 0.93 + 0.12 * mid.r;
	c *= mix(0.66, 1.0, smoothstep(-px * 0.3, 0.012 + px, d));
	h += 0.012 * smoothstep(0.0, 0.03, d) + 0.02 * dot(f / w - 0.5, vec2(k - 0.5, hash(id + 2.0) - 0.5));
	rough = 0.3 + 0.35 * mid.g;
}

// Parquet : lames à coupe perdue, veines, vernis usé.
void ground_parquet(vec2 g, float px, inout vec3 c, inout float h, inout float rough) {
	float w = 0.16;
	float row = floor(g.y / w);
	float x = g.x + 2.0 * hash(vec2(row, 3.0));
	float id = floor(x / 1.2);
	vec2 f = vec2(x - id * 1.2, g.y - row * w);
	float d = min(min(f.x, 1.2 - f.x), min(f.y, w - f.y));
	vec4 vein = tex(vec2(g.x * 0.2 + hash(vec2(row, id)) * 4.0, g.y * 2.0), 0.9, px);
	c *= (0.84 + 0.26 * hash(vec2(id, row))) * (0.84 + 0.32 * vein.r);
	c *= mix(0.45, 1.0, smoothstep(0.0, 0.01 + px * 0.7, d));
	h += 0.012 * smoothstep(0.0, 0.02, d);
	rough = 0.34 + 0.25 * vein.g;
}

// Marbre de banque : dalles de 90 cm posées en damier par le constructeur, veines, joint fin, poli.
void ground_marble(vec2 g, float px, inout vec3 c, inout float h, inout float rough) {
	float w = 0.9;
	vec2 id = floor(g / w);
	vec2 f = g - id * w;
	float k = hash(id);
	vec2 q = (k > 0.5 ? f.yx : f) + k * 7.0;
	vec4 a = tex(q, 0.22, px);
	float v = abs(tex(q * vec2(1.0, 0.45) + a.rg * 0.7, 0.35, px).r - 0.5);
	float vein = 1.0 - smoothstep(0.0, 0.05, v);
	float dark = step(dot(c, vec3(0.33)), 0.3);
	c = mix(c * (0.93 + 0.14 * a.b), mix(c * 0.72, c * 1.9 + 0.03, dark), vein * 0.55);
	c *= 0.95 + 0.09 * k;
	float d = min(min(f.x, w - f.x), min(f.y, w - f.y));
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.012 + px, d));
	h += 0.006 * smoothstep(0.0, 0.015, d);
	rough = 0.2 + 0.12 * a.g;
}

// Parquet à chevrons : lames en épi, sens et teinte alternés, vernis chaud.
void ground_chevron(vec2 g, float px, inout vec3 c, inout float h, inout float rough) {
	float col = 0.62;
	float w = 0.12;
	float i = floor(g.x / col);
	float x = g.x - i * col;
	float side = mod(i, 2.0) * 2.0 - 1.0;
	float y = g.y + side * x * 0.8;
	float row = floor(y / w);
	float f = y - row * w;
	float d = min(min(f, w - f) * 0.8, min(x, col - x));
	vec4 vein = tex(vec2(x * 0.3 + hash(vec2(row, i)) * 5.0, y * 2.2), 0.9, px);
	c *= (0.8 + 0.3 * hash(vec2(i, row))) * (0.86 + 0.28 * vein.r) * (side > 0.0 ? 1.06 : 0.94);
	c *= mix(0.45, 1.0, smoothstep(0.0, 0.009 + px * 0.7, d));
	h += 0.008 * smoothstep(0.0, 0.015, d);
	rough = 0.3 + 0.22 * vein.g;
}

// Carreaux de ciment de Provence : une fleur à quatre pétales et des quarts de cercle, tons passés.
void ground_cement(vec2 g, float px, inout vec3 c, inout float h, inout float rough) {
	float w = 0.44;
	vec2 id = floor(g / w);
	vec2 f = (g / w - id) - 0.5;
	float e = px / w + 0.012;
	float worn = tex(g, 0.17, px).r;
	vec3 ink = mix(vec3(0.33, 0.12, 0.07), vec3(0.09, 0.17, 0.17), mod(id.x + id.y, 2.0));
	vec3 gold = vec3(0.56, 0.34, 0.12);
	float corner = length(abs(f) - 0.5);
	float ringed = smoothstep(e, -e, abs(corner - 0.33) - 0.045);
	float petal = 0.0;
	vec2 r = vec2(f.x + f.y, f.x - f.y) * 0.7071;
	for (int k = 0; k < 2; k++) {
		vec2 q = k == 0 ? abs(r) : abs(r.yx);
		petal = max(petal, smoothstep(e, -e, length((q - vec2(0.17, 0.0)) * vec2(1.0, 2.3)) - 0.13));
	}
	float seen = 0.8 * smoothstep(0.95, 0.4, worn) + 0.1;
	c *= 0.92 + 0.14 * hash(id);
	c = mix(c, ink, ringed * seen);
	c = mix(c, gold, petal * seen);
	c = mix(c, ink, smoothstep(e, -e, length(f) - 0.05) * seen);
	float d = (0.5 - max(abs(f.x), abs(f.y))) * w;
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.007 + px, d));
	h += 0.005 * smoothstep(0.0, 0.012, d);
	rough = 0.42 + 0.3 * worn;
}

// Tomettes de Provence : hexagones de terre cuite, cirés, chacun sa cuisson.
void ground_tomette(vec2 g, float px, inout vec3 c, inout float h, inout float rough) {
	vec2 s = vec2(1.0, 1.7320508);
	vec2 p = g / 0.26;
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 f = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = p - f;
	vec2 q = abs(f);
	float d = 0.5 - max(q.x, dot(q, normalize(s)));
	float k = hash(floor(id * 4.0 + 0.5));
	vec4 mid = tex(g, 0.5, px);
	c *= mix(vec3(0.78, 0.7, 0.68), vec3(1.16, 1.1, 1.0), k) * (0.88 + 0.22 * mid.r);
	c *= mix(0.5, 1.0, smoothstep(0.0, 0.05 + px * 2.0, d));
	h += 0.012 * smoothstep(0.0, 0.12, d);
	rough = 0.36 + 0.3 * mid.g;
}

// Peinture au sol : écaillée, elle laisse voir le bitume.
void ground_marking(vec2 g, float px, inout vec3 c, inout float h, inout float rough) {
	vec4 mid = tex(g.yx, 0.3, px);
	vec4 fine = tex(g, 1.2, px);
	float worn = blot(0.65 * mid.r + 0.35 * fine.g, 0.62, 0.1) * WORN;
	c *= 0.84 + 0.18 * fine.a;
	c = mix(c, vec3(0.17, 0.175, 0.19), worn * 0.8);
	h += 0.01 * fine.a - 0.01 * worn;
	rough = mix(0.6, 0.9, worn);
}

// Relief tiré d'une hauteur calculée au pixel : la normale penche selon la pente de h.
vec3 bump(vec3 n, vec3 v, float h) {
	vec3 dx = dFdx(v);
	vec3 dy = dFdy(v);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	// Pente plafonnée : pas de pixel noir au bord d'un pavé.
	float k = abs(det);
	float len = length(grad);
	grad *= min(1.0, k * 1.1 / max(len, 1e-9));
	return normalize(k * n - grad);
}

#ifdef CUTAWAY
// Ce qui se perce : feuillage, troncs, et tout objet qui n'est pas une maison (parasol, linge, mât, portique…).
// Jamais les sols ni les talus.
bool see_through(int p) {
	return numbered == 0 && (p == 8 || p == 7 || p == 0 || p == 5 || p == 6 || p == 27 || p == 29 || p == 30);
}
#endif

#ifdef VEIL_DEPTH
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
#else
void fragment() {
#ifdef CUTAWAY
	if (!IN_SHADOW_PASS && cut_radius > 0.05 && wpos.y > cut_focus.y + 1.3 && see_through(int(pat + 0.5))) {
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
	// Taille d'un pixel au sol : les détails trop fins pour l'écran s'effacent (pas de fourmillement).
	float px = clamp(length(fwidth(g)) * 0.7, 0.002, 1.0);
	bool detailed = p == 3 || p == 4 || (p >= 11 && p <= 24) || p == 31 || (p >= 33 && p <= 38) || (p >= 41 && p <= 43);
	bool soil = detailed && wnrm.y > 0.3;
	float hh = 0.0;
	vec3 plain = c;
	if (soil) {
		vec4 big = tex(g, 0.031, px);
		if (p == 3 || p == 34) { ground_road(g, px, big, p == 34 ? 1.0 : 0.0, c, hh, rough); }
		else if (p == 4) { ground_grass(g, px, big, c, hh, rough); }
		else if (p == 11) { ground_sidewalk(g, px, big, c, hh, rough); }
		else if (p == 12) { ground_curb(g, px, c, hh); }
		else if (p == 13) { ground_alley(g, px, big, c, hh, rough); }
		else if (p == 14) { ground_stairs(g, px, big, c, hh); }
		else if (p == 15) { ground_plaza(g, px, big, c, hh, rough); }
		else if (p == 16) { ground_court(g, px, big, c, hh, rough); }
		else if (p == 17) { ground_sand(g, px, big, c, hh, rough); }
		else if (p == 18) { ground_planks(g, px, big, c, hh, rough); }
		else if (p == 19) { ground_yard(g, px, big, c, hh, rough); }
		else if (p == 20) { ground_quay(g, px, big, c, hh, rough); }
		else if (p == 21) { ground_rock(g, px, big, c, hh, rough); }
		else if (p == 22) { ground_tiles(g, px, c, hh, rough); }
		else if (p == 23) { ground_parquet(g, px, c, hh, rough); }
		else if (p == 35) { ground_marble(g, px, c, hh, rough); }
		else if (p == 36) { ground_chevron(g, px, c, hh, rough); }
		else if (p == 37) { ground_cement(g, px, c, hh, rough); }
		else if (p == 38) { ground_tomette(g, px, c, hh, rough); }
		else if (p == 41) { ground_dock(g, px, big, c, hh, rough); }
		else if (p == 42) { ground_slabs(g, px, big, c, hh, rough); }
		else if (p == 43) { ground_flags(g, px, big, c, hh, rough); }
		else if (p == 24) { ground_marking(g, px, c, hh, rough); }
		else if (p == 31) { ground_setts(g, px, big, c, hh, rough); }
		else if (p == 33) { c = setts(g, vec2(0.42, 0.3), c, 0.0, px, 11.0, hh); c *= 0.9 + 0.2 * big.r; }
		// Étape 35 : sols simples, comme peints. Le motif reste lisible mais ne prend plus le dessus.
		if (p != 4 && p != 24 && p != 16) {
			float calm = p >= 42 ? 1.0 : (p == 41 || (p >= 22 && p <= 38 && p != 24 && p != 31 && p != 33 && p != 34)) ? 0.8 : SIMPLE;
			c = mix(plain * (p == 17 ? 1.0 : 0.94), c, calm);
			hh *= calm;
		}
	} else if (p == 1) {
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
		if (near < 0.75) { c *= mix(1.0, 3.4, bare_roofs); }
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
		// Feuillage sculpté (étape 35) : rangs d'écailles vernies sur les dômes, écailles libres sur les haies.
		float curve = length(fwidth(wnrm)) / max(length(fwidth(wpos)), 1e-4);
		float dome = smoothstep(0.1, 0.25, curve);
		vec2 t = vec2(wpos.x + wpos.z * 0.6, wpos.y * 1.3 - wpos.z * 0.4) * 3.2;
		vec2 leaf = mix(vec2(1.0 - smoothstep(0.1, 0.65, scales(t)), 0.5), leaf_rows(normalize(wnrm)), dome);
		c *= mix(0.6, 1.18, leaf.x) * (0.9 + 0.2 * leaf.y);
		c *= mix(0.7, 1.08, clamp(wnrm.y * 0.5 + 0.5, 0.0, 1.0));
		hh = 0.05 * leaf.x;
		rough = 0.36;
	} else if (p == 39) {
		// Herbes hautes : lames satinées, nervure claire.
		rough = 0.45;
	} else if (p == 40) {
		// Pierres claires roulées : taches douces, presque lisses.
		float s = noise(vec2(wpos.x + wpos.z, wpos.y * 1.6 + wpos.z * 0.4) * 3.0);
		c *= 0.86 + 0.24 * s;
		hh = 0.03 * noise(vec2(wpos.x - wpos.z, wpos.y + wpos.z) * 9.0);
		rough = 0.6;
	} else if (p == 25) {
		// Gravier stabilisé : grain fin, quelques cailloux clairs.
		float g1 = hash(floor(g * 14.0));
		c *= 0.9 + 0.14 * n + 0.08 * (g1 - 0.5);
		c = mix(c, c * 1.18, step(0.93, g1));
	} else if (p == 26) {
		// Terre de jardin : mottes sombres.
		c *= 0.78 + 0.4 * noise(g * 5.0) + 0.08 * (hash(floor(g * 12.0)) - 0.5);
	} else if (p == 27) {
		// Tomettes : carreaux de terre cuite de 30 cm.
		vec2 t = g / 0.32;
		vec2 f = fract(t);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		c *= (0.88 + 0.2 * hash(floor(t))) * mix(0.78, 1.0, smoothstep(0.03, 0.09, edge));
	} else if (p == 28) {
		// Béton : grandes dalles, joints fins, taches d'usage.
		vec2 f = fract(g / 3.0);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		c *= (0.88 + 0.14 * n) * mix(0.82, 1.0, smoothstep(0.004, 0.016, edge));
		c *= 1.0 - 0.1 * smoothstep(0.6, 0.8, noise(g * 0.35));
	} else if (p == 29) {
		// Tôle ondulée : nervures verticales (murs) ou dans la pente (toits).
		float a = abs(wnrm.x) > abs(wnrm.z) ? wpos.z : wpos.x;
		c *= 0.86 + 0.16 * smoothstep(-0.6, 0.6, sin(a * 18.0));
		c *= 0.96 + 0.06 * noise(vec2(wpos.x + wpos.z, wpos.y) * 0.8);
	} else if (p == 32) {
		// Terre cuite, pierre sculptée : pâte mate, un peu marbrée.
		c *= 0.88 + 0.2 * noise(vec2(wpos.x + wpos.z, wpos.y + wpos.z) * 2.6) + 0.06 * (hash(floor(wpos.xz * 24.0 + wpos.y * 9.0)) - 0.5);
		rough = 0.9;
	} else if (p == 30) {
		// Brique : assises de 12 cm, joints clairs.
		vec2 t = vec2(wpos.x + wpos.z, wpos.y) / vec2(0.5, 0.17);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 f = fract(t);
		float edge = min(min(f.x, 1.0 - f.x) * 2.6, min(f.y, 1.0 - f.y));
		c *= 0.84 + 0.24 * hash(floor(t));
		c = mix(mix(c, vec3(0.62, 0.55, 0.47), 0.45), c, smoothstep(0.06, 0.16, edge));
	}
	// Ombre douce au pied des murs (occlusion façon maquette).
	if (wnrm.y < 0.5 && !detailed) {
		c *= mix(0.75, 1.0, smoothstep(0.0, 1.0, wpos.y - groundy));
	}
	// Pâte à modeler : les grandes surfaces sont légèrement bosselées.
	// Mouillé, le sol se lisse : l'eau remplit les creux (et les flaques, plus bas, sont planes).
	vec3 flat_n = NORMAL;
	vec3 relief = bump(NORMAL, VERTEX, hh * (1.0 - 0.6 * wetness));
	if (soil || p == 8 || p == 40) { NORMAL = relief; }
	if (p == 6 || p == 9) {
		vec2 bg = up > 0.5 ? g : vec2(wpos.x + wpos.z, wpos.y);
		vec3 b = clay_bump(bg, 2.2, 0.12);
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
		bool ground = up > 0.5 && (p == 0 || p == 1 || p == 2 || p == 3 || p == 9 || p == 10 || (p >= 11 && p != 17 && p != 22 && p != 23 && p < 29) || p == 31 || p == 33 || p == 34 || (p >= 41 && p <= 43));
		if (ground || p == 5) {
			// La peinture au sol reste lisible sous la pluie.
			c *= mix(1.0, p == 24 ? 0.85 : 0.62, wetness);
			rough = mix(rough, soil ? 0.3 : 0.16, wetness);
		} else if (up < 0.5 && (p == 6 || p == 9)) {
			c *= mix(1.0, 0.86 + 0.08 * noise(vec2(wpos.x + wpos.z, wpos.y * 0.2) * 3.0), wetness);
		} else if (p == 17 && up > 0.5) {
			c *= mix(1.0, 0.72, wetness);
		} else if (p == 4 || p == 8 || p == 39) {
			c *= mix(1.0, 0.85, wetness);
		}
		if (ground && p != 10 && p != 14) {
			float m = noise(g * 0.16) * 0.7 + noise(g * 0.9) * 0.3;
			puddle = smoothstep(0.6, 0.66, m - 0.18 * (1.0 - wetness)) * smoothstep(0.35, 0.9, wetness);
			if (puddle > 0.0) {
				NORMAL = normalize(mix(NORMAL, flat_n, puddle));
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
	if (up < 0.5 && dh > -0.6 && dh < 0.5 && p != 8) {
		float lace = noise(vec2(wpos.x + wpos.z, TIME * 0.5) * 1.7);
		float band = 0.1 + 0.14 * lace;
		float f = smoothstep(band, band * 0.4, abs(dh + 0.04));
		c = mix(c, vec3(0.97, 0.98, 1.0), f * 0.85);
		rough = mix(rough, 0.3, f);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	// Liseré clair sur les bords (effet figurine), lumières du soir.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// (Graviers et terre : UV.y y porte une distance, pas une lueur.)
	EMISSION = warm * night * (detailed || p == 25 || p == 26 ? 0.0 : glowf) * 1.2 + c * rim * 0.12;
	// Reflet du ciel dans les flaques et sur le sol mouillé (sans réflexion réelle : un voile du ciel).
	if (wetness > 0.001 && up > 0.5 && p != 17 && p != 22 && p != 23) {
		float fres = 0.35 + 0.65 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		EMISSION += sky_tint * fres * (puddle * 0.55 + wetness * 0.06) * (1.0 - night * 0.7);
	}
#ifdef VEIL
	ALPHA = clear_near(shown, wpos, CAMERA_POSITION_WORLD);
#endif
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
#endif
