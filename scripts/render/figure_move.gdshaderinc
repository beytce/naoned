// Ce qui déforme une figurine : clignement, regard, bas du vêtement, mèches, pans du foulard. Partagé par la
// matière (figure.gdshader) et par la silhouette vue à travers les murs, pour que l'une recouvre exactement l'autre.

// Bas du vêtement et mèches qui traînent (étape 39) : xyz décalage (m, repère du monde), w : 1 cheveux, 2 buste ;
// w = 3 : visage, xy = où vont les yeux ; w = 4 : pans du foulard, xyz = souffle (repère de la pièce) ;
// w = 5 : à terre, le sol sous lui (hauteur = x + y * X + z * Z, monde) : tissu, mèches et joues s'y écrasent.
// Dans le navigateur, le moteur ne donne une valeur propre qu'à 256 objets : les pièces au repos s'en passent (STILL).
#ifdef STILL
const vec4 sway = vec4(0.0);
#else
instance uniform vec4 sway = vec4(0.0);
#endif

// Au volant : les parois de l'habitacle vues de la tête (xyz : vers dehors, w : distance). Cheveux et chapeaux s'y
// tassent comme de la pâte au lieu de traverser le toit ou les vitres (CharacterModel.tuck).
uniform vec4 cabin[40];
uniform int walls = 0;

void move_figure(inout vec3 at, inout vec3 nor, float along, float kind_of, float seed, mat4 model) {
	// Clignement des yeux : chacun à son rythme (seed), par-ci par-là un double.
	if (abs(kind_of - 9.0) < 0.5 || (abs(kind_of - 4.0) < 0.5)) {
		float period = 2.8 + seed * 2.6;
		float t = mod(TIME + seed * 37.0, period);
		float shut = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.09, 0.16, t));
		at.y = mix(at.y, -0.03 + (at.y + 0.03) * 0.1, shut);
	}
	if (sway.w > 4.5) {
		vec4 on = model * vec4(at, 1.0);
		float under = sway.x + sway.y * on.x + sway.z * on.z + 0.012 - on.y;
		if (under > 0.0) {
			// (Une trace d'épaisseur, sinon tout ce qui est écrasé se dessinerait dans le même plan.)
			on.y += under - 0.01 * exp(-under * 6.0);
			at = (inverse(model) * on).xyz;
		}
	} else if (sway.w > 3.5) {
		// Pan de tissu accroché à son origine : il se couche dans le vent, de plus en plus vers le bout, et ondule.
		float far = pow(clamp(along, 0.0, 1.0), 0.7);
		float force = min(1.0, length(sway.xz));
		vec3 wave = vec3(0.0, 0.35, 1.0) * sin(TIME * mix(3.0, 15.0, force) - along * 4.5 + at.z * 14.0) * mix(0.03, 0.3, force);
		float len = length(at);
		if (len > 0.001) {
			vec3 a = at / len;
			vec3 b = normalize(a + (sway.xyz + wave) * far + vec3(0.0001));
			vec3 h = a + b;
			at = b * len;
			nor = normalize(nor - h * dot(nor, h) / max(0.05, 1.0 + dot(a, b)) + b * 2.0 * dot(nor, a));
		}
	} else if (sway.w > 2.5) {
		if (abs(kind_of - 9.0) < 0.5 || abs(kind_of - 4.0) < 0.5) {
			// Le regard glisse sur le visage (qui est rond).
			at.x -= sway.x * at.z * 3.6;
			at.z += sway.x;
			at.y += sway.y;
		}
	} else if (sway.w > 0.5) {
		// Rien ne bouge au sommet du crâne ni aux épaules ; tout le mouvement est au bout.
		float loose = sway.w < 1.5 ? smoothstep(0.12, -0.34, at.y) : smoothstep(0.64, 0.34, at.y);
		at += (inverse(model) * vec4(sway.xyz * loose, 0.0)).xyz;
	}
	for (int i = 0; i < walls; i++) {
		at -= cabin[i].xyz * max(0.0, dot(at, cabin[i].xyz) - cabin[i].w) * 0.95;
	}
}
