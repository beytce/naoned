// Un bâtiment transparent s'éclaircit encore en dégradé autour du joueur : un toit au soleil, même à 16 %, teinterait
// le personnage qui marche dans son ombre. Rien de plus au premier instant du fondu, aucun bord visible.
global uniform vec3 veil_focus;

float clear_near(float whole, vec3 spot, vec3 eye) {
	vec3 axis = veil_focus - eye;
	float len = max(length(axis), 0.01);
	axis /= len;
	vec3 v = spot - eye;
	float t = dot(v, axis);
	// À la distance du joueur : la même largeur à l'écran, que le toit soit haut ou bas.
	float off = length(v - axis * t) * len / max(t, 0.1);
	float faded = smoothstep(0.0, 0.7, 1.0 - whole);
	return whole * mix(1.0, mix(0.3, 1.0, smoothstep(0.9, 5.5, off)), faded);
}
