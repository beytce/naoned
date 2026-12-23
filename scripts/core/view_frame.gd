class_name ViewFrame
## Ce que le joueur voit autour de lui (étape 38). La caméra est fixe, au sud, et la rue ne se découvre pas
## pareil de tous les côtés : 15 m au nord, 9 m seulement au sud, 14 m sur les côtés. Règle du jeu : personne ne
## tire sur le joueur depuis l'extérieur de l'écran, et il ne vise pas quelqu'un qu'il ne voit pas.
## Le jeu branche ici la vraie caméra (seen) ; sans elle (tests), c'est le cadre de base, à pied.

const NORTH := 15.0
const SOUTH := 9.0
const SIDE := 14.0

## p → est-il à l'écran ? Posé par le jeu ; vide : cadre de base.
static var seen := Callable()


static func holds(at: Vector2, p: Vector2) -> bool:
	if seen.is_valid():
		return seen.call(p)
	var d := p - at
	return absf(d.x) <= SIDE and d.y >= -NORTH and d.y <= SOUTH


## p est-il montré en ce moment (vue de loin comprise) ? Rien n'apparaît ni ne disparaît sous les yeux du joueur.
static func shows(p: Vector2) -> bool:
	return seen.is_valid() and seen.call(p)
