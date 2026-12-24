extends RefCounted
## Apparence des habitants (étape 40 : grandes formes, pâte mate, cinq couleurs au plus). Un rôle se reconnaît de loin
## à trois choses : sa couleur, un accessoire sur la tête ou les épaules, sa façon de se tenir (« role » : postures et
## petits gestes dans data/gestures.gd, ROLES). Les passants restent un ton en dessous : teintes sourdes, un accessoire
## au plus. NAMED : les personnages nommés ; POLICE, MELON, LAPINS… : les équipes (chacun son visage, même tenue).
## random : un passant crédible (âge, silhouette, visage, coiffure et tenue qui vont ensemble).
## Clés d'une apparence : voir CharacterModel._init.

const SKINS := ["#dfae86", "#dba47c", "#d9a077", "#c98d62", "#a96f47", "#7d4e33", "#5f3a28", "#dea683"]
const HAIRS := ["#4a3022", "#2a2020", "#6e4a2e", "#a8824a", "#5e3222", "#37251c", "#8a4a2c", "#221b1d"]
const GREYS := ["#cfcac0", "#aaa69f", "#e4e0d6", "#8f8c8a"]
const IRIS := ["#7a4a26", "#5a3a22", "#6b8f3a", "#4a7fa8", "#8a6a2a"]
## Les passants : tons sourds.
const TOPS := ["#b9ad97", "#3f4a5e", "#7f929e", "#8c5a50", "#6d7a5c", "#a8926c", "#4a484d", "#64788a", "#cbc3b2", "#9c6e54", "#5c7a72",
	"#a58a50", "#754f5f", "#a47d84", "#665d76"]
const PANTS := ["#4a5a76", "#3a475e", "#3a3c43", "#62646a", "#82705a", "#564b45", "#a3957b", "#333d50", "#66705a"]
const COATS := ["#8f7352", "#55626e", "#3a3b42", "#75503f", "#5c6a52", "#9c8f76", "#694750"]
const LEATHER := ["#7d5638", "#5e382e", "#33333a", "#a3957b", "#4c5d6e"]
const SHOES := ["#33343a", "#b9b2a2", "#5a4030", "#74443a", "#4a5a6e", "#74706a"]
const HATS := ["#864e46", "#3a475e", "#a08448", "#4f6e69", "#3a3b42", "#6e4f5f", "#a39272", "#5f6c52"]

# ————————————————————————— Équipes —————————————————————————

const POLICE := {
	"shirt": "#19244a", "pants": "#131a33", "hair_style": "police", "cap": "#f2e8d0", "outfit": "uniform", "shoes": "#1d1e26", "tie": "#161c33",
	"role": "police", "eyes": "set", "brows": "set", "mouth": "set", "glasses": false,
}
const MELON := {
	"shirt": "#341d3e", "pants": "#21142a", "hair": "#241a22", "hair_style": "bowler", "hat": "#231a29", "band": "#8d2436", "outfit": "suit", "tie": "#8d2436",
	"shoes": "#1c161f", "scale": 1.05, "role": "melon", "eyes": "set", "brows": "setbushy", "mouth": "setgrim", "glasses": false,
}
## Les Lapins : craie grisée, capuche à oreilles (une cassée, recousue), mains dans la poche, regard par en dessous.
const LAPINS := {
	"shirt": "#aaa397", "hood": "#aaa397", "pants": "#343843", "hair_style": "bunny", "outfit": "hoodup", "legs": "wide", "footwear": "sneaker", "shoes": "#7c3a34",
	"role": "rabbit", "eyes": "sethalf", "brows": "set", "mouth": "setgrim", "glasses": false, "beard": "",
}
## Vigiles des Hauts-Pralines et gardes des banques : anthracite, béret noir, bras croisés.
const VIGILES := {
	"shirt": "#2c3037", "coat": "#2c3037", "pants": "#23262c", "hair_style": "commando", "cap": "#14151a", "outfit": "bomber", "footwear": "boot", "shoes": "#141519",
	"scale": 1.1, "role": "guard", "eyes": "set", "brows": "set", "mouth": "setgrim", "glasses": false,
}
## Douaniers : vert bouteille, casquette plate à bandeau, lampe basse dans la main gauche.
const CUSTOMS := {
	"shirt": "#102a21", "pants": "#10241e", "hair_style": "customs", "cap": "#102a21", "band": "#8d2f2f", "outfit": "uniform", "tie": "#12261f", "shoes": "#17181b",
	"torch": true, "role": "customs", "eyes": "set", "brows": "set", "mouth": "set", "glasses": false,
}
## Dockers : gilet orange brûlé, casque, pouces au gilet.
const DOCKER := {
	"coat": "#80331a", "hair_style": "helmet", "outfit": "hivis", "footwear": "boot", "shoes": "#33291f", "legs": "pants",
	"role": "docker", "eyes": "set", "brows": "setsoft", "glasses": false,
}
const HELMETS := ["#a87c2c", "#a87c2c", "#d9cdb2", "#a87c2c", "#7c3626"]
const SAILORS := [
	{"shirt": "#27405a", "coat": "#27405a", "pants": "#33363d", "hair": "#2a2320", "hair_style": "beanie", "cap": "#8c3f2c", "outfit": "coat", "shoes": "#26272b"},
	{"shirt": "#d4c9b2", "pants": "#27405a", "hair": "#1d1a19", "hair_style": "short", "pattern": "stripe", "outfit": "tee", "legs": "cuff", "shoes": "#26272b"},
	{"shirt": "#c9c1ae", "coat": "#33506b", "pants": "#33363d", "hair": "#6e4a2e", "hair_style": "beanie", "cap": "#33506b", "outfit": "jacket", "shoes": "#26272b"}]
## Tenue des bandes, par identifiant.
const GANGS := {"melon": MELON, "lapins": LAPINS, "vigiles": VIGILES}

# ————————————————————————— Personnages nommés —————————————————————————

## Le même regard simple pour tous, la couleur de leur boutique (data/refit.gd, PLACES), un outil de leur métier.
const NAMED := {
	# — Vieux-Carillon —
	"Monsieur Nougat": {"skin": "#e4b08b", "shirt": "#c9606f", "pants": "#453b52", "hair": "#e4ded2", "hair_style": "bald", "head": "d", "eyes": "set",
		"brows": "setsoft", "mouth": "setsmile", "beard": "moustache", "body": "b", "outfit": "apron", "apron": "#efe4cc", "towel": "#f7f1e4", "shoes": "#3a2a26",
		"scale": 1.0, "role": "keeper"},
	"Monsieur Bigoudi": {"skin": "#c98d62", "shirt": "#e4dac6", "coat": "#54426e", "pants": "#2c2a35", "hair": "#8e4560", "hair_style": "quiff", "head": "c", "eyes": "set",
		"brows": "setsoft", "mouth": "setsmile", "beard": "moustache", "beard_color": "#2a2020", "body": "m", "outfit": "vest", "footwear": "dress", "shoes": "#26222c",
		"gear": ["comb"], "scale": 1.0, "role": "barber"},
	"Madame Poivre": {"skin": "#cf9a73", "shirt": "#6b6f42", "pants": "#3a332c", "hair": "#c4bfc4", "hair_style": "bun", "head": "c", "eyes": "sethalf",
		"brows": "set", "mouth": "set", "body": "f", "outfit": "shirt", "footwear": "boot", "shoes": "#3a2a22", "gear": ["cartridges"], "scale": 1.05, "role": "gunsmith"},
	"Madame Savon": {"skin": "#deaa83", "shirt": "#2f6480", "pants": "#2c3a48", "hair": "#d2ccc2", "hair_style": "bun", "head": "d", "eyes": "happy",
		"brows": "setsoft", "mouth": "setsmile", "body": "b", "outfit": "apron", "apron": "#dfe6dc", "towel": "#f7f3e8", "footwear": "flat", "shoes": "#2b2f38", "scale": 0.98, "role": "keeper"},
	"Gégé": {"skin": "#b87a50", "shirt": "#c9bca2", "pants": "#33507a", "hair": "#2b2228", "hair_style": "beret", "cap": "#28304a", "head": "b", "eyes": "set",
		"brows": "setbushy", "mouth": "smirk", "beard": "brush", "body": "b", "outfit": "overalls", "shoes": "#4a3324", "gear": ["wrench"], "scale": 1.08, "role": "mechanic"},
	"Basile": {"skin": "#dead85", "shirt": "#3a3550", "coat": "#573d62", "pants": "#2b2830", "hair": "#9c5c2c", "hair_style": "side", "head": "c", "eyes": "sethalf", "brows": "set",
		"mouth": "smirk", "beard": "goatee", "outfit": "coat", "shoes": "#2b2830", "scale": 1.02, "role": "shady"},
	# — Quais —
	"Brigadière Mistral": {"skin": "#cf9a73", "shirt": "#19244a", "pants": "#131a33", "hair": "#2a2020", "hair_style": "police", "hat_hair": "long", "cap": "#f2e8d0", "head": "a",
		"eyes": "setlash", "brows": "set", "mouth": "set", "body": "f", "outfit": "uniform", "tie": "#161c33", "shoes": "#1d1e26", "scale": 1.0, "role": "clerk"},
	"Madame Bobine": {"skin": "#dead85", "shirt": "#7d3148", "pants": "#3a3040", "hair": "#8a4526", "hair_style": "bob", "head": "c", "eyes": "setlash", "brows": "setsoft",
		"mouth": "setsmile", "body": "f", "outfit": "dress", "shoes": "#2e2a33", "gear": ["tape"], "scale": 1.0, "role": "tailor"},
	"Madame Merlu": {"skin": "#deac85", "shirt": "#cdc4b0", "pants": "#28404c", "hair": "#d7d0c8", "hair_style": "scarf", "cap": "#b98a34", "head": "e", "eyes": "set",
		"brows": "setbushy", "mouth": "setsmile", "body": "b", "outfit": "apron", "apron": "#285a70", "towel": "#cdc4b0", "footwear": "boot", "shoes": "#b98a34", "scale": 1.0, "role": "keeper"},
	"Gaston": {"skin": "#cf9a73", "shirt": "#341d3e", "pants": "#21142a", "hair": "#241a22", "hair_style": "bowler", "hat": "#231a29", "band": "#c9a13f", "head": "b", "eyes": "sethalf",
		"brows": "setbushy", "mouth": "setgrim", "beard": "moustache", "body": "b", "outfit": "suit", "tie": "#8d2436", "shoes": "#1c161f", "gear": ["chain"], "scale": 1.12, "role": "melon"},
	"La Fouine": {"skin": "#d8ab82", "shirt": "#4c5340", "coat": "#5e503e", "pants": "#33312f", "hair": "#3a2c26", "hair_style": "beanie", "cap": "#7a4a2a", "head": "c", "eyes": "sethalf",
		"brows": "setsoft", "mouth": "smirk", "beard": "goatee", "outfit": "coat", "bag": "#6e4a2e", "shoes": "#3a2a20", "scale": 0.94, "role": "shady"},
	# — Zone Biscuit, Plage, Hauts-Pralines —
	"Monsieur Biscotte": {"skin": "#a8704d", "shirt": "#dccfb4", "pants": "#4a3a34", "hair": "#e4e0d8", "hair_style": "curly", "head": "e", "eyes": "happy", "brows": "setbushy",
		"mouth": "setsmile", "beard": "brush", "body": "m", "outfit": "apron", "apron": "#a8483a", "towel": "#dccfb4", "shoes": "#3a2a22", "scale": 1.03, "role": "keeper"},
	"Madame Vernis": {"skin": "#b87a52", "shirt": "#cfc4ae", "pants": "#563a70", "hair": "#a8402f", "hair_style": "bun", "head": "a", "eyes": "set", "brows": "set",
		"mouth": "smirk", "body": "f", "outfit": "overalls", "footwear": "boot", "shoes": "#3a2e3c", "gear": ["goggles"], "gear_color": "#2f2a38", "scale": 1.0, "role": "mechanic"},
	"Toinette": {"skin": "#c68c62", "shirt": "#d0a24a", "pants": "#7a4a34", "hair": "#e6ded2", "hair_style": "bun", "head": "d", "eyes": "set", "brows": "setbushy",
		"mouth": "smirk", "body": "f", "outfit": "overalls", "footwear": "boot", "shoes": "#33291f", "gear": ["wrench"], "scale": 1.0, "role": "mechanic"},
	"Pivoine": {"skin": "#dcaa80", "shirt": "#aaa397", "pants": "#343843", "hair": "#8e4560", "hair_style": "bun", "head": "a", "eyes": "setlash",
		"brows": "set", "mouth": "smirk", "body": "f", "outfit": "hoodie", "legs": "wide", "footwear": "sneaker", "shoes": "#7c3a34", "scale": 0.97, "role": "rabbit"},
	"Lulu": {"skin": "#dead85", "shirt": "#c06a7c", "cap": "#c06a7c", "pants": "#cfc3ae", "hair": "#b0542c", "hair_style": "calot", "hat_hair": "long", "head": "d", "eyes": "setlash",
		"brows": "setsoft", "mouth": "grin", "body": "f", "outfit": "apron", "apron": "#efe6d6", "towel": "#efe6d6", "shoes": "#c06a7c", "gear": ["scoop"], "scale": 0.98, "role": "keeper"},
	"Monsieur Mirador": {"skin": "#d9a27a", "shirt": "#8c2f28", "pants": "#8c2f28", "hair": "#2c2420", "hair_style": "slick", "head": "b", "eyes": "set", "brows": "setsoft",
		"mouth": "grin", "body": "m", "outfit": "suit", "tie": "#e0cb9a", "glasses": "shades", "shoes": "#2b1d1b", "scale": 1.04, "role": "seller"},
	"Monsieur Fondant": {"skin": "#dead85", "shirt": "#443a6c", "pants": "#443a6c", "hair": "#dcd8da", "hair_style": "slick", "head": "c", "eyes": "sethalf", "brows": "setsoft",
		"mouth": "smirk", "beard": "moustache", "outfit": "suit", "tie": "#d3b878", "shoes": "#241f2a", "gear": ["loupe"], "scale": 1.0, "role": "jeweler"},
	"Madame Nacre": {"skin": "#deae85", "shirt": "#28646f", "pants": "#22363e", "hair": "#3a2a30", "hair_style": "bun", "head": "a", "eyes": "setlash", "brows": "setsoft",
		"mouth": "lips", "lips": "#a83240", "body": "f", "outfit": "dress", "shoes": "#22363e", "gear": ["pearls"], "scale": 1.0, "role": "jeweler"},
	"Chef Montclar": {"skin": "#deac85", "shirt": "#2c3037", "coat": "#2c3037", "pants": "#23262c", "hair": "#b5b1ab", "hair_style": "commando", "cap": "#14151a", "head": "d", "eyes": "sethalf",
		"brows": "setbushy", "mouth": "setgrim", "beard": "moustache", "body": "b", "outfit": "bomber", "footwear": "boot", "shoes": "#141519", "scale": 1.05, "role": "guard"},
	"Madame Nougatine": {"skin": "#deac85", "shirt": "#2c4068", "pants": "#28395e", "hair": "#b8b4b0", "hair_style": "bun", "head": "c", "eyes": "sethalf",
		"brows": "setsoft", "mouth": "set", "body": "f", "outfit": "dress", "footwear": "flat", "shoes": "#22283a", "gear": ["bow"], "gear_color": "#e4d8c0", "scale": 0.97, "role": "clerk"},
	# — Banques —
	"Le guichetier": {"skin": "#deae85", "shirt": "#ddd4c0", "coat": "#2c5242", "pants": "#26302c", "hair": "#4a3022", "hair_style": "side", "head": "a", "eyes": "set", "brows": "setsoft",
		"mouth": "set", "body": "m", "outfit": "vest", "footwear": "dress", "shoes": "#23211f", "gear": ["visor"], "scale": 1.0, "role": "clerk"},
	"La guichetière": {"skin": "#c98d62", "shirt": "#ddd4c0", "coat": "#6a2f4a", "pants": "#2b2230", "hair": "#2a2020", "hair_style": "bun", "head": "c", "eyes": "setlash", "brows": "setsoft",
		"mouth": "setsmile", "body": "f", "outfit": "vest", "footwear": "flat", "shoes": "#23211f", "gear": ["visor"], "scale": 0.98, "role": "clerk"},
	"Le directeur": {"skin": "#deab85", "shirt": "#24443a", "pants": "#24443a", "hair": "#cfc8bf", "hair_style": "bald", "head": "e", "eyes": "set", "brows": "setsoft",
		"mouth": "setgrim", "body": "b", "outfit": "suit", "tie": "#c9a13f", "glasses": "round", "gear": ["chain"], "shoes": "#1f2422", "scale": 1.02, "role": "director"},
	"Garde": {"skin": "#c98d62", "shirt": "#2c3037", "coat": "#2c3037", "pants": "#23262c", "hair": "#2c2624", "hair_style": "commando", "cap": "#14151a", "head": "b", "eyes": "set",
		"brows": "set", "mouth": "setgrim", "body": "b", "outfit": "bomber", "footwear": "boot", "shoes": "#141519", "scale": 1.08, "role": "guard"},
	"Vigile de nuit": {"skin": "#a96f47", "shirt": "#2c3037", "coat": "#2c3037", "pants": "#23262c", "hair": "#221b1d", "hair_style": "commando", "cap": "#14151a", "head": "b", "eyes": "set",
		"brows": "set", "mouth": "setgrim", "beard": "goatee", "outfit": "bomber", "footwear": "boot", "shoes": "#141519", "torch": true, "scale": 1.08, "role": "customs"},
	# — Port de commerce —
	"Marius": {"skin": "#d39b74", "shirt": "#33506b", "pants": "#33363d", "hair": "#b5b1ab", "hair_style": "helmet", "helmet": "#ece3d0", "head": "b", "eyes": "set",
		"brows": "setbushy", "mouth": "setsmile", "beard": "moustache", "body": "b", "outfit": "hivis", "coat": "#80331a", "clipboard": true, "footwear": "boot",
		"shoes": "#33291f", "gear": ["whistle"], "scale": 1.08, "role": "docker"},
	"Achille": {"skin": "#dead85", "shirt": "#341d3e", "pants": "#21142a", "hair": "#241a22", "hair_style": "bowler", "hat": "#231a29", "band": "#8d2436", "head": "c", "eyes": "sethalf",
		"brows": "set", "mouth": "smirk", "beard": "goatee", "body": "b", "outfit": "suit", "tie": "#8d2436", "shoes": "#1c161f", "scale": 1.06, "role": "melon"},
	# — Village et campagne —
	"Mireille": {"skin": "#dead85", "shirt": "#8c3a35", "pants": "#2b2226", "hair": "#5a2f22", "hair_style": "bun", "head": "d", "eyes": "setlash", "brows": "setsoft",
		"mouth": "lips", "lips": "#a83240", "body": "f", "outfit": "apron", "apron": "#3a2430", "towel": "#dccfb4", "shoes": "#2b2226", "scale": 1.0, "role": "keeper"},
	"Monsieur Berlingot": {"skin": "#dead85", "shirt": "#dccfb4", "pants": "#33402f", "hair": "#d9d5cd", "hair_style": "bald", "head": "e", "eyes": "happy", "brows": "setbushy",
		"mouth": "setsmile", "beard": "brush", "body": "m", "outfit": "apron", "apron": "#456a36", "towel": "#dccfb4", "shoes": "#3a2e22", "gear": ["pencil"], "scale": 1.02, "role": "keeper"},
	"Norbert": {"skin": "#deae85", "shirt": "#5e4c38", "pants": "#3f352c", "hair": "#8a7a68", "hair_style": "beret", "cap": "#33291f", "head": "e", "eyes": "sethalf", "brows": "setbushy",
		"mouth": "smirk", "beard": "moustache", "body": "b", "outfit": "suit", "tie": "#7a2f35", "shoes": "#33241c", "gear": ["chain"], "scale": 0.98, "role": "seller"},
	"Honoré": {"skin": "#c68c62", "shirt": "#a8482f", "pants": "#3a526e", "hair": "#d9d4c8", "hair_style": "sunhat", "hat": "#cfae62", "band": "#a8482f", "head": "b", "eyes": "happy", "brows": "setbushy",
		"mouth": "setsmile", "beard": "full", "body": "b", "outfit": "overalls", "footwear": "boot", "shoes": "#4a3826", "gear": ["straw"], "scale": 1.05, "role": "farmer"},
	"Ferréol": {"skin": "#c98f66", "shirt": "#8a7a54", "coat": "#46542f", "under": "#b5a57c", "pants": "#3a3426", "hair": "#6a5a4a", "hair_style": "cap", "cap": "#46542f", "head": "c", "eyes": "set",
		"brows": "setbushy", "mouth": "setgrim", "beard": "moustache", "body": "m", "outfit": "jacket", "footwear": "boot", "shoes": "#2b241c", "torch": true, "scale": 1.06, "role": "customs"},
	# — Les inconnus (étape 41) —
	"Célestin": {"skin": "#d09468", "iris": "#4a7fa8", "shirt": "#e6dcc4", "coat": "#e0b23a", "under": "#33455f", "pants": "#3a4658", "hair": "#e4e0d6", "hair_style": "beanie", "cap": "#33455f", "head": "d", "eyes": "happy",
		"brows": "setbushy", "mouth": "setsmile", "beard": "full", "body": "b", "outfit": "coat", "footwear": "boot", "shoes": "#33383f", "scale": 1.02, "role": "adult"},
	"Inès": {"skin": "#a56a45", "iris": "#5a3a22", "shirt": "#efe4cc", "coat": "#c9694a", "pants": "#4a4f3e", "hair": "#241a1a", "hair_style": "bob", "head": "c", "eyes": "set", "lips": "#8f4a3e",
		"brows": "setsoft", "mouth": "setsmile", "body": "f", "outfit": "vest", "footwear": "boot", "shoes": "#5a4632", "scale": 1.0, "role": "adult"},
	"Firmin": {"skin": "#b9835a", "iris": "#6b8f3a", "shirt": "#d9cba8", "coat": "#6f5a3c", "pants": "#5a5242", "hair": "#cfcac0", "hair_style": "beret", "cap": "#3a322c", "head": "b", "eyes": "sethalf",
		"brows": "setbushy", "mouth": "setsmile", "beard": "moustache", "body": "b", "outfit": "vest", "footwear": "boot", "shoes": "#4a3826", "scale": 1.0, "role": "farmer"},
	"Vasco": {"skin": "#c98d62", "iris": "#7a4a26", "shirt": "#efe9dd", "coat": "#b8352c", "under": "#efe9dd", "pants": "#2c3240", "hair": "#2a2020", "hair_style": "quiff", "head": "c", "eyes": "sethalf",
		"brows": "set", "mouth": "smirk", "beard": "stubble", "body": "m", "outfit": "jacket", "footwear": "sneaker", "shoes": "#efe9dd", "scale": 1.06, "role": "adult"},
	"Séraphin": {"skin": "#e0b594", "iris": "#4d6a7a", "shirt": "#f2ede2", "coat": "#3a3346", "pants": "#2a2832", "hair": "#d8d4cc", "hair_style": "slick", "head": "e", "eyes": "sethalf",
		"brows": "set", "mouth": "setsmile", "beard": "moustache", "body": "m", "outfit": "vest", "tie": "#7a3f8a", "footwear": "dress", "shoes": "#1c1a20", "scale": 1.05, "role": "elder"},
	# Les pilotes (étape 41, lot B), et ceux qui donnent le départ.
	"Zaza": {"skin": "#9a6a48", "iris": "#4a2f1e", "shirt": "#e9b45a", "coat": "#2b2a33", "pants": "#3a4a6a", "hair": "#d4475a", "hair_style": "bob", "head": "d", "eyes": "set", "lips": "#a8504a",
		"brows": "setsoft", "mouth": "smirk", "body": "f", "outfit": "jacket", "under": "#e9b45a", "footwear": "boot", "shoes": "#2b2a33", "scale": 0.98, "role": "young"},
	"Commissaire Bidon": {"skin": "#deaa83", "iris": "#4a7fa8", "shirt": "#efe9dd", "pants": "#4b4636", "hair": "#8c8478", "hair_style": "cap", "cap": "#2f6f8f", "head": "c", "eyes": "set",
		"brows": "set", "mouth": "setsmile", "beard": "moustache", "body": "m", "outfit": "vest", "coat": "#2f6f8f", "footwear": "dress", "shoes": "#3a2a22", "scale": 0.98, "role": "elder"},
	"Raoul Chrono": {"skin": "#cf9a73", "iris": "#4d6a7a", "shirt": "#f3ead6", "coat": "#2a8f96", "under": "#f3ead6", "tie": "#d8452f", "pants": "#33363d", "hair": "#cfc8bb", "hair_style": "cap", "cap": "#d8452f", "head": "c", "eyes": "set",
		"brows": "setbushy", "mouth": "setsmile", "beard": "moustache", "body": "b", "outfit": "vest", "footwear": "dress", "shoes": "#3a2a22", "scale": 1.0, "role": "elder"},
	"Nino Court-Jus": {"skin": "#c98d62", "iris": "#5a3a22", "shirt": "#e0b32e", "pants": "#3b4a5c", "hair": "#2a2020", "hair_style": "curly", "head": "b", "eyes": "set", "brows": "set", "mouth": "set",
		"body": "m", "outfit": "tee", "footwear": "sneaker", "shoes": "#efe9dd", "scale": 0.98, "role": "young"},
	"Professeur Gomme": {"skin": "#e2b48e", "iris": "#4a7fa8", "shirt": "#dfe6e2", "coat": "#6a7f86", "tie": "#8a4a3a", "pants": "#4a545c", "hair": "#e4e0d6", "hair_style": "side", "glasses": "round", "head": "a", "eyes": "set",
		"brows": "set", "mouth": "set", "body": "m", "outfit": "suit", "footwear": "dress", "shoes": "#3a2a22", "scale": 1.0, "role": "elder"},
	"Lola Cent-à-l'Heure": {"skin": "#d9a27a", "iris": "#5a7a4a", "shirt": "#c63d2f", "pants": "#c63d2f", "hair": "#e8d6a4", "hair_style": "bob", "head": "d", "eyes": "set", "lips": "#b83a3a", "glasses": "shades",
		"brows": "setsoft", "mouth": "smirk", "body": "f", "outfit": "dress", "footwear": "flat", "shoes": "#efe9dd", "scale": 0.98, "role": "adult"},
	"Mado Frein-à-Main": {"skin": "#deaa83", "iris": "#5a3a22", "shirt": "#efe9dd", "coat": "#d9772b", "under": "#efe9dd", "pants": "#3a3a44", "hair": "#8a4a2a", "hair_style": "pony", "head": "b", "eyes": "set", "lips": "#a8504a",
		"brows": "set", "mouth": "setsmile", "body": "f", "outfit": "jacket", "footwear": "boot", "shoes": "#3a2a22", "scale": 1.02, "role": "adult"},
	"Les frères Crampon": {"skin": "#d9a27a", "iris": "#5a3a22", "shirt": "#4d6a45", "pants": "#4b4636", "hair": "#4a3022", "hair_style": "crop", "head": "e", "eyes": "sethalf", "brows": "set", "mouth": "set", "beard": "full",
		"body": "m", "outfit": "shirt", "footwear": "boot", "shoes": "#3a2a22", "scale": 1.08, "role": "adult"},
	"La Comète": {"skin": "#8a5a3c", "iris": "#4a2f1e", "shirt": "#1f2433", "coat": "#1f2433", "under": "#c9ccd6", "pants": "#1f2433", "hair": "#1b1a20", "hair_style": "bun", "head": "d", "eyes": "sethalf", "lips": "#7a4a42", "glasses": "shades",
		"brows": "setsoft", "mouth": "set", "body": "f", "outfit": "jacket", "footwear": "boot", "shoes": "#1b1a20", "scale": 1.0, "role": "adult"},
	"Madame Olympe": {"skin": "#deaa83", "iris": "#4a7fa8", "shirt": "#7d5a9e", "pants": "#4a3a58", "hair": "#e4e0d6", "hair_style": "bun", "head": "d", "eyes": "set", "lips": "#a8504a",
		"brows": "setsoft", "mouth": "setsmile", "body": "f", "outfit": "dress", "footwear": "flat", "shoes": "#4a3a58", "scale": 0.94, "role": "elder"},
}

## Trois passants réglés à la main (parcours témoin) : la dame au chignon, le vieux monsieur au béret, le jeune à capuche.
const WALKERS := [
	{"skin": "#d9a077", "shirt": "#8c6672", "pants": "#6b4a56", "hair": "#3a251d", "hair_style": "bun", "head": "a", "eyes": "set", "brows": "setsoft", "mouth": "setsmile",
		"body": "f", "outfit": "dress", "footwear": "flat", "shoes": "#4a332c", "bag": "#8f6745", "scale": 0.97, "role": "lady"},
	{"skin": "#e2b48e", "shirt": "#e6ddc9", "coat": "#7b7058", "pants": "#4b463f", "hair": "#cfcac0", "hair_style": "beret", "cap": "#4d5a52", "head": "e", "eyes": "set",
		"brows": "setbushy", "mouth": "set", "beard": "moustache", "body": "m", "outfit": "coat", "footwear": "dress", "shoes": "#3a2c24", "scale": 0.96, "role": "elder"},
	{"skin": "#7d4e33", "shirt": "#6d7f6c", "pants": "#3f4a5c", "hair": "#1f1719", "hair_style": "curly", "head": "c", "eyes": "set", "brows": "setsoft", "mouth": "set",
		"body": "m", "outfit": "hoodie", "legs": "pants", "footwear": "sneaker", "shoes": "#b9b2a2", "scale": 1.0, "role": "young"},
]

static func _pick(r: RandomNumberGenerator, list: Array) -> Variant:
	return list[r.randi() % list.size()]


## Visage et silhouette seulement (les gangs et les agents portent ensuite leur tenue).
static func random_face(r: RandomNumberGenerator) -> Dictionary:
	var fem := r.randf() < 0.5
	var old := r.randf() < 0.24
	var look := {"skin": _pick(r, SKINS), "iris": _pick(r, IRIS), "hair": _pick(r, GREYS if old else HAIRS), "scale": 0.92 + r.randf() * 0.16, "build": 0.95 + r.randf() * 0.12}
	look.fem = fem
	look.old = old
	look.brows = "setbushy" if old and r.randf() < (0.25 if fem else 0.8) else "setsoft"
	if fem:
		look.body = _pick(r, ["f", "f", "f", "m", "b"])
		look.head = "e" if old and r.randf() < 0.6 else _pick(r, ["a", "a", "c", "d", "d"])
		look.eyes = _pick(r, ["happy", "set", "setlash"]) if old else _pick(r, ["setlash", "setlash", "setlash", "set", "sethalf"])
		look.mouth = _pick(r, ["setsmile", "setsmile", "set", "lips"])
		look.lips = _pick(r, ["#a8464c", "#a04a4e", "#8f3a44", "#b05a54"])
	else:
		look.body = _pick(r, ["m", "m", "m", "b", "b"])
		look.head = "e" if old and r.randf() < 0.6 else _pick(r, ["a", "b", "b", "c", "c", "d"])
		look.eyes = _pick(r, ["happy", "set", "sethalf"]) if old else _pick(r, ["set", "set", "sethalf"])
		look.mouth = _pick(r, ["setsmile", "set", "set", "smirk"])
		if r.randf() < (0.6 if old else 0.38):
			look.beard = _pick(r, ["moustache", "brush", "full", "full", "goatee"] + (["long"] if old else []))
	return look


static func random(r: RandomNumberGenerator) -> Dictionary:
	var look := random_face(r)
	var fem: bool = look.fem
	var old: bool = look.old
	look.erase("fem")
	look.erase("old")
	look.shirt = _pick(r, TOPS)
	look.pants = _pick(r, PANTS)
	look.shoes = _pick(r, SHOES)
	if fem:
		look.hair_style = _pick(r, ["bun", "bun", "bob", "curly"] if old else ["bun", "long", "wavy", "bob", "ponytail", "ponytail", "braids", "curly", "afro", "locks"])
	else:
		look.hair_style = _pick(r, ["bald", "bald", "side", "buzz"] if old else ["tousled", "side", "quiff", "curly", "buzz", "side", "slick", "bald", "afro", "locks"])
	# — Tenue —
	look.outfit = _pick(r, ["dress", "dress", "tee", "coat", "hoodie", "shirt", "jacket"] if fem else ["tee", "tee", "shirt", "shirt", "coat", "hoodie", "suit", "jacket", "vest", "overalls"] + ([] if old else ["tank"]))
	look.coat = _pick(r, COATS)
	match look.outfit:
		"suit":
			look.shirt = _pick(r, ["#3a3b42", "#3a475e", "#5a5e68", "#6b5a48"])
			look.pants = look.shirt
			look.tie = _pick(r, ["#7d3a42", "#4a5a76", "#76715f", "#94773f"])
			look.shoes = _pick(r, ["#26222c", "#4a3226"])
		"tee":
			look.pattern = _pick(r, ["", "", "", "stripe"])
			look.legs = _pick(r, ["pants", "cuff", "shorts", "wide"] if fem else ["pants", "cuff", "shorts"])
			if look.legs == "shorts" and r.randf() < 0.4:
				look.footwear = "sandal"
		"shirt":
			look.pattern = _pick(r, ["", "", "checks"])
			look.legs = _pick(r, ["pants", "cuff"])
		"dress":
			look.pattern = _pick(r, ["", "", "dots"])
			look.footwear = _pick(r, ["flat", "flat", "sandal", "sneaker"])
		"jacket":
			look.under = _pick(r, ["#cbc3b2", "#b9ad97", "#8f8c8a"])
			look.legs = _pick(r, ["pants", "cuff"])
		"overalls":
			look.pants = _pick(r, ["#4a5a76", "#3a475e", "#66705a"])
		"coat":
			look.footwear = _pick(r, ["dress", "boot"])
	# — Un accessoire au plus —
	var extra := r.randf()
	if extra < 0.26:
		look.hair_style = _pick(r, ["sunhat", "beret", "cap", "beanie", "scarf"] if fem else ["cap", "cap", "beret", "beanie", "sunhat"])
		look.cap = _pick(r, HATS)
		look.band = _pick(r, HATS)
		look.hat = _pick(r, ["#c2a566", "#b39a68", "#cbb98c"])
		if fem:
			look.hat_hair = "long"
	elif extra < 0.42:
		look.bag = _pick(r, LEATHER)
	elif extra < 0.5 and look.outfit != "coat":
		look.backpack = _pick(r, HATS)
	elif extra < 0.64:
		look.glasses = _pick(r, ["round", "square", "square"])
	elif extra < 0.7:
		look.glasses = "shades"
	elif extra < 0.76 and not old:
		look.gear = ["phones"]
		look.gear_color = _pick(r, HATS)
	# Sa façon de se tenir : selon l'âge et ce qu'il porte.
	if old:
		look.role = "elder"
	elif look.has("bag") or fem and look.outfit == "dress":
		look.role = "lady"
	elif look.outfit in ["hoodie", "tank"] or look.has("backpack") or look.has("gear"):
		look.role = "young"
	else:
		look.role = "adult"
	return look


## Quelqu'un au travail (étal du marché, cueillette) : une tenue simple imposée, rien à porter ; hat vide = sa coiffure.
static func worker(r: RandomNumberGenerator, outfit: String, hat: String) -> Dictionary:
	var look := random(r)
	for k in ["legs", "footwear", "pattern", "coat", "under", "tie", "backpack", "bag", "phone", "gear", "glasses"]:
		look.erase(k)
	look.outfit = outfit
	look.role = "adult"
	if outfit == "apron":
		look.role = "trader"
		look.apron = _pick(r, ["#ddd0b4", "#5a6e42", "#33506b", "#94492f", "#5e5040"])
		look.towel = "#cfc3a8"
	if look.shirt == look.pants:
		look.shirt = _pick(r, TOPS)
	if hat != "":
		look.hair_style = hat
		look.cap = _pick(r, HATS)
		look.band = _pick(r, HATS)
	elif look.hair_style in ["cap", "beret", "beanie", "sunhat", "scarf"]:
		look.hair_style = "side"
	return look


## Membre d'un gang ou d'une équipe : un visage au hasard, la tenue imposée.
static func member(r: RandomNumberGenerator, uniform: Dictionary) -> Dictionary:
	var look := random_face(r)
	if look.fem and uniform.get("hair_style", "") in ["commando", "customs", "helmet", "beanie"]:
		look.hat_hair = "long"
	if look.old:
		look.hair = "#8f8c8a"
	look.erase("fem")
	look.erase("old")
	look.shoes = "#2b2830"
	look.brows = "set"
	look.mouth = _pick(r, ["setgrim", "set", "smirk"])
	look.role = "adult"
	look.merge(uniform, true)
	return look


## Docker numéro i : gilet orange brûlé et casque pour tous, un visage à chacun.
static func docker(i: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 4000 + i * 97
	var look := member(r, DOCKER)
	look.helmet = HELMETS[i % HELMETS.size()]
	look.shirt = ["#33506b", "#6b6654", "#c9bca2"][i % 3]
	look.pants = ["#2c3a52", "#3d3d43", "#4a4038"][i % 3]
	look.mouth = ["setsmile", "set", "smirk"][i % 3]
	return look


## Agent de police : même uniforme pour tous, chacun son visage.
static func officer(seed_value: int, uniform: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 977 + 5
	var look := random_face(r)
	if look.fem:
		look.hat_hair = "long"
	look.erase("fem")
	look.erase("old")
	look.merge(uniform, true)
	return look
