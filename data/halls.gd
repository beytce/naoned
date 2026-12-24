extends RefCounted
## GRANDS INTÉRIEURS (étape 41, lot D) — décision du porteur : derrière certaines portes, c'est bien plus grand que la façade
## ne le laisse croire. L'immeuble garde sa place dans la rue (une « coquille » : sa façade, son store, sa porte) ; la salle,
## elle, est posée à part, loin de la ville (X0), et l'on passe de l'une à l'autre par la porte, pendant que l'image se
## referme sur le personnage (scripts/game/hall_side.gd).
##
## Une boutique devient une coquille quand ses données portent « hall » : le nom de la salle ici. La salle reprend son
## nom, ses horaires et sa caisse ; tout le reste (plan, meubles, gens) est écrit ici ou dans data/banks.gd.
## Positions en mètres depuis le coin nord-ouest de la salle, porte toujours au sud.

const BANKS := preload("res://data/banks.gd")
const GRAND := preload("res://data/grand.gd")

## Les salles sont rangées en ligne, à STEP mètres l'une de l'autre, loin à l'est de tout.
const X0 := 4000.0
const STEP := 200.0
## Rang de chaque salle (ne jamais en changer l'ordre : ajouter à la fin).
const ORDER := ["banque_carillon", "banque_quais", "banque_biscuit", "banque_plage", "banque_mirabelle",
	"villa_cedres", "villa_bellevue", "villa_lauriers", "bastide", "grand_hotel", "poulpe", "grotte"]

## Profondeur du porche derrière la porte de la rue, et du palier derrière celle de la salle (m).
const PORCH := 1.0
const LANDING := 1.7
## Une salle peut avoir une deuxième porte sur la rue, celle du personnel : une coquille marquée « service » (Halls.back).

## Fermeture, puis ouverture de l'image quand on passe la porte (s).
const IRIS := [0.26, 0.34]


static func corner(id: String) -> Vector2:
	return Vector2(X0 + STEP * ORDER.find(id), 0.0)


## Toutes les salles, d'après les coquilles de la ville.
static func build(shells: Array) -> Array:
	var out := []
	for s: Dictionary in shells:
		if s.has("hall") and not s.get("service", false) and ORDER.has(s.hall):
			out.append(make(s))
	return out


static func make(shell: Dictionary) -> Dictionary:
	var at := corner(String(shell.hall))
	return GRAND.hall(shell, at) if GRAND.SHELLS.has(String(shell.hall)) else BANKS.hall(shell, at)


## Meubles d'un plan [[sorte, u0, v0, u1, v1, extra ?]…] → boutique ; mirror : la largeur, si le plan est retourné.
static func furniture(list: Array, at: Vector2, mirror := 0.0) -> Array:
	var out := []
	for f: Array in list:
		var u0: float = f[1]
		var u1: float = f[3]
		if mirror > 0.0:
			u0 = mirror - float(f[3])
			u1 = mirror - float(f[1])
		var one := {"kind": f[0], "x": at.x + u0, "y": at.y + float(f[2]), "w": u1 - u0, "h": float(f[4]) - float(f[2])}
		if f.size() > 5:
			one.merge(f[5])
			if mirror > 0.0 and one.has("rot"):
				one.rot = fposmod(180.0 - float(one.rot), 360.0)
			if mirror > 0.0 and one.has("face"):
				one.face = [-float(one.face[0]), one.face[1]]
		out.append(one)
	return out
