// Personnages : pâte à modeler peinte. Une seule matière pour toute la figurine ; chaque sommet dit
// ce qu'il est (UV2.x : peau, cheveux, tissu rayé, cuir…), sa couleur (COLOR) et son ombre de creux (UV.y).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// 1 = visible, 0 = effacé (tramé : pas de transparence à trier).
uniform float fade = 1.0;
// Ciel vu dans les reflets (suit l'heure).
uniform vec3 sky : source_color = vec3(0.72, 0.84, 0.95);

// Étape 40 : pâte mate (1) — couleurs profondes, un seul reflet large et faible, jamais de brillant.
uniform float clay = 0.0;
// Couleurs profondes : 1 en rendu moderne ; dans le navigateur, l'image est déjà plus contrastée.
uniform float deep = 1.0;

#include "res://scripts/render/figure_move.gdshaderinc"

varying flat float kind;
varying vec3 local;
varying vec3 lnormal;
varying float ao;
varying float mask;

const float SKIN = 1.0;
const float HAIR = 2.0;
const float SHINY = 3.0;
const float GLOW = 4.0;
const float METAL = 5.0;
const float STRIPES = 6.0;
const float DENIM = 7.0;
const float KNIT = 8.0;
const float EYE = 9.0;
const float CHECKS = 10.0;
const float DOTS = 11.0;
const float STUBBLE = 12.0;

bool is(float k) {
	return abs(kind - k) < 0.5;
}

void vertex() {
	kind = UV2.x;
	local = VERTEX;
	lnormal = NORMAL;
	mask = UV.x;
	ao = UV.y;
	move_figure(VERTEX, NORMAL, UV.x, UV2.x, COLOR.a, MODEL_MATRIX);
}

float line(float x, float w) {
	// Bande nette quelle que soit la distance.
	float f = fwidth(x) + 1e-5;
	float d = abs(fract(x) - 0.5);
	return smoothstep(w * 0.5 + f, w * 0.5 - f, d) * clamp(1.6 - f * 2.0, 0.0, 1.0) + w * clamp(f * 2.0 - 0.6, 0.0, 1.0);
}

// Motif posé à plat, de face ou de côté selon l'orientation du tissu (pas d'étirement).
vec2 flat_uv() {
	return abs(lnormal.x) > abs(lnormal.z) ? vec2(local.z, local.y) : vec2(local.x + 0.03, local.y);
}

void fragment() {
	if (fade < 0.999) {
		float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (n > fade) {
			discard;
		}
	}
	// Teintes un peu approfondies : la lumière enveloppante éclaircit tout.
	vec3 c = mix(COLOR.rgb, COLOR.rgb * COLOR.rgb, mix(0.3, is(SKIN) ? 0.35 : 0.42, clay * deep));
	if (kind < 0.5 || kind > 5.5) {
		// Étape 35 : couleurs franches de jouet peint.
		float grey = dot(c, vec3(0.3, 0.55, 0.15));
		c = max(vec3(0.0), mix(vec3(grey), c, 1.15)) * 0.96;
	}
	// Pâte mate : la lumière de midi éclaircit beaucoup, on part de plus sombre pour garder la teinte voulue.
	c *= mix(1.0, is(SKIN) || is(STUBBLE) ? 0.9 : (is(EYE) || is(GLOW) ? 0.8 : 0.66), clay * deep);
	float rough = 0.5;
	float spec = 0.4;
	if (is(SKIN)) {
		c = mix(c, c * vec3(1.06, 0.6, 0.52), mask * 0.75);
		rough = 0.5;
		spec = 0.42;
	} else if (is(STUBBLE)) {
		// Barbe de trois jours : poils semés, de plus en plus clairsemés vers le bord.
		vec3 q = floor(local * 600.0);
		float n = fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		float far = clamp(fwidth(local.y) * 600.0 - 0.6, 0.0, 1.0);
		float n2 = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (mix(n, n2, far) > mask * 1.1) {
			discard;
		}
		rough = 0.65;
	} else if (is(HAIR)) {
		rough = 0.42;
		spec = 0.4;
		c *= 0.8 + 0.16 * smoothstep(-0.3, 0.4, local.y);
	} else if (is(SHINY)) {
		rough = 0.4;
		spec = 0.4;
	} else if (is(METAL)) {
		rough = 0.22;
		spec = 1.0;
	} else if (is(EYE)) {
		rough = 0.12;
		spec = 0.8;
	} else if (is(STRIPES)) {
		// Marinière : raies marine sur coton écru.
		float s = line(local.y * 23.0, 0.42);
		c = mix(c, vec3(0.022, 0.045, 0.12), s);
	} else if (is(CHECKS)) {
		float g = line(local.y * 14.0, 0.5) * 0.5 + line(flat_uv().x * 14.0, 0.5) * 0.5;
		c = mix(c, c * 0.32, g);
	} else if (is(DOTS)) {
		vec2 q = flat_uv() * 17.0;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float d = length(fract(q) - 0.5);
		c = mix(c, vec3(0.86, 0.83, 0.77), smoothstep(0.24, 0.17, d));
	} else if (is(DENIM)) {
		c = mix(c, c * 1.55 + 0.03, mask);
		c *= 0.93 + 0.1 * sin(local.y * 900.0 + local.z * 900.0) * clamp(1.0 - fwidth(local.y) * 500.0, 0.0, 1.0);
	} else if (is(KNIT)) {
		rough = 0.9;
		spec = 0.12;
	} else {
		c = mix(c, c * 1.4 + 0.02, mask);
	}
	// Creux : plus sombres et plus saturés (jamais gris).
	float o = clamp(ao, 0.0, 1.0);
	c *= mix(c / max(max(c.r, max(c.g, c.b)), 0.001) * 0.4 + 0.3, vec3(1.0), smoothstep(0.1, 0.75, o));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	AO = mix(0.6, 1.0, o);
	AO_LIGHT_AFFECT = 0.25;
	// Liseré de ciel sur les contours et reflet du ciel sur le brillant.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float above = smoothstep(-0.3, 0.7, up.y);
	EMISSION = sky * fres * above * mix(0.05 + 0.16 * spec, 0.07, clay) * o;
	// Une figurine se lit toujours, même dans l'ombre du soir : un fond chaud et un contour de lumière.
	EMISSION += c * mix(vec3(0.12, 0.09, 0.08), vec3(0.05, 0.04, 0.05), clay) + mix(c, vec3(1.0, 0.76, 0.52), mix(0.3, 0.22, clay)) * fres * 0.14;
	if (is(SKIN)) {
		// La peau garde un fond chaud, même à l'ombre.
		EMISSION += c * mix(vec3(0.13, 0.06, 0.035), vec3(0.07, 0.03, 0.02), clay) * max(sky.r, sky.b);
	}
	if (is(METAL)) {
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		EMISSION += c * sky * mix(0.12, 0.9, smoothstep(-0.05, 0.25, r.y));
	}
	if (is(GLOW)) {
		ALBEDO = c * 0.4;
		EMISSION = c * 0.62 * max(sky.r, max(sky.g, sky.b));
	}
}

// Lumière enveloppante : passage doux à l'ombre, chaud sur la peau (le sang sous l'argile).
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float skin = is(SKIN) || is(STUBBLE) ? 1.0 : 0.0;
	float w = mix(0.3, 0.42, skin);
	float wrap = clamp((ndl + w) / (1.0 + w), 0.0, 1.0);
	wrap *= wrap * (3.0 - 2.0 * wrap) * 0.35 + 0.65;
	vec3 tint = mix(vec3(1.0), mix(vec3(1.25, 0.72, 0.58), vec3(1.0), smoothstep(0.0, 0.5, wrap)), skin);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap * tint / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float gloss = exp2(mix(9.0 * (1.0 - ROUGHNESS) + 1.0, 2.6, clay));
	float k = is(HAIR) ? 0.3 : (is(SKIN) ? 0.26 : (is(SHINY) ? 0.7 : (is(METAL) || is(EYE) ? 1.2 : 0.2)));
	k = mix(k, is(EYE) ? 0.0 : (is(METAL) ? 0.5 : (is(SHINY) ? 0.16 : 0.085)), clay);
	float sp = pow(clamp(dot(NORMAL, h), 0.0, 1.0), gloss) * k * smoothstep(-0.05, 0.25, ndl);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sp / PI;
}
