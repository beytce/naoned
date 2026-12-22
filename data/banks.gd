## BANQUES ET BIJOUTERIES À CASSER (étape 17) — décision du porteur : une agence du Crédit Mirabellois
## dans chaque quartier, et la grande Banque de la Mirabelle aux Hauts-Pralines.
##
## Chaque banque est une boutique (comme Chez Nougat) dont le plan est fait ici : on donne la porte
## (point au bord de la rue, sur la carte au tiers) et le côté de la rue ; le plan est dessiné porte
## en bas puis tourné. Trois pièces : le hall (guichet, garde), le bureau du directeur derrière la
## porte du personnel, la salle du coffre au fond.
## data/city.gd ajoute ces boutiques à leur quartier avant de passer la ville à taille réelle.
##
## « heist » (lu par scripts/entities/heists.gd) : positions en mètres depuis le coin (x, y) de la boutique.

## door : point de la porte (carte au tiers) ; side : côté de la boutique où est la porte.
## Emplacements trouvés le long des rues, sur du plat, sans rien écraser. Toujours « s » (étape 35) : la caméra
## regarde vers le nord, on ne verrait pas une autre façade.
const SITES := [
	{"id": "banque_carillon", "district": "carillon", "name": "Crédit Mirabellois — Carillon", "size": "agency",
		"door": [80.2, 5.49], "side": "s"},
	{"id": "banque_quais", "district": "quais", "name": "Crédit Mirabellois — Quais", "size": "agency",
		"door": [148.5, 93.67], "side": "s"},
	{"id": "banque_biscuit", "district": "biscuit", "name": "Crédit Mirabellois — Biscuit", "size": "agency",
		"door": [32.46, -16.02], "side": "s"},
	{"id": "banque_plage", "district": "plage", "name": "Crédit Mirabellois — Plage", "size": "agency",
		"door": [-57.2, 55.33], "side": "s"},
	{"id": "banque_mirabelle", "district": "pralines", "name": "Banque de la Mirabelle", "size": "central",
		"door": [-48.67, -16.6], "side": "s"},
	# La deuxième bijouterie, à côté de l'agence de la Plage (la première est aux Hauts-Pralines).
	{"id": "coquillage", "district": "plage", "name": "Bijouterie Coquillage", "size": "jewelry",
		"door": [-44.67, 55.9], "side": "s"},
]

const TELLER_LOOK := {"skin": "#f2c9a8", "shirt": "#e8e4da", "pants": "#3a3f4c", "hair": "#6b4a32",
	"hair_style": "bun", "scale": 1.0, "outfit": "suit"}
const DIRECTOR_LOOK := {"skin": "#e6bb98", "shirt": "#2f3a52", "pants": "#2f3a52", "hair": "#cfc8bf",
	"hair_style": "short", "scale": 1.05, "outfit": "suit", "glasses": true}
const GUARD_LOOK := {"skin": "#d9a57f", "shirt": "#55606f", "pants": "#2c323c", "hair": "#2c323c",
	"hair_style": "cap", "scale": 1.08, "build": 1.15}

const JEWELER_LOOK := {"skin": "#f0c4a0", "shirt": "#7a5a8a", "pants": "#2d2430", "hair": "#3a2a30",
	"hair_style": "long", "scale": 1.0, "outfit": "dress", "glasses": true}

## Plans, porte en bas (côté « s »), en mètres : W large, H profond. Les meubles : [sorte, u0, v0, u1, v1].
const PLANS := {
	"agency": {
		"w": 14.0, "h": 13.0, "door_at": 0.68, "door_width": 1.8, "height": 4.6,
		"furniture": [
			["bank_counter", 5.8, 6.8, 13.7, 7.6],
			["wall", 0.3, 7.05, 4.4, 7.35],
			["staff_door", 4.4, 7.0, 5.8, 7.4],
			["wall", 0.3, 3.0, 5.6, 3.3],
			["wall", 8.4, 3.0, 13.7, 3.3],
			["vault_door", 5.6, 2.9, 8.4, 3.4],
			["lockers", 0.3, 0.3, 13.7, 0.75],
			["desk", 1.0, 4.4, 3.0, 5.0],
			["plant", 13.0, 11.8, 13.6, 12.4],
			["bench", 1.0, 11.6, 3.4, 12.2],
		],
		"teller": [10.0, 6.1],
		"director": [2.0, 3.85],
		"guards": [[2.6, 9.6, 0]],
		"patrol": [[2.0, 9.8], [12.4, 10.4], [11.0, 12.0]],
		"cameras": [[0.6, 7.8, 9.0, 11.5], [13.4, 3.7, 5.0, 6.0]],
		"loot": [["cash", 1.6, 1.8], ["cash", 3.6, 1.8], ["cash", 10.4, 1.8], ["gold", 12.4, 1.8]],
		"cash": [1100, 1700], "gold": [2200, 2800],
		"till": [250, 500],
	},
	"central": {
		"w": 20.0, "h": 15.0, "door_at": 0.5, "door_width": 1.8, "height": 6.0,
		"furniture": [
			["bank_counter", 7.0, 8.8, 19.7, 9.6],
			["wall", 0.3, 9.0, 5.6, 9.3],
			["staff_door", 5.6, 8.95, 7.0, 9.35],
			["wall", 0.3, 3.8, 8.6, 4.1],
			["wall", 11.4, 3.8, 19.7, 4.1],
			["vault_door", 8.6, 3.7, 11.4, 4.2],
			["lockers", 0.3, 0.3, 19.7, 0.75],
			["desk", 15.0, 5.4, 17.5, 6.0],
			["plant", 0.8, 14.0, 1.4, 14.6],
			["plant", 18.6, 14.0, 19.2, 14.6],
			["bench", 2.0, 13.8, 5.0, 14.4],
		],
		"teller": [10.5, 8.1],
		"director": [16.25, 4.85],
		"guards": [[3.0, 11.8, 0], [18.2, 12.6, 180]],
		"patrol": [[2.0, 11.2], [18.0, 11.6], [16.0, 13.6], [4.0, 13.4]],
		"cameras": [[0.6, 9.8, 12.0, 13.0], [19.4, 14.4, 8.0, 11.0], [0.6, 4.5, 10.0, 7.5]],
		"loot": [["cash", 1.6, 1.9], ["cash", 3.4, 1.9], ["cash", 5.2, 1.9], ["cash", 14.8, 1.9],
			["cash", 16.6, 1.9], ["cash", 18.4, 1.9], ["gold", 2.5, 3.1], ["gold", 4.4, 3.1], ["gold", 17.5, 3.1]],
		"cash": [1500, 2300], "gold": [3500, 4500],
		"till": [400, 800],
	},
	# Bijouterie : vitrines à casser (bijoux dans le sac), comptoir et caisse au fond.
	"jewelry": {
		"w": 9.0, "h": 8.0, "door_at": 0.5, "door_width": 1.6, "height": 4.2,
		"furniture": [
			["shelf", 1.2, 0.5, 7.8, 1.2],
			["counter", 3.0, 2.3, 6.0, 3.0],
			["showcase", 0.4, 3.4, 1.1, 4.6],
			["showcase", 0.4, 5.0, 1.1, 6.2],
			["showcase", 7.9, 3.4, 8.6, 4.6],
			["showcase", 7.9, 5.0, 8.6, 6.2],
			["showcase", 3.0, 4.5, 4.3, 5.2],
			["showcase", 4.7, 4.5, 6.0, 5.2],
		],
		"teller": [4.5, 1.75],
		"guards": [], "patrol": [],
		"cameras": [[0.6, 0.6, 6.0, 6.5]],
		"loot": [],
		"jewels": [180, 380],
		"till": [150, 300],
	},
}


## Les banques d'un quartier, prêtes à rejoindre ses boutiques (carte au tiers, meubles en mètres).
static func interiors_for(district: String) -> Array:
	var out := []
	for site: Dictionary in SITES:
		if site.district == district:
			out.append(interior(site))
	return out


## Tourne un point du plan (porte en bas) selon le côté de la porte. W, H : taille du plan.
static func _turn(u: float, v: float, side: String, w: float, h: float) -> Vector2:
	match side:
		"n": return Vector2(w - u, h - v)
		"e": return Vector2(v, w - u)
		"w": return Vector2(h - v, u)
	return Vector2(u, v)


static func interior(site: Dictionary) -> Dictionary:
	var plan: Dictionary = PLANS[site.size]
	var side: String = site.side
	var pw: float = plan.w
	var ph: float = plan.h
	var across := side == "e" or side == "w"
	var w := ph if across else pw
	var h := pw if across else ph
	# Le coin de la boutique, pour que le milieu de la porte tombe sur site.door.
	var at: float = plan.door_at
	var door_local := _turn(pw * at, ph, side, pw, ph)
	var corner := Vector2(site.door[0], site.door[1]) - door_local
	var at_world: float = (door_local.y / h) if across else (door_local.x / w)
	var furniture := []
	for f: Array in plan.furniture:
		var a := _turn(f[1], f[2], side, pw, ph)
		var b := _turn(f[3], f[4], side, pw, ph)
		var r := Rect2(a, Vector2.ZERO).expand(b)
		furniture.append({"kind": f[0], "x": snappedf(corner.x + r.position.x, 0.01), "y": snappedf(corner.y + r.position.y, 0.01),
			"w": snappedf(r.size.x, 0.01), "h": snappedf(r.size.y, 0.01)})
	# L'entrée : la porte dans le mur de façade (fermée à clé la nuit).
	var dw: float = plan.door_width
	var g0 := _turn(pw * at - dw / 2.0, ph - 0.3, side, pw, ph)
	var g1 := _turn(pw * at + dw / 2.0, ph, side, pw, ph)
	var gr := Rect2(g0, Vector2.ZERO).expand(g1)
	furniture.append({"kind": "gate", "x": snappedf(corner.x + gr.position.x, 0.01), "y": snappedf(corner.y + gr.position.y, 0.01),
		"w": snappedf(gr.size.x, 0.01), "h": snappedf(gr.size.y, 0.01)})
	var face: float = {"s": 90.0, "n": 270.0, "e": 0.0, "w": 180.0}[side]
	var local := func(p: Array) -> Array:
		var q := _turn(p[0], p[1], side, pw, ph)
		return [snappedf(q.x, 0.01), snappedf(q.y, 0.01)]
	var teller: Array = local.call(plan.teller)
	var big: bool = site.size == "central"
	if site.size == "jewelry":
		return {
			"id": site.id, "name": site.name, "sign": site.name.to_upper().replace("BIJOUTERIE ", ""),
			"x": snappedf(corner.x, 0.01), "y": snappedf(corner.y, 0.01), "w": w, "h": h, "height": plan.height,
			"color": "#efe3d6", "roof_color": "#3f7f8a",
			"door": {"side": side, "at": snappedf(at_world, 0.001), "width": dw},
			"hours": [10, 20],
			"furniture": furniture,
			"keeper": {"x": snappedf(corner.x + teller[0], 0.01), "y": snappedf(corner.y + teller[1], 0.01), "facing": face,
				"name": "Madame Nacre", "greeting": "Bonjour ! Des perles de la baie, regardez.", "look": JEWELER_LOOK},
			"robbery": {"cash_min": plan.till[0], "cash_max": plan.till[1], "alarm": 2.0, "time": 8.0, "crime": "jewelry_heist"},
			"heist": {"kind": "jewelry", "crime": "jewelry_heist", "jewels": plan.jewels, "guards": [], "patrol": [],
				"cameras": plan.cameras.map(func(c): return local.call([c[0], c[1]]) + local.call([c[2], c[3]])),
				"fuse": local.call([pw * at + dw / 2.0 + 1.2, ph + 0.45])},
		}
	var heist := {
		"kind": "bank", "size": site.size, "crime": "bank_heist_big" if big else "bank_heist",
		"director": local.call(plan.director), "director_facing": face,
		"guards": plan.guards.map(func(g): return local.call(g) + [fposmod(g[2] + face - 90.0, 360.0)]),
		"patrol": plan.patrol.map(func(p): return local.call(p)),
		"cameras": plan.cameras.map(func(c): return local.call([c[0], c[1]]) + local.call([c[2], c[3]])),
		"loot": plan.loot.map(func(l): return [l[0]] + local.call([l[1], l[2]])),
		"cash": plan.cash, "gold": plan.gold,
		# Boîtier électrique dehors, sur la façade, à côté de la porte.
		"fuse": local.call([pw * at + dw / 2.0 + 1.6, ph + 0.45]),
	}
	return {
		"id": site.id, "name": site.name,
		"sign": "BANQUE DE LA MIRABELLE" if big else "CRÉDIT MIRABELLOIS",
		"x": snappedf(corner.x, 0.01), "y": snappedf(corner.y, 0.01), "w": w, "h": h,
		"height": plan.height,
		"color": "#ece4d3" if big else "#e6dccb",
		"roof_color": "#2f3b55" if big else "#2f5e4e",
		"door": {"side": side, "at": snappedf(at_world, 0.001), "width": dw},
		"hours": [9, 17],
		"furniture": furniture,
		"keeper": {"x": snappedf(corner.x + teller[0], 0.01), "y": snappedf(corner.y + teller[1], 0.01), "facing": face,
			"name": "Le guichetier" if not big else "La guichetière",
			"greeting": "Bonjour. Un dépôt, un retrait ?" if not big else "Bienvenue à la Banque de la Mirabelle.",
			"look": TELLER_LOOK},
		# Les caisses du guichet : on menace le guichetier ; l'alarme silencieuse part vite.
		"robbery": {"cash_min": plan.till[0], "cash_max": plan.till[1], "alarm": 3.0, "time": 8.0,
			"crime": heist.crime},
		"heist": heist,
	}
