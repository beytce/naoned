extends RefCounted
## LE STUDIO DU JOUEUR (étape 19) — décisions du porteur : un seul logement, au Vieux-Carillon,
## acheté une fois pour toutes ; on y dort, on y range armes et butin (planque), on s'y change
## (garde-robe) et on gare une voiture sur sa place de garage, devant l'immeuble.
##
## Comme les banques (data/banks.gd) : le plan est dessiné porte en bas puis tourné selon le côté
## de la porte ; data/city.gd l'ajoute au quartier avant de passer la ville à taille réelle.

const BANKS := preload("res://data/banks.gd")

const PRICE := 2500
## Dormir : on se réveille à l'une de ces heures (la plus proche qui vient).
const WAKE_HOURS := [7.0, 20.0]

## Rue de la Loge, côté est de la rue (porte à l'est) : du plat, rien autour.
## door : milieu de la porte du studio (carte au tiers).
const SITE := {"id": "studio", "district": "carillon", "name": "Le studio", "door": [68.85, 20.96], "side": "e"}

## Plan porte en bas : le studio (9 × 10 m) à gauche, le box du garage et sa place à droite.
const PLAN := {
	"w": 16.6, "h": 10.0, "studio_w": 9.0, "door_at": 0.5, "door_width": 1.2, "height": 3.8,
	# [sorte, u0, v0, u1, v1, regard en plan : vers la porte "s", le fond "n", la droite "e", la gauche "w"]
	"furniture": [
		["bed", 0.5, 0.45, 2.1, 2.6, "s"],
		["wardrobe", 3.0, 0.35, 4.2, 0.95, "s"],
		["safe", 5.0, 0.4, 5.7, 1.0, "s"],
		["kitchen", 8.05, 1.0, 8.7, 3.4, "w"],
		["sofa", 0.4, 4.6, 1.3, 6.6, "e"],
		["rug", 1.7, 4.9, 3.7, 6.3, "s"],
		["table", 6.2, 5.2, 7.4, 6.4, "s"],
		["plant", 8.0, 8.9, 8.6, 9.5, "s"],
	],
	# Le box (fermé, porte basculante côté rue) et la place devant, où l'on gare sa voiture.
	"box": [9.6, 0.4, 16.6, 4.0],
	"bay": [9.8, 4.1, 16.4, 10.4],
}


static func interiors_for(district: String) -> Array:
	return [interior()] if SITE.district == district else []


## Direction de plan (« s » = vers la porte) tournée comme le plan.
static func _dir(face: String, side: String) -> Vector2:
	var d: Vector2 = {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[face]
	var a := BANKS._turn(0, 0, side, 1, 1)
	var b := BANKS._turn(d.x, d.y, side, 1, 1)
	return (b - a).normalized()


static func interior() -> Dictionary:
	var side: String = SITE.side
	var pw: float = PLAN.w
	var ph: float = PLAN.h
	var sw: float = PLAN.studio_w
	# Coin du terrain : le milieu de la porte du studio tombe sur SITE.door.
	var door_local := BANKS._turn(sw * PLAN.door_at, ph, side, pw, ph)
	var corner := Vector2(SITE.door[0], SITE.door[1]) - door_local
	var rect := func(u0: float, v0: float, u1: float, v1: float) -> Dictionary:
		var a := BANKS._turn(u0, v0, side, pw, ph)
		var b := BANKS._turn(u1, v1, side, pw, ph)
		var r := Rect2(a, Vector2.ZERO).expand(b)
		return {"x": snappedf(corner.x + r.position.x, 0.01), "y": snappedf(corner.y + r.position.y, 0.01),
			"w": snappedf(r.size.x, 0.01), "h": snappedf(r.size.y, 0.01)}
	var studio: Dictionary = rect.call(0.0, 0.0, sw, ph)
	var furniture := []
	for f: Array in PLAN.furniture:
		var r: Dictionary = rect.call(f[1], f[2], f[3], f[4])
		var face := _dir(String(f[5]), side)
		r.kind = f[0]
		r.face = [face.x, face.y]
		furniture.append(r)
	# Où est la porte dans le mur du studio (0 … 1 le long du mur).
	var at_world: float = PLAN.door_at
	if side == "n" or side == "w":
		at_world = 1.0 - PLAN.door_at
	var out := _dir("s", side)
	return {
		"id": SITE.id, "name": SITE.name, "home": true, "price": PRICE,
		"x": studio.x, "y": studio.y, "w": studio.w, "h": studio.h, "height": PLAN.height,
		"color": "#e8dcc4", "roof_color": "#5f7f6e", "awning": false,
		"door": {"side": side, "at": at_world, "width": PLAN.door_width},
		"furniture": furniture,
		"garage": {"box": rect.call(PLAN.box[0], PLAN.box[1], PLAN.box[2], PLAN.box[3]),
			"bay": rect.call(PLAN.bay[0], PLAN.bay[1], PLAN.bay[2], PLAN.bay[3]), "out": [out.x, out.y]},
	}
