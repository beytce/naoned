## BANQUES ET BIJOUTERIES À CASSER (étape 17) — décision du porteur : une agence du Crédit Mirabellois
## dans chaque quartier, et la grande Banque de la Mirabelle aux Hauts-Pralines.
##
## Une bijouterie est une boutique (comme Chez Nougat) dont le plan est fait ici : on donne la porte (point au bord de la
## rue, sur la carte au tiers). Une banque (étape 41) est une façade dans la rue (SHELLS) et, derrière sa porte, une salle
## bien plus grande (HALLS, data/halls.gd) : hall, guichets, bureaux, vestiaire, poste de sécurité, local technique relié
## aux égouts, coffre au fond.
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


## La tenue de la maison : gilet sur chemise crème. Celle des employés, et celle que le joueur enfile au vestiaire.
const UNIFORM := {"shirt": "#ddd4c0", "coat": "#2c5242", "pants": "#26302c", "outfit": "vest", "footwear": "dress", "shoes": "#23211f", "role": "clerk"}


static func uniform(id: String) -> Dictionary:
	var u := UNIFORM.duplicate()
	if id == "banque_mirabelle":
		u.coat = "#6a2f4a"
		u.pants = "#2b2230"
	return u


## Façades des banques : taille, hauteur, et où sont le boîtier électrique et la plaque d'égout, sur le trottoir (m depuis
## le coin nord-ouest de la façade).
const SHELLS := {
	"agency": {"w": 14.0, "h": 13.0, "door_at": 0.68, "door_width": 1.8, "height": 4.6, "fuse": [12.0, 13.45], "hatch": [2.6, 14.3]},
	"central": {"w": 20.0, "h": 15.0, "door_at": 0.5, "door_width": 1.8, "height": 6.0, "fuse": [12.5, 15.45], "hatch": [3.4, 16.3]},
}

## Les salles, porte en bas, en mètres : u vers l'est, v vers le sud. Meubles : [sorte, u0, v0, u1, v1, {réglages}].
##   way : chemins de service {hatch : le bas de l'échelle des égouts} ; lockers : où prendre une tenue d'employé ;
##   monitors : les écrans du poste de sécurité ; computer : l'ordinateur du directeur ; vault : la salle du coffre.
##   staff : employés de jour {at, face, act, path : [[u, v, secondes, cap]…], badge} ; public : les clients du hall, pareil.
const HALLS := {
	"agency": {
		"w": 30.0, "h": 22.0, "door_at": 0.5, "door_width": 2.0, "height": 4.4,
		"furniture": [
			# Le coffre au fond, au milieu ; à l'ouest la sécurité, à l'est le local technique.
			["wall", 10.3, 0.3, 10.6, 6.3], ["wall", 19.4, 0.3, 19.7, 6.3],
			["wall", 10.6, 6.0, 13.6, 6.3], ["vault_door", 13.6, 5.9, 16.4, 6.4], ["wall", 16.4, 6.0, 19.4, 6.3],
			["lockers", 11.0, 0.3, 19.0, 0.75],
			["wall", 0.3, 6.0, 7.0, 6.3], ["guard_door", 7.0, 5.95, 8.4, 6.35], ["wall", 8.4, 6.0, 10.3, 6.3],
			["prop", 2.0, 0.45, 5.6, 1.25, {"model": "hl_monitors_0"}], ["prop", 0.4, 2.6, 0.9, 5.0, {"model": "hl_keys_0", "rot": 0.0}],
			["bench", 8.6, 0.5, 10.1, 1.0],
			["wall", 19.7, 6.0, 21.6, 6.3], ["tech_door", 21.6, 5.95, 23.0, 6.35], ["wall", 23.0, 6.0, 29.7, 6.3],
			["run", 20.2, 0.4, 24.2, 1.2, {"model": "hl_server_0"}], ["prop", 28.9, 3.0, 29.6, 5.0, {"model": "hl_pipes_0", "rot": 180.0}],
			["hl_hatch", 26.6, 0.9, 28.0, 2.3],
			# Le rang du milieu : bureau du directeur, dos des guichets, vestiaire.
			["wall", 0.3, 8.9, 5.6, 9.2], ["wall", 7.2, 8.9, 13.6, 9.2], ["wall", 16.4, 8.9, 22.4, 9.2], ["wall", 24.0, 8.9, 29.7, 9.2],
			["wall", 8.3, 9.2, 8.6, 13.4], ["wall", 21.4, 9.2, 21.7, 13.4],
			["desk", 2.0, 11.1, 4.6, 11.9], ["prop", 0.4, 10.2, 0.9, 12.6, {"model": "hl_cabinet_0", "rot": 0.0}], ["plant", 7.3, 12.5, 7.9, 13.1],
			["lockers", 26.0, 9.25, 29.6, 9.75], ["prop", 22.2, 12.3, 24.2, 13.1, {"model": "hl_coffee_0", "rot": 270.0}],
			["bench", 27.0, 11.6, 29.0, 12.1],
			["desk", 9.2, 10.3, 11.0, 11.0], ["desk", 19.0, 10.3, 20.8, 11.0],
			["hl_chair", 9.85, 9.55, 10.35, 10.05], ["hl_chair", 19.65, 9.55, 20.15, 10.05], ["hl_chair", 3.05, 10.25, 3.55, 10.75],
			["wall", 0.3, 13.4, 8.6, 13.7], ["bank_counter", 8.6, 13.2, 21.4, 14.0],
			["wall", 21.4, 13.4, 25.6, 13.7], ["staff_door", 25.6, 13.35, 27.0, 13.75], ["wall", 27.0, 13.4, 29.7, 13.7],
			# Le hall.
			["prop", 6.6, 15.4, 7.4, 16.2, {"model": "hl_column_0"}], ["prop", 22.6, 15.4, 23.4, 16.2, {"model": "hl_column_0"}],
			["prop", 6.6, 19.2, 7.4, 20.0, {"model": "hl_column_0"}], ["prop", 22.6, 19.2, 23.4, 20.0, {"model": "hl_column_0"}],
			["desk", 1.6, 16.2, 3.8, 16.9], ["prop", 2.0, 18.4, 3.4, 19.4, {"model": "hl_armchairs_0"}],
			["prop", 26.4, 17.6, 28.4, 19.0, {"model": "hl_armchairs_0"}], ["plant", 0.6, 20.8, 1.2, 21.4], ["plant", 28.8, 20.8, 29.4, 21.4],
			["prop", 10.8, 15.5, 13.6, 15.7, {"model": "hl_rope_0"}], ["prop", 16.4, 15.5, 19.2, 15.7, {"model": "hl_rope_0"}],
			["prop", 0.4, 14.2, 1.3, 15.4, {"model": "hl_atm_0", "rot": 0.0}],
		],
		"teller": [15.0, 12.5],
		"director": [3.3, 10.55], "vault": [10.6, 0.3, 19.4, 6.0],
		"lockers": [27.8, 10.35], "monitors": [3.8, 1.75], "computer": [3.3, 10.55], "hatch": [27.3, 2.75], "panel": [22.2, 1.85],
		"staff": [
			{"at": [11.8, 12.5], "face": 90, "act": "type"}, {"at": [18.2, 12.5], "face": 90, "act": "type"},
			{"at": [10.1, 9.85], "face": 90, "act": "desk"},
			{"at": [25.3, 12.6], "face": 180, "act": "", "badge": true, "path": [[25.3, 12.6, 9.0, 180], [26.3, 14.6, 1.0, 90], [24.6, 18.4, 7.0, 0],
				[26.3, 14.6, 0.5, 270], [23.2, 10.4, 0.0, 270], [15.0, 10.2, 8.0, 90], [23.2, 10.4, 0.0, 90]]},
		],
		"public": [{"at": [1.95, 14.8], "face": 180, "act": "type"}, {"at": [18.2, 16.7], "face": 270, "act": ""}, {"at": [27.3, 20.2], "face": 250, "act": "phone"},
			{"at": [12.4, 18.8], "face": 0, "act": "", "path": [[12.4, 18.8, 6.0, 300], [19.8, 18.6, 7.0, 230]]}],
		"boss": [[3.3, 10.55, 26.0, 90], [25.0, 11.9, 14.0, 180]],
		"loot": [["cash", 11.8, 1.8], ["cash", 13.9, 1.8], ["cash", 16.1, 1.8], ["gold", 18.2, 1.8]],
		"till": [250, 500],
	},
	"central": {
		"w": 44.0, "h": 32.0, "door_at": 0.5, "door_width": 2.4, "height": 5.6,
		"furniture": [
			# Le coffre et son sas, au fond.
			["wall", 15.7, 0.3, 16.0, 15.2], ["wall", 28.0, 0.3, 28.3, 15.2],
			["wall", 16.0, 7.4, 20.6, 7.7], ["vault_door", 20.6, 7.3, 23.4, 7.8], ["wall", 23.4, 7.4, 28.0, 7.7],
			["lockers", 16.4, 0.3, 27.6, 0.75],
			["wall", 16.0, 14.9, 21.2, 15.2], ["sas_door", 21.2, 14.85, 22.8, 15.25], ["wall", 22.8, 14.9, 28.0, 15.2],
			# L'aile ouest : poste de sécurité, bureau du directeur.
			["wall", 0.3, 7.3, 12.4, 7.6], ["wall", 12.4, 0.3, 12.7, 4.0], ["guard_door", 12.35, 4.0, 12.75, 5.4], ["wall", 12.4, 5.4, 12.7, 10.2],
			["wall", 12.4, 11.8, 12.7, 14.9], ["wall", 0.3, 14.9, 12.7, 15.2],
			["prop", 2.4, 0.45, 6.0, 1.25, {"model": "hl_monitors_0"}], ["prop", 7.0, 0.45, 10.6, 1.25, {"model": "hl_monitors_0"}],
			["prop", 0.4, 2.6, 0.9, 5.0, {"model": "hl_keys_0", "rot": 0.0}], ["bench", 9.6, 6.5, 11.6, 7.0],
			["desk", 3.2, 10.6, 6.4, 11.4], ["rug", 2.2, 9.4, 7.6, 13.4], ["prop", 0.4, 8.4, 0.9, 10.8, {"model": "hl_cabinet_0", "rot": 0.0}],
			["prop", 0.4, 11.4, 0.9, 13.8, {"model": "hl_cabinet_0", "rot": 0.0}], ["prop", 9.4, 12.6, 11.4, 14.0, {"model": "hl_armchairs_0"}], ["plant", 11.4, 7.9, 12.0, 8.5],
			# L'aile est : local technique, vestiaire.
			["wall", 31.6, 7.3, 43.7, 7.6], ["wall", 31.3, 0.3, 31.6, 4.0], ["tech_door", 31.25, 4.0, 31.65, 5.4], ["wall", 31.3, 5.4, 31.6, 10.2],
			["wall", 31.3, 11.8, 31.6, 14.9], ["wall", 31.3, 14.9, 43.7, 15.2],
			["run", 32.2, 0.4, 37.2, 1.2, {"model": "hl_server_0"}], ["prop", 42.9, 2.6, 43.6, 4.6, {"model": "hl_pipes_0", "rot": 180.0}],
			["prop", 33.4, 5.4, 35.8, 6.8, {"model": "hl_generator_0"}], ["hl_hatch", 39.6, 0.9, 41.0, 2.3],
			["lockers", 34.0, 7.65, 42.0, 8.15], ["bench", 35.0, 10.4, 38.0, 10.9], ["prop", 41.6, 12.8, 43.6, 13.6, {"model": "hl_coffee_0", "rot": 270.0}],
			["bench", 39.0, 10.4, 41.0, 10.9],
			# Le plateau des employés.
			["desk", 2.2, 17.2, 5.2, 18.0], ["desk", 7.0, 17.2, 10.0, 18.0], ["desk", 17.0, 17.2, 20.0, 18.0], ["desk", 24.0, 17.2, 27.0, 18.0],
			["desk", 33.0, 17.2, 36.0, 18.0],
			["hl_chair", 3.45, 16.45, 3.95, 16.95], ["hl_chair", 8.25, 16.45, 8.75, 16.95], ["hl_chair", 18.25, 16.45, 18.75, 16.95], ["hl_chair", 25.25, 16.45, 25.75, 16.95],
			["hl_chair", 34.25, 16.45, 34.75, 16.95], ["hl_chair", 4.55, 9.65, 5.05, 10.15], ["prop", 42.9, 16.4, 43.6, 18.8, {"model": "hl_cabinet_0", "rot": 180.0}],
			["wall", 0.3, 20.0, 14.0, 20.3], ["bank_counter", 14.0, 19.8, 30.0, 20.6], ["wall", 30.0, 20.0, 38.5, 20.3],
			["staff_door", 38.5, 19.95, 39.9, 20.35], ["wall", 39.9, 20.0, 43.7, 20.3],
			# Le grand hall.
			["prop", 7.6, 22.6, 8.6, 23.6, {"model": "hl_column_0"}], ["prop", 13.0, 22.6, 14.0, 23.6, {"model": "hl_column_0"}],
			["prop", 30.0, 22.6, 31.0, 23.6, {"model": "hl_column_0"}], ["prop", 35.4, 22.6, 36.4, 23.6, {"model": "hl_column_0"}],
			["prop", 7.6, 28.0, 8.6, 29.0, {"model": "hl_column_0"}], ["prop", 13.0, 28.0, 14.0, 29.0, {"model": "hl_column_0"}],
			["prop", 30.0, 28.0, 31.0, 29.0, {"model": "hl_column_0"}], ["prop", 35.4, 28.0, 36.4, 29.0, {"model": "hl_column_0"}],
			["prop", 21.2, 24.9, 22.8, 26.5, {"model": "hl_statue_0"}],
			["prop", 15.4, 22.2, 18.2, 22.4, {"model": "hl_rope_0"}], ["prop", 25.8, 22.2, 28.6, 22.4, {"model": "hl_rope_0"}],
			["prop", 2.0, 25.0, 4.0, 26.4, {"model": "hl_armchairs_0"}], ["prop", 40.0, 25.0, 42.0, 26.4, {"model": "hl_armchairs_0"}],
			["desk", 1.6, 21.6, 4.4, 22.3], ["plant", 0.6, 30.6, 1.3, 31.3], ["plant", 42.7, 30.6, 43.4, 31.3], ["plant", 17.6, 30.6, 18.3, 31.3], ["plant", 25.7, 30.6, 26.4, 31.3],
			["prop", 0.4, 27.6, 1.3, 28.8, {"model": "hl_atm_0", "rot": 0.0}], ["prop", 42.7, 27.6, 43.6, 28.8, {"model": "hl_atm_0", "rot": 180.0}],
		],
		"teller": [22.0, 19.1],
		"director": [4.8, 9.95], "vault": [16.0, 0.3, 28.0, 7.4],
		"lockers": [38.0, 8.75], "monitors": [4.2, 1.75], "computer": [4.8, 9.95], "hatch": [40.3, 2.75], "panel": [34.7, 1.85],
		"staff": [
			{"at": [17.6, 19.1], "face": 90, "act": "type"}, {"at": [26.4, 19.1], "face": 90, "act": "type"},
			{"at": [3.7, 16.75], "face": 90, "act": "desk"}, {"at": [18.5, 16.75], "face": 90, "act": "desk"}, {"at": [34.5, 16.75], "face": 90, "act": "desk"},
			{"at": [40.6, 13.2], "face": 0, "act": "", "badge": true, "path": [[40.6, 13.2, 9.0, 0], [30.0, 12.0, 0.0, 180], [39.2, 21.3, 1.0, 90],
				[37.4, 25.6, 8.0, 180], [39.2, 21.3, 0.5, 270], [29.4, 17.0, 7.0, 180], [30.0, 12.0, 0.0, 270]]},
		],
		"public": [{"at": [1.95, 28.2], "face": 180, "act": "type"}, {"at": [42.05, 28.2], "face": 0, "act": "type"}, {"at": [17.4, 23.6], "face": 270, "act": ""},
			{"at": [26.8, 23.6], "face": 270, "act": ""}, {"at": [5.2, 24.6], "face": 60, "act": "phone"},
			{"at": [11.0, 26.0], "face": 0, "act": "", "path": [[11.0, 26.0, 6.0, 300], [33.2, 26.6, 8.0, 230]]}],
		"boss": [[4.8, 9.95, 26.0, 90], [40.8, 12.0, 14.0, 90]],
		"loot": [["cash", 17.4, 1.9], ["cash", 19.4, 1.9], ["cash", 21.4, 1.9], ["cash", 23.4, 1.9], ["cash", 25.4, 1.9], ["cash", 27.0, 1.9],
			["gold", 18.4, 4.2], ["gold", 22.0, 4.2], ["gold", 25.6, 4.2]],
		"till": [400, 800],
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
	if SHELLS.has(site.size):
		return shell(site)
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
			"robbery": {"cash_min": plan.till[0], "cash_max": plan.till[1], "alarm": 2.0, "time": 8.0, "crime": "robbery"},
			"heist": {"kind": "jewelry", "crime": "jewelry_heist", "jewels": plan.jewels, "guards": [], "patrol": [],
				"cameras": plan.cameras.map(func(c): return local.call([c[0], c[1]]) + local.call([c[2], c[3]])),
				"fuse": local.call([pw * at + dw / 2.0 + 1.2, ph + 0.45])},
		}
	return {}


## La façade d'une banque, dans sa rue : la salle est ailleurs (hall).
static func shell(site: Dictionary) -> Dictionary:
	var k: Dictionary = SHELLS[site.size]
	var big: bool = site.size == "central"
	var x: float = snappedf(float(site.door[0]) - float(k.w) * float(k.door_at), 0.01)
	var y: float = snappedf(float(site.door[1]) - float(k.h), 0.01)
	var dx: float = x + float(k.w) * float(k.door_at)
	return {
		"id": site.id, "name": site.name, "shell": true, "hall": site.id, "bank": true,
		"sign": "BANQUE DE LA MIRABELLE" if big else "CRÉDIT MIRABELLOIS",
		"x": x, "y": y, "w": k.w, "h": k.h, "height": k.height,
		"color": "#ece4d3" if big else "#e6dccb",
		"roof_color": "#2f3b55" if big else "#2f5e4e",
		"door": {"side": "s", "at": k.door_at, "width": k.door_width},
		"hours": [9, 17],
		# L'entrée, dans l'épaisseur de la façade : fermée à clé la nuit.
		"furniture": [{"kind": "gate", "x": snappedf(dx - float(k.door_width) / 2.0, 0.01), "y": snappedf(y + float(k.h) - 0.3, 0.01),
			"w": k.door_width, "h": 0.3}],
		"fuse": k.fuse, "hatch": k.hatch,
	}


## Plan retourné (gauche-droite) pour que deux agences ne se ressemblent pas.
const MIRRORED := ["banque_carillon", "banque_quais"]


## La salle derrière la façade s, posée au point at (data/halls.gd).
static func hall(s: Dictionary, at: Vector2) -> Dictionary:
	var big: bool = String(s.id) == "banque_mirabelle"
	var plan: Dictionary = HALLS["central" if big else "agency"]
	var turned := MIRRORED.has(String(s.id))
	var w: float = plan.w
	var flip := w if turned else 0.0
	var local := func(p: Array) -> Array:
		return [w - float(p[0]) if turned else float(p[0]), p[1]]
	var cap := func(deg: float) -> float:
		return fposmod(180.0 - deg, 360.0) if turned else deg
	var teller: Array = local.call(plan.teller)
	var dw: float = plan.door_width
	var furniture: Array = load("res://data/halls.gd").furniture(plan.furniture, at, flip)
	# La porte de la rue, vue de dedans (le rideau de fer peut la fermer).
	furniture.append({"kind": "exit", "x": at.x + w * float(plan.door_at) - dw / 2.0, "y": at.y + float(plan.h) - 0.3, "w": dw, "h": 0.3})
	var vault: Array = plan.vault
	var staff := []
	var public := []
	for one: Dictionary in plan.staff + plan.public:
		var o := one.duplicate(true)
		o.at = local.call(one.at)
		o.face = cap.call(float(one.face))
		if one.has("path"):
			o.path = (one.path as Array).map(func(q): return local.call([q[0], q[1]]) + [q[2], cap.call(float(q[3]))])
		(staff if one in plan.staff else public).append(o)
	var heist := {
		"kind": "bank", "size": "central" if big else "agency", "crime": "bank_heist_big" if big else "bank_heist", "mirror": flip,
		"director": local.call(plan.director), "director_facing": 90.0,
		"vault_room": [w - float(vault[2]), vault[1], w - float(vault[0]), vault[3]] if turned else vault,
		"lockers": local.call(plan.lockers), "monitors": local.call(plan.monitors), "computer": local.call(plan.computer), "hatch": local.call(plan.hatch), "panel": local.call(plan.panel),
		"staff": staff, "public": public, "boss": (plan.boss as Array).map(func(q): return local.call([q[0], q[1]]) + [q[2], cap.call(float(q[3]))]),
		"loot": plan.loot.map(func(l): return [l[0]] + local.call([l[1], l[2]])),
		# Dehors, sur le trottoir (positions dans la ville).
		"fuse_at": [float(s.x) + float(s.fuse[0]), float(s.y) + float(s.fuse[1])],
		"hatch_at": [float(s.x) + float(s.hatch[0]), float(s.y) + float(s.hatch[1])],
	}
	return {
		"id": s.id, "name": s.name, "sign": s.sign, "hall": s.hall, "bank": true,
		"x": at.x, "y": at.y, "w": w, "h": plan.h, "height": plan.height, "color": s.color, "roof_color": s.roof_color,
		"door": {"side": "s", "at": plan.door_at, "width": dw}, "hours": s.hours, "furniture": furniture,
		"keeper": {"x": at.x + float(teller[0]), "y": at.y + float(teller[1]), "facing": 90.0,
			"name": "Le guichetier" if not big else "La guichetière",
			"greeting": "Bonjour. Un dépôt, un retrait ?" if not big else "Bienvenue à la Banque de la Mirabelle.",
			"look": TELLER_LOOK},
		# Les caisses du guichet : on menace le guichetier ; l'alarme silencieuse part vite.
		"robbery": {"cash_min": plan.till[0], "cash_max": plan.till[1], "alarm": 3.0, "time": 8.0, "crime": heist.crime},
		"heist": heist,
	}
