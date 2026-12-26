class_name CharacterModel
extends Node3D
## Personnage façon figurine d'argile (pièces sculptées par tools/blender/figures.py). Regarde vers +X.
## Chaque membre est articulé (coude, genou) ; toutes les pièces d'un même membre sont fondues en un
## seul maillage, avec une seule matière (figure.gdshader) : peu d'appels de dessin par personne.

## Taille à l'écran : la figurine mesure 2,50 m debout, coiffure comprise (HEAD_TOP × SCALE), comme avant.
const SCALE := 1.826
## Proportions de la vidéo du porteur (étape 39) : vue par la caméra du jeu, la tête fait 60 % de la hauteur, sur
## un petit corps trapu. Les pièces modelées gardent leur forme : on tasse le corps et on agrandit la tête.
const SQUAT := 0.9
const STOUT := 1.06
const TRUNK := Vector3(STOUT, SQUAT, STOUT)
## Bras un peu moins raccourcis que le corps : les mains arrivent toujours où il faut.
const ARM := Vector3(STOUT, 0.95, STOUT)
const FIGURE_SHADER := preload("res://scripts/render/figure.gdshader")
const XRAY_SHADER := preload("res://scripts/render/figure_ghost.gdshader")

## Matières du shader (voir figure.gdshader) selon le nom donné dans Blender.
const KIND := {"skin": 1, "hair": 2, "brow": 2, "shoe": 3, "leather": 3, "shiny": 3, "metal": 5, "gold": 5, "button": 3, "eye": 9, "iris": 9, "stubble": 12, "fade": 1,
	"glint": 4, "mouth": 0, "lips": 3, "teeth": 3, "rib": 8, "tail": 0, "frame": 3, "lens": 3, "shade": 3, "screen": 4, "blade": 5, "steel": 5, "pearl": 3, "lamp": 4, "hat": 0}
## Couleurs fixes ; les autres viennent de l'apparence.
const FIXED := {"eye": "#1d1512", "glint": "#ffffff", "mouth": "#7a3038", "teeth": "#fbf6ea", "tongue": "#d9727a", "white": "#f4efe4",
	"lace": "#f4efe4", "leather": "#5a3a26", "metal": "#d9b65a", "gold": "#d8b45a", "shiny": "#22242c", "shade": "#20222a", "lens": "#bfdce6",
	"inner": "#d98d9c", "welt": "#3a2a22", "sole": "#f1ece0", "sock": "#ece6d8", "canvas": "#6b6350", "note": "#7fa37a", "paper": "#cfa978",
	"steel": "#aeb3ba", "tape": "#d9b03c", "line2": "#2b2620", "pearl": "#f0e6d6", "green": "#3f7a4c", "lamp": "#ffe9b0", "dark": "#2c2631"}
## Anciens noms de coiffures (sauvegardes) → nouvelles.
const HAIR_ALIAS := {"short": "crop"}
const HATS := ["cap", "police", "beret", "beanie", "sunhat", "bowler", "calot", "helmet", "commando", "customs", "lid"]
const TORSOS := ["tee", "shirt", "hoodie", "jacket", "coat", "suit", "dress", "overalls", "apron", "uniform", "vest", "tank", "hivis", "hoodup", "bomber"]
## Manches de chaque tenue : [haut du bras, avant-bras, matière des manches].
const SLEEVES := {"tee": ["short", "bare", "cloth"], "shirt": ["thick", "roll", "cloth"], "hoodie": ["thick", "rib", "cloth"], "jacket": ["thick", "rib", "cloth2"],
	"coat": ["thick", "rib", "cloth2"], "suit": ["thick", "rib", "cloth"], "dress": ["short", "bare", "cloth"], "overalls": ["short", "bare", "cloth"],
	"apron": ["thick", "roll", "cloth"], "uniform": ["thick", "rib", "cloth"], "vest": ["thick", "rib", "cloth"], "tank": ["bare", "bare", "cloth"],
	"hivis": ["thick", "roll", "cloth"], "hoodup": ["thick", "rib", "cloth"], "bomber": ["thick", "rib", "cloth2"]}
const HIP := Vector3(0, 0.36 * SQUAT, 0.082 * STOUT)
const SHOULDER := Vector3(0, 0.752 * SQUAT, 0.178 * STOUT)
## Longueurs des segments : cuisse, mollet, bras, avant-bras.
const THIGH := 0.17 * SQUAT
const SHIN := 0.185 * SQUAT
const UPPER := 0.15 * 0.95
const FORE := 0.178 * 0.95
## Centre de la tête : le menton reste posé sur le col.
const HEAD_Y := 1.035
## Taille de la tête modelée (1 : celle de l'étape 26).
const HEAD_SIZE := 1.15
## Sommet du crâne (coiffure comprise), debout.
const HEAD_TOP := 1.369
const HAND := Vector3(0.03 * STOUT, -FORE, 0.0)
## Ce qui se tient canon vers l'avant.
const GUNS := ["pistol", "shotgun", "taser", "revolver", "smg", "sniper", "pepper"]

var pivot := Node3D.new()
var body := Node3D.new()
var head := Node3D.new()
var leg_l := Node3D.new()
var leg_r := Node3D.new()
var arm_l := Node3D.new()
var arm_r := Node3D.new()
var shin_l := Node3D.new()
var shin_r := Node3D.new()
var fore_l := Node3D.new()
var fore_r := Node3D.new()
var phase := randf() * 10.0
var _xray := false
## Arme tenue dans la main droite (identifiant de data/weapons.gd).
var weapon := "fists"
var _held: Node3D
## Animation de coup : 1 → 0 après une attaque. aim : bras tendu (arme à feu) tant que > 0.
var swing := 0.0
var aim := 0.0
## Lot D : roulade (0 → 1 pendant la culbute) et accroupi à couvert (0 debout … 1 accroupi).
var roll := 0.0
## Roulé en boule : [milieu, rayon] de ce qui peut toucher le sol, le crâne (dans le repère de la tête) et le dos
## (dans celui du corps) ; et le ventre, autour de quoi il tourne.
const SKULL := [Vector3(-0.03, 0.14, 0), 0.42]
const BACK := [[Vector3(-0.01, 0.74, 0.1), 0.24], [Vector3(-0.01, 0.74, -0.1), 0.24], [Vector3(-0.01, 0.42, 0), 0.25]]
const BELLY := Vector3(0, 0.36, 0)
var crouch := 0.0
var _swing_kind := "melee"
var _alpha := 1.0
## Écart des bras (corpulence) et rythme propre à chacun (respiration, clignements).
var _spread := 0.0
var _rhythm := randf()
var _time := randf() * 20.0

## Maillages déjà assemblés (mêmes pièces, mêmes couleurs), partagés entre les personnages.
static var _merged := {}
static var _mat_plain: ShaderMaterial
static var _mat_xray: ShaderMaterial
## Navigateur seulement : la même, pour les pièces au repos (voir _move_piece).
static var _plain_still: ShaderMaterial
static var _sky := Color(0.72, 0.84, 0.95)

## Bras et jambes allongés pour atteindre un guidon ou des pédales (voir _bend).
var _stretched := false
## Tissu et cheveux qui suivent avec un temps de retard (étape 39) : décalage du bas du vêtement et des
## mèches, en mètres du monde. Un ressort un peu mou : ça traîne au départ, ça dépasse à l'arrêt.
var _torso: MeshInstance3D
var _locks: MeshInstance3D
## Part du mouvement que prend le bas de chaque vêtement (une robe vole, un tee-shirt à peine).
const HEMS := {"dress": 1.0, "coat": 1.0, "jacket": 0.7, "hoodie": 0.6, "vest": 0.6, "suit": 0.6, "apron": 0.7}
const SWAY_MAX := 0.12
const SWAY_BY_SPEED := 0.013
const SWAY_STIFF := 150.0
const SWAY_DAMP := 11.0
var _hem := 0.45
## Foulard : le nœud est l'origine des pans, qui se couchent dans le vent (voir FigureLife).
const KNOT := {"m": Vector3(-0.175, 0.836, -0.012), "b": Vector3(-0.205, 0.836, -0.012), "f": Vector3(-0.155, 0.836, -0.012)}
var tails: MeshInstance3D
var _sway := Vector3.ZERO
var _sway_v := Vector3.ZERO
var _was_at := Vector3.INF

## Assis (0 debout … 1 assis sur un banc) ; téléphone en main (le regarde en marchant).
var sit := 0.0
## Au volant : mains sur le volant, jambes pliées.
var driving := false
## Au volant : où il tourne (-1 à gauche … 1 à droite).
var steer := 0.0
const GESTURES := preload("res://data/gestures.gd")
## À vélo : assis sur la selle, il pédale.
var riding := false
## Trottinette : debout sur le plateau, mains au guidon.
var scooting := false
## À moto, en scooter, en jet-ski (étape 41) : à califourchon. {grip, peg : points du côté droit (repère des pieds, à son
## échelle), lean : buste penché, pivot et axis : colonne de direction}. Vide : non.
var astride := {}
## Guidon tourné (rad) ; penché en plus de la machine (rad) et déhanché ; couché sur le réservoir (0 … 1) ;
## debout sur les repose-pieds (0 … 1).
var bar := 0.0
var side_lean := 0.0
var tucked_low := 0.0
var stand_tall := 0.0
## Guidon et pédalier vus depuis les pieds du personnage (x, y, à son échelle) ; angle du pédalier.
var grip := Vector2(0.2, 0.52)
var pedals := Vector2(0.12, 0.0)
var crank_r := 0.07
var crank := 0.0
var _phone: Node3D
## Le téléphone est sorti (rangé quand on court, se bat ou parle).
var phone_out := true
var _mask: Node3D
var _umbrella: Node3D
var _hair: Node3D
var _hides_hair := false
## Casque de deux-roues (étape 41) posé par-dessus la coiffure du moment (set_lid).
var _lid: Node3D
var _lid_hair := []
## Pièces demandées (les essais vérifient qu'elles existent toutes).
var pieces: Array = []


## Les pièces sont celles de people_kit.glb (« _c », étape 40) quand elles existent, sinon les anciennes.
## look : {skin, shirt, pants, hair, hair_style, scale, outfit?, coat?, tie?, shoes?, backpack?, bag?, phone?, build?}
## et le visage : {head: a…e, eyes, iris, brows, mouth, beard, glasses: true/"round"/"square"/"shades"},
## gear : outils de métier portés sur lui (« tape », « pencil »… : gear_* et headgear_*) ; torch : une lampe en main gauche ;
## la silhouette : {body: m/b/f, hat, hat_hair: "long", legs: pants/cuff/wide/shorts/bare, footwear, pattern: stripe/checks/dots}.
## xray : visible à travers les murs.
func _init(look: Dictionary, xray := false) -> void:
	_xray = xray
	role = look.get("role", "")
	add_child(pivot)
	pivot.add_child(body)
	var outfit: String = look.get("outfit", "tee")
	if not outfit in TORSOS:
		outfit = "tee"
	var shape: String = look.get("body", "m")
	var coat := Color(look.get("coat", look.pants))
	var shirt := Color(look.shirt)
	var skin := Color(look.skin)
	var hair := Color(look.get("hair", "#4a3326"))
	var pants := Color(look.pants)
	var shoes := Color(look.get("shoes", "#3a3238"))
	var colors := {"skin": skin, "hair": hair, "brow": hair.darkened(0.25) if hair.v < 0.75 else hair.darkened(0.08), "cloth": shirt, "cloth2": coat, "pants": pants, "shoe": shoes,
		"under": Color(look.get("under", "#f1e8d6")), "tie": Color(look.get("tie", "#b8433f")), "iris": Color(look.get("iris", "#7a4a26")),
		"lips": Color(look.get("lips", "#c2474f")), "line": skin.darkened(0.42), "stubble": skin.lerp(hair, 0.24), "fade": hair.lerp(skin.darkened(0.3), 0.22), "belt2": coat.darkened(0.22), "apron": Color(look.get("apron", "#f0e8d8")),
		"button": shirt.darkened(0.45) if shirt.v > 0.55 else Color("#e9dfc8"), "strap": coat, "frame": Color(look.get("frame", "#2b2530")),
		"hat": Color(look.get("hat", "#e8c98a")), "band": Color(look.get("band", "#b8433f")), "rib": shirt.darkened(0.12), "towel": Color(look.get("towel", "#b8433f"))}
	var kinds := {}
	var pattern: String = look.get("pattern", "")
	if pattern != "":
		kinds["cloth"] = {"stripe": 6, "checks": 10, "dots": 11}.get(pattern, 0)
	if look.get("denim", pants.b > pants.r * 1.15):
		kinds["pants"] = 7
	if outfit == "bomber":
		colors["rib"] = coat.darkened(0.3)
	elif outfit in ["jacket", "vest"]:
		# Sous le blouson, un maillot (marinière si « under_pattern »).
		colors["rib"] = coat.darkened(0.2)
		if outfit == "jacket":
			colors["cloth"] = Color(look.get("under", "#f1e8d6"))
			kinds["cloth"] = 6 if look.get("under_pattern", "") == "stripe" else 0
			colors["metal"] = Color("#cfd2d6")
	elif outfit == "suit":
		colors["rib"] = shirt.darkened(0.3)
	elif outfit == "uniform":
		colors["tie"] = Color(look.get("tie", "#232a3d"))
		colors["rib"] = Color("#232a3d")
		colors["leather"] = Color("#1f2026")

	# — Jambes —
	var legs: String = look.get("legs", "bare" if outfit == "dress" else "pants")
	var footwear: String = look.get("footwear", {"suit": "dress", "coat": "dress", "dress": "flat", "overalls": "boot", "uniform": "boot"}.get(outfit, "sneaker"))
	var thigh: String = {"shorts": "thigh_shorts", "bare": "thigh_bare"}.get(legs, "thigh_pants")
	var shin: String = {"shorts": "shin_sock" if footwear == "sneaker" else "shin_bare", "bare": "shin_sock" if footwear == "boot" else "shin_bare",
		"cuff": "shin_cuff", "wide": "shin_wide"}.get(legs, "shin_pants")
	for t: Array in [[leg_l, shin_l, -1.0], [leg_r, shin_r, 1.0]]:
		var leg: Node3D = t[0]
		leg.position = HIP * Vector3(1, 1, t[2])
		body.add_child(leg)
		_mesh(leg, [thigh], colors, kinds, TRUNK)
		var low: Node3D = t[1]
		low.position = Vector3(0.004, -THIGH, 0)
		leg.add_child(low)
		_mesh(low, [shin, "shoe_" + footwear], colors, kinds, TRUNK)

	# — Buste et sacs —
	_torso = _mesh(body, ["torso_%s_%s" % [outfit, shape]], colors, kinds, TRUNK)
	_hem = float(HEMS.get(outfit, 0.45))
	for k: String in ["backpack", "bag"]:
		if look.has(k):
			var tint := Color(look[k])
			_mesh(body, ["%s_%s" % [k, shape]], {"cloth": tint, "strap": tint.darkened(0.35), "metal": Color("#d9b65a"), "leather": Color("#6b4426")}, {}, TRUNK)

	# — Foulard noué (étape 40) : sur n'importe quelle tenue —
	if String(look.get("neck", "")) != "":
		var red := Color(look.neck)
		_mesh(body, ["neck_knot_" + shape], {"band": red}, {}, TRUNK)
		tails = _mesh(body, ["neck_tails_" + shape], {"tail": red.darkened(0.08)}, {}, TRUNK)
		tails.position = KNOT[shape] * TRUNK
		if _plain_still:
			_dress(self, _material())

	# — Outils de métier (étape 40) —
	var tools: Array = look.get("gear", [])
	var gear_colors := colors.duplicate()
	gear_colors["band"] = Color(look.get("gear_color", "#a8433a"))
	gear_colors["tie"] = Color(look.get("gear_color", "#a8433a"))
	for t: String in tools:
		if PlantKit.has("gear_%s_%s" % [t, shape]):
			_mesh(body, ["gear_%s_%s" % [t, shape]], gear_colors, {}, TRUNK)
		else:
			_mesh(head, ["headgear_" + t], gear_colors, {})

	# — Bras —
	var sl: Array = SLEEVES[outfit]
	var sleeve: Color = coat if sl[2] == "cloth2" else shirt
	var arm_colors := colors.duplicate()
	arm_colors["cloth"] = sleeve
	arm_colors["rib"] = Color("#e9e0cc") if outfit == "suit" else sleeve.darkened(0.2)
	var arm_kinds := kinds.duplicate()
	if outfit == "jacket":
		arm_kinds.erase("cloth")
	_spread = {"b": 0.2, "f": -0.05}.get(shape, 0.06)
	if outfit in ["coat", "hoodie", "jacket", "vest", "bomber", "hoodup"]:
		_spread += 0.05
	for t: Array in [[arm_l, fore_l, -1.0, "l"], [arm_r, fore_r, 1.0, "r"]]:
		var arm: Node3D = t[0]
		arm.position = SHOULDER * Vector3(1, 1, t[2] * (1.06 if shape == "b" else (0.9 if shape == "f" else 1.0)))
		body.add_child(arm)
		_mesh(arm, ["upper_%s_%s" % [sl[0], t[3]]], arm_colors, arm_kinds, ARM)
		var low: Node3D = t[1]
		low.position = Vector3(0, -UPPER, 0.018 * STOUT * t[2])
		arm.add_child(low)
		_mesh(low, ["fore_%s_%s" % [look.get("sleeves", sl[1]), t[3]]], arm_colors, arm_kinds, ARM)

	# — Tête —
	head.position = Vector3(0, HEAD_Y, 0)
	body.add_child(head)
	_look = look
	_colors = colors
	_put_face("")
	var style: String = look.get("hair_style", "short")
	style = HAIR_ALIAS.get(style, style)
	var hc := colors.duplicate()
	var hk := {}
	if look.has("cap"):
		hc["cloth"] = Color(look.cap)
	hc["cloth2"] = Color(hc["cloth"]).darkened(0.28)
	match style:
		"bowler":
			hc.merge({"hat": Color(look.get("hat", "#26222c")), "band": Color(look.get("band", "#6e3a44"))}, true)
		"beret", "commando":
			hc["cloth2"] = Color(look.get("cap", look.get("coat", "#3f4a6a")))
			hc["rib"] = Color(hc["cloth2"]).darkened(0.35)
			hk["cloth2"] = 8
		"sunhat":
			hc["band"] = Color(look.get("band", shirt))
		"bunny":
			hc["cloth2"] = Color(look.get("hood", look.shirt))
		"beanie":
			hc["cloth2"] = Color(look.get("cap", coat))
			hk = {"cloth2": 8, "white": 8}
		"scarf":
			hc["cloth2"] = Color(look.get("cap", "#b8433f"))
			hk["cloth2"] = 11 if look.get("scarf_dots", false) else 0
		"helmet":
			# Casque de chantier (docker), modelé avec le port.
			hc["hat"] = Color(look.get("helmet", "#d9a33c"))
			hc["band"] = Color(hc["hat"]).darkened(0.45)
		"lid":
			# Casque de deux-roues (étape 41).
			hc["hat"] = Color(look.get("helmet", "#c94f3a"))
			hc["band"] = Color("#24232a")
			hc["cloth2"] = Color(look.get("stripe", "#efe6d2"))
			hc["shiny"] = Color("#2b3038")
			hc["metal"] = Color("#d9d9d4")
		"customs":
			hc["band"] = Color(look.get("band", "#8d2f2f"))
			hc["shiny"] = Color("#181b20")
		"police":
			hc["cloth"] = Color(look.get("cap", shirt))
			hc["cloth2"] = Color("#1d2233")
			hc["metal"] = Color("#e2c063")
	if style in HATS and look.get("hat_hair", "") == "long" and has_piece("hair_%s_long" % style):
		style += "_long"
	if not has_piece("hair_" + style):
		style = "tousled"
	_hair = Node3D.new()
	head.add_child(_hair)
	_locks = _mesh(_hair, ["hair_" + style], hc, hk)
	_lid_hair = [hc, hk, style]
	# Masque (étape 17) : posé sur la tête, visible seulement quand on le met (set_mask).
	var mask: String = look.get("mask", "")
	var made := "mask_%s_%s" % [mask, look.get("head", "a")]
	if not has_piece(made):
		made = "mask_" + mask
	if mask != "" and has_piece(made):
		_mask = Node3D.new()
		_mask.visible = false
		_hides_hair = mask == "balaclava"
		head.add_child(_mask)
		var mc := Color(look.get("mask_color", "#2e2f35"))
		_mesh(_mask, [made], {"cloth": mc, "trim": mc.lightened(0.3), "gold": Color("#d8b45a")}, {"cloth": 8 if mask == "balaclava" else 0})
	if look.has("lid"):
		set_lid(Color(look.lid))
	if look.get("phone", false):
		_phone = Node3D.new()
		_phone.position = Vector3(0.0, 0.12, 0)
		fore_r.add_child(_phone)
		_mesh(_phone, ["phone_0"], {"case": Color("#2f2a3a"), "screen": Color("#8fd6ff")}, {})
	if look.get("torch", false):
		# La lampe est dans la main gauche : la droite reste libre.
		var torch := _mesh(fore_l, ["torch_0"], {}, {})
		torch.position = Vector3(0.03, -0.215, 0.0) * 0.95
	if look.get("clipboard", false):
		_mesh(body, ["clipboard_0"], GEAR_COLORS, {}, TRUNK)
		pose = "check"
	var build: float = look.get("build", 1.0)
	_build = build
	body.scale = Vector3(build, 1, build)
	head.scale = Vector3(1.0 / build, 1, 1.0 / build) * HEAD_SIZE
	size = float(look.get("scale", 1.0)) * SCALE
	scale = Vector3.ONE * size
	# Ombre de contact douce sous la figurine (posée au sol, ne suit pas le corps qui tombe).
	shadow = BlobShadow.make(Vector2(0.62, 0.56) * build, 0.45)
	add_child(shadow)
	animate(0.0, 0.0)


## Ombre au sol (cachée pour un conducteur assis dans sa voiture).
var shadow: MeshInstance3D
var _look := {}
var _colors := {}
var _face: MeshInstance3D
var _shown := ""
var _hop := 0.0
## Où vont les yeux, sur le visage (étape 40) : x vers sa droite, y vers le haut (unités de figurine).
var gaze := Vector2.ZERO
## Expression : "" (normale), "fear" (peur), "angry" (colère), "ko" (assommé), "pain" (coup reçu), "effort" (il frappe). Le visage est remodelé
## avec les yeux, sourcils et bouche qui vont avec ; un seul nouveau visage assemblé par image.
var expression := ""
const EXPRESSIONS := {"fear": {"eyes": "setwide", "brows": "setfear", "mouth": "setopen"}, "angry": {"brows": "setangry", "mouth": "setgrit"},
	"ko": {"eyes": "setshut", "mouth": "set"}, "pain": {"eyes": "setshut", "brows": "setangry", "mouth": "setgrit"},
	"effort": {"brows": "setangry", "mouth": "setgrit"}, "asleep": {"eyes": "setshut"}, "happy": {"mouth": "smile"}}
static var _face_frame := -1


func _face_parts(expr: String) -> Array:
	var h: String = _look.get("head", "a")
	var f: Dictionary = EXPRESSIONS.get(expr, {})
	var out := ["head_" + h, "eyes_%s_%s" % [f.get("eyes", _look.get("eyes", "open")), h],
		"brows_%s_%s" % [f.get("brows", _look.get("brows", "soft")), h], "mouth_%s_%s" % [f.get("mouth", _look.get("mouth", "smile")), h]]
	if String(_look.get("beard", "")) != "":
		out.append("beard_%s_%s" % [_look.beard, h])
	var g: Variant = _look.get("glasses", false)
	if (g is bool and g) or (g is String and g != ""):
		out.append("glasses_" + (String(g) if g is String else "round"))
	return out


func _put_face(expr: String) -> void:
	var face_colors := _colors.duplicate()
	face_colors["hair"] = Color(_look.get("beard_color", _look.get("hair", "#4a3326")))
	var made := _mesh(head, _face_parts(expr), face_colors, {})
	if _face:
		made.material_override = _face.material_override
		made.set_instance_shader_parameter("sway", Vector4(gaze.x, gaze.y, 0, 3))
		_face.queue_free()
	_face = made
	_shown = expr


## Geste tenu par-dessus la marche : "" (aucun), "carry" (les bras portent), "check" (planche à pince),
## "guide" (grands signes au grutier), "pick" (penché sur la terre).
var pose := ""
const GEAR_COLORS := {"wood": Color("#a87a4c"), "plain": Color("#efe9dd"), "metal": Color("#8f969a")}
var _load: Node3D
var _load_model := ""


## Ce que porte un docker devant lui (« carry_crate_0 », « carry_sack_0 », « clipboard_0 »).
func set_load(model: String, on: bool) -> void:
	if on and model != _load_model:
		if _load:
			_load.queue_free()
		_load = Node3D.new()
		_load.position.y = -0.62 * (1.0 - SQUAT)
		body.add_child(_load)
		_mesh(_load, [model], GEAR_COLORS, {})
		_load_model = model
	if _load:
		_load.visible = on


## Petit objet tenu dans la main droite (torchon, billets, sachet…) : modèle « xxx_0 », ou rien.
var _prop: MeshInstance3D
var _prop_id := ""
var _prop_size := 1.0
## L'objet se tient dans la main gauche (celle qu'on voit, quand il est tourné vers la gauche de l'image).
var prop_left := false


func hold_prop(id: String, on := true, tint := Color("#efe4cc")) -> void:
	if not on:
		if _prop and _prop_id == id:
			_prop.visible = false
		return
	var arm := fore_l if prop_left else fore_r
	# (Les objets des rencontres sont un peu grossis : à cette distance, on doit les reconnaître.)
	_prop_size = 1.8 if id == "m_cup_0" else (1.35 if id.begins_with("m_") and id != "m_crook_0" else 1.0)
	if _prop_id != id or _prop == null or _prop.get_parent() != arm:
		if _prop:
			_prop.queue_free()
		_prop = _mesh(arm, [id], {"cloth": tint, "plain": tint, "case": Color("#2f2a3a"), "screen": Color("#8fd6ff"), "blade": Color("#dfe3e6"), "accent": Color("#c5352c"),
			"gold": Color("#dc9a1e")}, {})
		_prop.position = Vector3(0.03, -0.215, 0.0) * 0.95
		_prop_id = id
	_prop.visible = true


## Ses mains sont prises (parapluie, téléphone, caisse, mains en l'air).
func hands_full() -> bool:
	return _hands_up or tasks and tasks.busy() or _prop and _prop.visible and _prop_id != "rag_0" or _umbrella and _umbrella.visible or _phone and _phone.visible or _load and _load.visible


## Parapluie ouvert (pluie) ou rangé ; color : teinte de la toile. Il se déploie d'un coup, et se referme après
## avoir été secoué (étape 40).
func set_umbrella(on: bool, color := Color("#2f3a52")) -> void:
	if on and _umbrella == null:
		_umbrella = Node3D.new()
		_umbrella.position = Vector3(-0.06, 0.12, -0.05)
		body.add_child(_umbrella)
		var tint := {"cloth": color, "strap": Color("#2b2833")}
		_mesh(_umbrella, ["umbrella_0"], tint, {})
		_canopy = Node3D.new()
		_canopy.position = Vector3(0.08, 1.86, 0.07)
		_umbrella.add_child(_canopy)
		_mesh(_canopy, ["umbrella_top_0"], tint, {})
		_open_canopy()
	if _umbrella == null:
		return
	if on:
		_umbrella.visible = true
	if on != _sheltered:
		_sheltered = on
		_shaken = 0.0
		popped = on


var _canopy: Node3D
var _sheltered := false
var _spread_out := 0.0
var _shaken := 0.0
## Il vient de s'ouvrir : le jeu fait entendre le claquement (HandWork).
var popped := false


func _open_canopy() -> void:
	var k := smoothstep(0.0, 1.0, _spread_out) + 0.09 * sin(clampf((_spread_out - 0.7) / 0.3, 0.0, 1.0) * PI)
	_canopy.scale = Vector3(lerpf(0.15, 1.0, k), lerpf(1.9, 1.0, k), lerpf(0.15, 1.0, k))


func _umbrella_step(delta: float) -> void:
	var was := _spread_out
	if _sheltered:
		_spread_out = minf(1.0, _spread_out + delta / (GESTURES.UMBRELLA[0] + GESTURES.UMBRELLA[1]))
	elif _shaken < GESTURES.UMBRELLA_SHAKE and _spread_out > 0.0:
		_shaken += delta
	else:
		_spread_out = maxf(0.0, _spread_out - delta / 0.32)
		if _spread_out <= 0.0:
			_umbrella.visible = false
	if was != _spread_out:
		_open_canopy()
	var shake := sin(_shaken * 42.0) * 0.12 if not _sheltered and _shaken < GESTURES.UMBRELLA_SHAKE else 0.0
	_umbrella.rotation = Vector3(shake, 0, shake * 0.6)
	arm_r.rotation.z += 0.22 * sin(_spread_out * PI) + shake


## Sac de butin en travers du dos (étape 40) : 0 rien, sinon sa grosseur.
var loot_size := 0.0
var _loot: MeshInstance3D


func set_loot(size: float) -> void:
	loot_size = size
	if _loot:
		_loot.queue_free()
		body.remove_child(_loot)
		_loot = null
	if size > 0.0:
		var x := gestures().behind(0.44)
		_loot = _mesh(body, ["lootbag_0"], {}, {})
		_loot.scale = Vector3.ONE * size
		_loot.position = Vector3(-x + 0.012, 0.44, 0)
		_loot.rotation.x = 0.16
	# Ce qui se porte dans le dos recule d'autant.
	gestures().refit()


func set_mask(on: bool) -> void:
	if _mask:
		_mask.visible = on
		# La cagoule couvre toute la tête : les cheveux (et le chapeau) disparaissent dessous.
		_hair.visible = not (on and _hides_hair) and _lid == null


const LONG_HAIR := ["long", "wavy", "braids", "ponytail", "bob", "locks"]


## Couleurs d'un casque de deux-roues.
static func lid_colors(color: Color) -> Dictionary:
	return {"hat": color, "band": Color("#24232a"), "cloth2": Color("#efe6d2") if color.get_luminance() < 0.62 else Color("#b8473a"),
		"shiny": Color("#2b3038"), "metal": Color("#d9d9d4")}


## Il porte un casque de cette couleur (null : il l'enlève, ses cheveux ou son chapeau reviennent).
func set_lid(color: Variant) -> void:
	if _lid:
		_lid.queue_free()
		_lid = null
	if color != null:
		_lid = Node3D.new()
		head.add_child(_lid)
		var hc: Dictionary = (_lid_hair[0] as Dictionary).duplicate()
		hc.merge(lid_colors(color), true)
		var style: String = _lid_hair[2]
		_mesh(_lid, ["hair_lid_long" if style in LONG_HAIR or style.ends_with("_long") else "hair_lid"], hc, _lid_hair[1])
	_hair.visible = _lid == null and not (_mask and _mask.visible and _hides_hair)


func has_lid() -> bool:
	return _lid != null


static var _lids := {}


## Un casque vide, à poser où l'on veut (porte-bagages, mains, trottoir), à l'échelle d'une tête : son nœud se met
## à SCALE pour être à la taille d'un personnage.
static func loose_lid(color: Color) -> MeshInstance3D:
	var key := color.to_html(false)
	if not _lids.has(key):
		var maker := CharacterModel.new({"skin": "#dead85", "shirt": "#808080", "pants": "#444444", "hair": "#2a2020", "hair_style": "crop"})
		var box := Node3D.new()
		_lids[key] = maker._mesh(box, ["hair_lid_bare"], lid_colors(color), {}).mesh
		box.free()
		maker.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _lids[key]
	mi.material_override = _plain_still if _plain_still else _mat_plain
	mi.lod_bias = 0.36
	return mi


static func has_piece(id: String) -> bool:
	return PlantKit.has(id + "_c") or PlantKit.has(id)


## Assemble des pièces en un seul maillage. colors : matériau → couleur ; kinds : matériau → matière.
func _mesh(parent: Node3D, names: Array, colors: Dictionary, kinds: Dictionary, stretch := Vector3.ONE) -> MeshInstance3D:
	names = names.map(func(n: String) -> String: return n + "_c" if PlantKit.has(n + "_c") else n)
	pieces.append_array(names)
	var key := "%s|%.2f" % [",".join(names), snappedf(_rhythm, 0.25)]
	var used := {}
	for n: String in names:
		for part: Dictionary in PlantKit.parts(n):
			var m: String = part.material
			if not used.has(m):
				used[m] = _color_of(m, colors)
				key += "|%s%s%d" % [m, (used[m] as Color).to_html(false), int(kinds.get(m, KIND.get(m, 0)))]
	if not _merged.has(key):
		if _merged.size() > 3000:
			_merged.clear()
		_merged[key] = _merge(names, used, kinds)
	var mi := MeshInstance3D.new()
	mi.mesh = _merged[key]
	mi.material_override = _tucked if _tucked and parent == head else _material()
	# Une figurine fait quelques dizaines de pixels : version allégée dès que l'écart ne se voit plus.
	mi.lod_bias = 0.36
	mi.scale = stretch
	parent.add_child(mi)
	return mi


## Matières sans couleur, rencontrées en assemblant (les essais vérifient qu'il n'y en a pas).
static var strays := {}


static func _color_of(m: String, colors: Dictionary) -> Color:
	if colors.has(m):
		return colors[m]
	if not FIXED.has(m):
		strays[m] = true
	return Color(FIXED.get(m, "#888888"))


func _merge(names: Array, colors: Dictionary, kinds: Dictionary) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	var parts := []
	for n: String in names:
		for part: Dictionary in PlantKit.parts(n):
			var a: Array = part.arrays
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var base := verts.size()
			parts.append([n + "|" + String(part.material), base, a])
			verts.append_array(v)
			norms.append_array(a[Mesh.ARRAY_NORMAL])
			var c := PackedColorArray()
			c.resize(v.size())
			var tint: Color = colors[part.material]
			c.fill(Color(tint.r, tint.g, tint.b, snappedf(_rhythm, 0.25)))
			cols.append_array(c)
			var uv: Variant = a[Mesh.ARRAY_TEX_UV]
			if uv == null or (uv as PackedVector2Array).size() != v.size():
				# Objets sans ombre de creux (armes, téléphone, parapluie).
				var u := PackedVector2Array()
				u.resize(v.size())
				u.fill(Vector2(0, 1))
				uv = u
			uvs.append_array(uv)
			var k := PackedVector2Array()
			k.resize(v.size())
			k.fill(Vector2(kinds.get(part.material, KIND.get(part.material, 0)), 0))
			uv2s.append_array(k)
			for i: int in a[Mesh.ARRAY_INDEX]:
				idx.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := MeshLod.build(arrays, parts)
	mesh.set_meta("made_of", names.duplicate())
	return mesh


## Le haut de sa tête, coiffure ou chapeau compris (au repos, unités de figurine) : de quoi l'asseoir sous un toit.
func crown() -> float:
	var top := HEAD_TOP
	for mi: MeshInstance3D in head.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.visible:
			top = maxf(top, HEAD_Y + ((head.transform * mi.transform) * mi.mesh.get_aabb()).end.y - head.position.y)
	return top


## Les points d'une de ses pièces, sans rien demander à la carte graphique (elle ferait attendre toute l'image).
static func points_of(mesh: Mesh) -> PackedVector3Array:
	if not mesh.has_meta("made_of"):
		return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var all := PackedVector3Array()
	for n: String in mesh.get_meta("made_of"):
		for part: Dictionary in PlantKit.parts(n):
			all.append_array(part.arrays[Mesh.ARRAY_VERTEX])
	return all


func _material() -> ShaderMaterial:
	if _mat_plain == null:
		# Toutes les figurines se marquent à l'écran : la silhouette du joueur ne se dessine ni sur lui-même, ni sur
		# quelqu'un qui passe devant lui, seulement à travers les murs.
		var marked := Shader.new()
		marked.code = FIGURE_SHADER.code.replace("cull_back;", "cull_back;\nstencil_mode write, compare_always, 1;")
		_mat_plain = ShaderMaterial.new()
		_mat_plain.shader = marked
		_mat_xray = ShaderMaterial.new()
		_mat_xray.shader = marked
		var ghost := ShaderMaterial.new()
		ghost.shader = XRAY_SHADER
		_mat_xray.next_pass = ghost
		for m: ShaderMaterial in [_mat_plain, _mat_xray]:
			m.set_shader_parameter("deep", 0.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)
		_mat_xray.set_shader_parameter("edge", 1.0)
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			var still := Shader.new()
			still.code = marked.code.replace("#include", "#define STILL\n#include")
			_plain_still = _mat_plain.duplicate() as ShaderMaterial
			_plain_still.shader = still
		set_sky(_sky)
	if _plain_still and not _xray and tails == null:
		return _plain_still
	return _mat_xray if _xray else _mat_plain


## Donne à une pièce ce qui la déforme (figure_move.gdshaderinc). Dans le navigateur, une pièce au repos rend sa place.
func _move_piece(piece: MeshInstance3D, v: Vector4) -> void:
	if _plain_still and not _xray and tails == null:
		if piece.material_override == _plain_still or piece.material_override == _mat_plain:
			piece.material_override = _plain_still if Vector3(v.x, v.y, v.z).length_squared() < 1e-6 else _mat_plain
	piece.set_instance_shader_parameter("sway", v)


## À terre : le sol (hauteur = x + y * X + z * Z dans le monde), où s'écrasent tissu, mèches et joues ; NAN : relevé.
var _pressed := false


func press(ground: Vector3) -> void:
	var on := not is_nan(ground.x)
	if not on and not _pressed:
		return
	_pressed = on
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mi == tails or mi.material_override != _mat_plain and mi.material_override != _plain_still and mi.material_override != _mat_xray:
			continue
		if on:
			if _plain_still and mi.material_override == _plain_still:
				mi.material_override = _mat_plain
			mi.set_instance_shader_parameter("sway", Vector4(ground.x, ground.y, ground.z, 5.0))
		else:
			_move_piece(mi, Vector4.ZERO)


## Dans une voiture fermée : les parois de l'habitacle (repère de la tête). Coiffure et chapeau s'y tassent.
var _walls := PackedVector4Array()
var _tucked: ShaderMaterial
static var _tight_mats := {}


func tuck(planes: PackedVector4Array) -> void:
	_walls = planes
	_tucked = _tight(planes)
	_dress(head, _tucked)


## Une matière par habitacle et par taille de conducteur, gardée d'une voiture à l'autre.
func _tight(planes: PackedVector4Array) -> ShaderMaterial:
	var key := "%s%s" % [_xray, planes]
	if not _tight_mats.has(key):
		if _tight_mats.size() > 200:
			_tight_mats.clear()
		var m := _material().duplicate() as ShaderMaterial
		if m.next_pass:
			m.next_pass = m.next_pass.duplicate()
		for one: ShaderMaterial in [m, m.next_pass]:
			if one:
				one.set_shader_parameter("cabin", planes)
				one.set_shader_parameter("walls", planes.size())
		_tight_mats[key] = m
	return _tight_mats[key]


## Silhouette visible à travers les murs, ou non (le joueur monte dans une voiture).
func set_xray(on: bool) -> void:
	_xray = on
	_dress(self, _material())


func xray() -> bool:
	return _xray


## Ombre portée du soleil : seulement pour les figurines proches (les autres gardent leur ombre de contact).
func set_shadow(on: bool) -> void:
	if int(on) == _casts:
		return
	_casts = int(on)
	var todo: Array[Node] = [body]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		# Les bras d'un passant n'ajoutent rien à son ombre au sol : ils n'en portent pas (autant de dessins en moins).
		if n in [arm_l, arm_r]:
			_mute(n)
			for c in n.get_children():
				todo.erase(c)
			continue
		if n is MeshInstance3D and n != shadow:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## -1 : jamais réglé (le joueur : tout porte une ombre) ; 0 ou 1 pour les passants.
var _casts := -1


func _mute(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_mute(c)


## Couleur du ciel dans les reflets (jour, soir, nuit).
static func set_sky(c: Color) -> void:
	_sky = c
	if _mat_plain:
		for m: ShaderMaterial in [_mat_plain, _mat_xray, _plain_still]:
			if m == null:
				continue
			m.set_shader_parameter("sky", c)
	for m: ShaderMaterial in _tight_mats.values():
		m.set_shader_parameter("sky", c)


## Couleurs des armes modelées (tools/blender/accessories.py), par matériau.
const WEAPON_COLORS := {"wood": "#c48e63", "grip": "#3b3550", "metal": "#4a4a55", "blade": "#dfe3ee", "accent": "#ffd84a"}


## Gestes en plus de la marche (étape 39, témoin 2) : créés au premier besoin.
var acts: FigureActs


func gestures() -> FigureActs:
	if acts == null:
		acts = FigureActs.new(self)
	return acts


## Posture, attente, regard, douleur, chute (étape 40) : le héros pour l'instant.
var life: FigureLife


func vital() -> FigureLife:
	if life == null:
		life = FigureLife.new(self)
	return life


## Ses pieds, plantés au sol quand il est à l'arrêt.
var feet: FigureFeet


func set_gaze(to: Vector2) -> void:
	gaze = to
	if _face:
		_move_piece(_face, Vector4(to.x, to.y, 0, 3))


## Payer, ramasser, porter, forcer… (étape 40) : créé au premier geste.
var tasks: FigureTasks
## L'objet qu'il a en main ne disparaît pas avec le geste (sachet d'un client qui s'en va).
var keep_prop := false


func hands() -> FigureTasks:
	if tasks == null:
		tasks = FigureTasks.new(self)
	return tasks


## Le héros, et les habitants refaits (« role ») : posture, regard, petits gestes (FigureLife).
var alive: bool:
	get: return supple or role != ""
var role := ""
var _hands_up := false
## Il a déjà eu une arme : FigureActs la sort, la porte et la range, comme pour le héros.
var handy := false


## Change l'objet tenu en main : on le sort et on le range d'un geste (FigureActs).
func set_weapon(id: String) -> void:
	if id == "":
		id = "fists"
	if not supple and not handy:
		if id == "fists":
			return
		handy = true
	if supple or handy:
		gestures().want = id
		if _held == null and supple:
			acts.ready_now()
			if _held == null:
				_hold(id)


func _hold(id: String) -> void:
	weapon = id
	if _held:
		_held.queue_free()
	_held = Node3D.new()
	_held.position = HAND
	fore_r.add_child(_held)
	moving = _weapon_mesh(_held, id, true)


## Pièce mobile de l'arme en main (culasse, pompe, barillet) : FigureActs la fait reculer ou tourner.
var moving: MeshInstance3D


## apart : la pièce mobile est à part, et c'est elle qu'on renvoie (null si l'arme n'en a pas).
func _weapon_mesh(parent: Node3D, id: String, apart := false) -> MeshInstance3D:
	if not PlantKit.has("weapon_" + id):
		return null
	var tint := {}
	for k: String in WEAPON_COLORS:
		tint[k] = Color(WEAPON_COLORS[k])
	var names := weapon_parts(id)
	if not apart:
		_mesh(parent, names, tint, {"grip": 3})
		return null
	_mesh(parent, [names[0]], tint, {"grip": 3})
	return _mesh(parent, [names[1]], tint, {"grip": 3}) if names.size() > 1 else null


## Où est sa main droite, dans le monde.
func hand_point() -> Vector3:
	return fore_r.global_transform * HAND


static func weapon_parts(id: String) -> Array:
	return ["weapon_" + id, "weapon_%s_move" % id] if PlantKit.has("weapon_%s_move" % id) else ["weapon_" + id]


## Lance l'animation d'attaque. kind : "melee", "stun" ou "gun".
func attack(kind: String, heavy := false, away := INF) -> void:
	_swing_kind = kind
	if kind == "throw":
		# Lancé par-dessus l'épaule (étape 40) : la main part vide, il en reprend un ensuite.
		if acts and not acts.in_hand():
			acts.ready_now()
		hands().begin("toss")
	elif kind == "melee":
		gestures().strike(weapon, heavy, away)
	else:
		aim = 0.7
		if acts:
			if not acts.in_hand():
				# Il tire avant d'avoir fini de la sortir.
				acts.ready_now()
			acts.kick(weapon)


## Opacité (0 → 1) : pour faire disparaître doucement une figurine.
func set_alpha(a: float) -> void:
	if is_equal_approx(a, _alpha):
		return
	_alpha = a
	var m := _material()
	if a < 1.0:
		if _fading == null:
			_fading = m.duplicate() as ShaderMaterial
		_fading.set_shader_parameter("fade", a)
		m = _fading
	_dress(self, m)


var _fading: ShaderMaterial


func _dress(n: Node, m: Material) -> void:
	if n == head and _tucked:
		_tucked = _tight(_walls)
		m = _tucked
	for c in n.get_children():
		# L'ombre au sol garde sa propre matière (sinon : un carré blanc sous les pieds).
		if c == shadow:
			continue
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = m
		_dress(c, m)


## À vélo (hanches sur la selle, pieds sur les pédales qui tournent) ou debout sur la trottinette :
## le buste se penche, les mains tiennent le guidon.
func _ride() -> void:
	var lean := 0.3 if riding else 0.1
	if _foot_shown > 0.01:
		lean *= 1.0 - 0.45 * _foot_shown
	body.rotation = Vector3(0, 0, -lean)
	# Le buste se penche autour des hanches, qui restent sur la selle.
	body.position = Vector3(-HIP.y * sin(lean), HIP.y * (1.0 - cos(lean)), 0)
	head.rotation = Vector3(0, head.rotation.y * 0.5, lean * 0.85)
	var feet := [pedals + Vector2.from_angle(crank) * crank_r, pedals - Vector2.from_angle(crank) * crank_r]
	if scooting:
		body.position.y -= 0.012
		feet = [Vector2(0.1, 0.0), Vector2(-0.09, 0.0)]
	# À l'arrêt, un pied par terre du côté où l'on penche (étape 40).
	feet[0] = (feet[0] as Vector2).lerp(Vector2(0.03, foot_floor - (0.035 if riding else 0.0)), _foot_shown)
	for i in 2:
		var leg: Node3D = [leg_l, leg_r][i]
		var shin: Node3D = [shin_l, shin_r][i]
		var a := _bend(_to_body(feet[i] + Vector2(-0.02, 0.0)) - Vector2(HIP.x, HIP.y), THIGH, SHIN, leg)
		leg.rotation = Vector3(0.3 * _foot_shown if i == 0 else 0.0, 0, a.x + a.y)
		shin.rotation = Vector3(0, 0, -a.y - a.z)
	for i in 2:
		var arm: Node3D = [arm_l, arm_r][i]
		var fore: Node3D = [fore_l, fore_r][i]
		var a := _bend(_to_body(grip) - Vector2(SHOULDER.x, SHOULDER.y), UPPER, FORE, arm)
		arm.rotation = Vector3(0, 0, a.x - a.y)
		fore.rotation = Vector3(0, 0, a.y + a.z)


## À califourchon : bassin sur la selle, buste penché, mains au guidon (elles le suivent quand il tourne), genoux de part
## et d'autre, un pied par terre à l'arrêt, debout sur les repose-pieds quand ça secoue.
func _straddle() -> void:
	var lean: float = astride.lean
	lean = lerpf(lean + tucked_low * 0.3 + stand_tall * 0.16, lean * 0.45, _foot_shown)
	var hip := Vector3(0, HIP.y, 0)
	body.rotation = Vector3(side_lean, 0, -lean)
	body.position = hip + Vector3(-0.03 * tucked_low + 0.05 * stand_tall, 0.1 * stand_tall, side_lean * 0.16 - 0.03 * _foot_shown) - body.basis * hip
	head.rotation = Vector3(-side_lean * 0.7, clampf(head.rotation.y * 0.4 * (1.0 - tucked_low) + bar * 0.9 + side_lean * 0.5, -0.6, 0.6), lean * 0.9)
	var back := body.transform.affine_inverse()
	var turn := Basis((astride.axis as Vector3).normalized(), bar)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var g: Vector3 = astride.grip
		var hand: Vector3 = (astride.pivot as Vector3) + turn * (Vector3(g.x, g.y, g.z * side) - (astride.pivot as Vector3))
		_limb([arm_l, arm_r][i], [fore_l, fore_r][i], UPPER, FORE, back * hand, Vector3(-0.35, -0.55, side * 0.9), 1.0)
		var peg: Vector3 = astride.peg
		var foot := Vector3(peg.x, peg.y, peg.z * side)
		if i == 0:
			foot = foot.lerp(Vector3(peg.x * 0.4 + 0.06, foot_floor + 0.02, -(HIP.z + 0.17)), _foot_shown)
		_limb([leg_l, leg_r][i], [shin_l, shin_r][i], THIGH, SHIN, back * foot, Vector3(1.0, 0.25, side * float(astride.get("knees", 0.55))), -1.0)


## Membre à deux segments qui atteint un point (repère du corps), articulation du milieu poussée vers pole. bend : 1 un
## bras (l'avant-bras se replie devant), -1 une jambe (le mollet part derrière). Il s'allonge un peu s'il est trop court.
func _limb(limb: Node3D, low: Node3D, l1: float, l2: float, to: Vector3, pole: Vector3, bend: float) -> void:
	var t := to - limb.position
	var k := clampf(t.length() / (l1 + l2 - 0.004), 1.0, 1.4)
	l1 *= k
	l2 *= k
	var d := clampf(t.length(), absf(l1 - l2) + 0.03, l1 + l2 - 0.003)
	var dir := t.normalized()
	var out := (pole - dir * pole.dot(dir)).normalized()
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var u := (dir * cos(a) + out * sin(a)).normalized()
	var f := (dir * d - u * l1).normalized()
	var hinge := u.cross(f) * bend
	if hinge.length() < 0.001:
		hinge = Vector3(0, 0, 1)
	hinge = hinge.normalized()
	limb.basis = Basis((-u).cross(hinge), -u, hinge).orthonormalized().scaled_local(Vector3.ONE * k)
	low.rotation = Vector3(0, 0, u.angle_to(f) * bend)


## Pied à terre (0 : sur la pédale, 1 : au sol) et hauteur du sol sous ses pieds (échelle du personnage).
var foot_down := 0.0:
	set(v):
		foot_down = v
		_foot_shown = smoothstep(0.0, 1.0, v)
var _foot_shown := 0.0
var foot_floor := 0.0


## Point (pieds, échelle du personnage) → repère du corps penché.
func _to_body(p: Vector2) -> Vector2:
	return (p - Vector2(body.position.x, body.position.y)).rotated(-body.rotation.z)


## Membre à deux segments qui atteint « to » (depuis l'épaule ou la hanche) : x = direction,
## y = écart du premier segment, z = pli restant du second.
## limb : ce membre s'allonge un peu si « to » est trop loin (pédale en bas, guidon large).
static func _bend(to: Vector2, l1: float, l2: float, limb: Node3D = null) -> Vector3:
	if limb:
		var k := clampf(to.length() / (l1 + l2 - 0.004), 1.0, 1.45)
		limb.scale = Vector3.ONE * k
		to /= k
	var d := clampf(to.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.002)
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var b := acos(clampf((l2 * l2 + d * d - l1 * l1) / (2.0 * l2 * d), -1.0, 1.0))
	return Vector3(atan2(to.x, -to.y), a, b)


## Le joueur : gestes liés les uns aux autres (inertie, ressorts, passages en douceur d'une pose à l'autre).
## Les passants s'en passent : on ne le voit pas de loin, et ils sont nombreux.
var supple := false
var _pace := 0.0
## Cadence (rad/s : deux pas par tour) et entrée dans la marche (0 à l'arrêt, 1 lancé).
var cadence := 8.0
var _onset := 0.0
## Il se déplace à petits pas sans se tourner (bagarre).
var shuffle := false
var _slow_pace := 0.0
var _yaw_was := 0.0
var _spin := 0.0
var _step_squash := 0.0
## Saut (étape 34) : en l'air ou non, vitesse verticale (m/s), hauteur au-dessus de ce qui est dessous (m).
var airborne := false
var rise := 0.0
var lift := 0.0
## Dans l'eau (étape 35) : 1 à la nage, 2 sous l'eau ; on passe de l'un à l'autre en souplesse.
var swim := 0.0
## Rotation voulue autour du ventre (rad ; négatif : en avant) : plongeon, salto. Rien à voir avec une chute (tumble).
var flip := 0.0
var _air_k := 0.0
## Ressort d'écrasement : négatif = tassé (retombée), positif = étiré (envol).
var _squash := 0.0
var _squash_v := 0.0
var _build := 1.0
## Sa taille debout. (Assis dans une voiture, la figurine est plus petite : en descendant, elle revient à celle-ci.)
var size := SCALE
## Hors de l'écran : inutile de bouger bras et jambes (étape 34).
var unseen := false
var _joints: Array[Node3D] = []
var _pose: Array[Quaternion] = []


## Cheveux et tissu : poussés à l'opposé du mouvement, avec un temps de retard.
func _drift(delta: float) -> void:
	if delta <= 0.0 or not is_inside_tree():
		return
	var at := global_position
	var vel := (at - _was_at) / delta if _was_at != Vector3.INF else Vector3.ZERO
	_was_at = at
	if _pressed:
		if tails:
			vital().scarf(delta, vel)
		return
	if vel.length() > 25.0:
		# Déplacé d'un coup (retour près du joueur) : rien ne vole.
		vel = Vector3.ZERO
	if tails:
		vital().scarf(delta, vel)
	var dt := minf(delta, 0.033)
	var goal := (-vel * SWAY_BY_SPEED).limit_length(SWAY_MAX)
	_sway_v += ((goal - _sway) * SWAY_STIFF - _sway_v * SWAY_DAMP) * dt
	_sway = (_sway + _sway_v * dt).limit_length(SWAY_MAX)
	if _sway.length_squared() < 1e-6 and _swaying == false:
		return
	_swaying = _sway.length_squared() >= 1e-6
	if _torso:
		_move_piece(_torso, Vector4(_sway.x, _sway.y * 0.4, _sway.z, 2.0) * Vector4(_hem, _hem, _hem, 1.0))
	if _locks:
		_move_piece(_locks, Vector4(_sway.x, _sway.y * 0.4, _sway.z, 1.0) * Vector4(0.8, 0.8, 0.8, 1.0))


var _swaying := false


## Retombée : la figurine se tasse puis rebondit (weight : 0…1).
func bounce(weight: float) -> void:
	_squash_v -= 1.2 + 2.6 * weight


## Hauteur du point le plus bas du corps (crâne, dos, semelles) au-dessus du point où se tient la figurine.
func _lowest() -> float:
	var trunk := pivot.transform * body.transform
	var low := INF
	# Le corps tassé l'est aussi dans son épaisseur, dans le sens où il est tassé.
	var flat := lerpf(1.0, body.scale.y, absf(trunk.basis.y.normalized().y))
	for b: Array in BACK:
		low = minf(low, (trunk * (b[0] as Vector3)).y - float(b[1]) * flat)
	low = minf(low, (trunk * (head.transform * (SKULL[0] as Vector3))).y - float(SKULL[1]) * flat)
	for shin: Node3D in [shin_l, shin_r]:
		var foot := trunk * ((shin.get_parent() as Node3D).transform * shin.transform)
		for at: Vector3 in FigureLife.SOLE:
			low = minf(low, (foot * at).y)
	return low


## En l'air : un genou monte, les bras s'ouvrent ; les jambes se tendent vers le sol en redescendant.
func _airborne_pose(delta: float) -> void:
	_air_k = move_toward(_air_k, 1.0 if airborne else 0.0, delta * (11.0 if airborne else 9.0))
	if _air_k > 0.0:
		var k := smoothstep(0.0, 1.0, _air_k)
		var down := smoothstep(2.5, -5.0, rise)
		leg_l.rotation.z = lerpf(leg_l.rotation.z, lerpf(1.15, 0.55, down), k)
		shin_l.rotation.z = lerpf(shin_l.rotation.z, lerpf(-1.35, -0.45, down), k)
		leg_r.rotation.z = lerpf(leg_r.rotation.z, lerpf(-0.35, 0.12, down), k)
		shin_r.rotation.z = lerpf(shin_r.rotation.z, lerpf(-0.75, -0.3, down), k)
		var open := lerpf(0.55, 1.15, down)
		arm_l.rotation = arm_l.rotation.lerp(Vector3(open, 0, 0.5), k)
		arm_r.rotation = arm_r.rotation.lerp(Vector3(-open, 0, 0.35), k)
		fore_l.rotation.z = lerpf(fore_l.rotation.z, 0.55, k)
		fore_r.rotation.z = lerpf(fore_r.rotation.z, 0.55, k)
		body.rotation.z = lerpf(body.rotation.z, lerpf(-0.16, -0.04, down), k)
	var dt := minf(delta, 0.033)
	var goal := clampf(rise * 0.014, -0.02, 0.09) if airborne else 0.0
	_squash_v += ((goal - _squash) * 260.0 - _squash_v * 19.0) * dt
	_squash = clampf(_squash + _squash_v * dt, -0.24, 0.16)
	var girth := _build * (1.0 - _squash * 0.45)
	body.scale = Vector3(girth, 1.0 + _squash + _step_squash * (1.0 - _air_k), girth)
	if shadow:
		# L'ombre reste par terre et se resserre quand il monte.
		shadow.position.y = 0.03 - lift / maxf(0.1, scale.y)
		shadow.scale = Vector3.ONE * (1.0 - clampf(lift * 0.22, 0.0, 0.4))


## Chaque articulation rejoint sa nouvelle pose en un instant au lieu d'y sauter, par le plus court chemin et jamais plus
## vite que SNAP (rad/s), sauf pour un coup.
const SNAP := 32.0


func _settle(delta: float, rate: float) -> void:
	if _joints.is_empty():
		_joints = [arm_l, arm_r, fore_l, fore_r, leg_l, leg_r, shin_l, shin_r, head, body]
		_pose.clear()
		for j in _joints:
			_pose.append(j.quaternion)
		return
	var k := 1.0 - exp(-rate * delta)
	var most := INF if acts and acts.striking() else SNAP * delta
	for i in _joints.size():
		var to := _joints[i].quaternion
		var part := k
		if most < INF:
			var gap := _pose[i].angle_to(to) * k
			if gap > most:
				part = k * most / gap
		_pose[i] = _pose[i].slerp(to, part)
		_joints[i].quaternion = _pose[i]


## La démarche du héros (étape 35, mesurée sur la vidéo du porteur) : il se dandine d'une jambe sur l'autre,
## rebondit et se tasse à chaque pas, les bras écartés du corps, coudes pliés, qui battent en alternance.
## Le buste mène, la tête reste d'aplomb au-dessus (elle regarde le virage avant lui) : c'est ce qui évite
## l'effet de balancier d'une grosse tête.
func _lively(speed: float, moving: float, run: float, delta: float) -> void:
	var life := Gait.life
	var dt := maxf(delta, 0.0001)
	# Élan : le corps se couche un peu vers l'avant au départ, se redresse, puis se retient à l'arrêt.
	_slow_pace = lerpf(_slow_pace, speed, 1.0 - exp(-7.0 * delta))
	var surge := clampf((speed - _slow_pace) / 6.0, -1.0, 1.0)
	# Virage (vers la droite : positif), adouci.
	var spin := clampf(-angle_difference(_yaw_was, rotation.y) / dt, -14.0, 14.0) if delta > 0.0 else 0.0
	_yaw_was = rotation.y
	_spin = lerpf(_spin, spin, 1.0 - exp(-12.0 * delta))
	var turn := clampf(_spin / 9.0, -1.0, 1.0) * moving
	var s := sin(phase)
	var c := cos(phase)
	# Deux rebonds par foulée : haut quand les jambes se croisent, bas quand le pied se pose.
	var beat := cos(phase * 2.0)
	var amount := moving * life
	body.position.y = (0.5 + 0.5 * beat) * lerpf(0.032, 0.06, run) * amount - 0.012 * moving
	body.position.z = c * 0.012 * amount
	_step_squash = beat * lerpf(0.014, 0.024, run) * amount
	var pitch := (-0.05 * moving - 0.09 * run - 0.13 * surge) * life
	var waddle := c * lerpf(0.034, 0.03, run) * amount
	var bank := turn * 0.075 * life
	var glance := head.rotation.y + body.rotation.y * 0.9
	body.rotation = Vector3(waddle + bank, s * lerpf(0.17, 0.22, run) * amount, pitch)
	# La tête compense presque tout, garde un soupçon de dandinement et se tourne la première.
	head.rotation.x = -waddle * 0.62 - bank
	head.rotation.y = glance - body.rotation.y * 0.88 - turn * 0.3 * life
	head.rotation.z = -pitch * 0.85 + 0.025 * sin(phase * 2.0 - 0.9) * amount
	# Bras : écartés, coudes pliés ; l'avant-bras suit avec un temps de retard.
	var open := _spread + 0.24 * amount
	var swing_arm := lerpf(0.62, 0.95, run) * moving * lerpf(0.55, 1.0, minf(1.0, life))
	var late := sin(phase - 0.55)
	arm_l.rotation = Vector3(open + arm_l.rotation.x - _spread, 0, -s * swing_arm + 0.12 * amount - surge * 0.35 * life)
	arm_r.rotation = Vector3(-open + arm_r.rotation.x + _spread, 0, s * swing_arm + 0.12 * amount - surge * 0.35 * life)
	var elbow := 0.18 + lerpf(0.62, 1.05, run) * moving
	fore_l.rotation = Vector3(0, 0, elbow - late * 0.38 * amount)
	fore_r.rotation = Vector3(0, 0, elbow + late * 0.38 * amount)


## Anime la marche (selon la vitesse) et la chute (0 debout … 1 à terre). wave : salut de la main.
## tumble : rotation en plus (corps projeté qui tourne, ou qui titube).
func animate(speed: float, delta: float, fall := 0.0, wave := 0.0, hands_up := false, tumble := 0.0) -> void:
	_time += delta
	if unseen:
		return
	if shuffle:
		# De côté ou à reculons, en garde : des petits pas (FigureFeet), pas la marche.
		speed = 0.0
	if supple and delta > 0.0:
		_pace = lerpf(_pace, speed, 1.0 - exp(-30.0 * delta))
		speed = _pace
	elif not supple:
		_pace = speed
	# Il part : la foulée commence par le pied resté derrière, bras au repos, et le haut du corps y entre en un instant.
	if speed < GESTURES.PLANT.speed:
		_onset = 0.0
	elif _onset <= 0.0 and delta > 0.0:
		phase = 0.0 if feet == null or feet.trails(0, global_basis.x) else PI
	_onset = minf(1.0, _onset + delta / GESTURES.STRIDE.onset) if speed >= GESTURES.PLANT.speed else 0.0
	var moving := minf(1.0, speed / 1.6) * (smoothstep(0.0, 1.0, _onset) if _onset > 0.0 else 1.0)
	var run := smoothstep(7.0, 9.2, speed) if supple else smoothstep(2.6, 5.5, speed)
	# Le joueur trottine : cinq pas par seconde en marchant, six en courant (mesuré sur la vidéo).
	cadence = (8.0 + speed * 1.2) if supple else (3.6 + speed * lerpf(2.7, 1.9, run))
	phase += delta * cadence
	var s := sin(phase)
	var stride := (lerpf(0.7, 0.98, run) if supple else lerpf(0.52, 0.95, run)) * moving
	if feet and speed >= GESTURES.PLANT.speed:
		# L'appui dure le temps que le corps passe au-dessus du pied ; la foulée s'ouvre juste ce qu'il faut pour ça.
		var part := clampf(2.0 * GESTURES.STRIDE.reach * scale.x / (speed * TAU / cadence), GESTURES.STRIDE.ground[0], GESTURES.STRIDE.ground[1])
		feet.half = part * PI
		if not supple:
			var reach := minf(GESTURES.STRIDE.reach, speed / scale.x * feet.half / cadence)
			stride = lerpf(asin(reach / (THIGH + SHIN)) / sin(minf(feet.half, PI * 0.5)), stride, run)
	# Jambes : la cuisse balance, le genou plie quand la jambe revient vers l'avant.
	leg_l.rotation = Vector3(0, 0, s * stride + run * 0.12)
	leg_r.rotation = Vector3(0, 0, -s * stride + run * 0.12)
	var fold := lerpf(1.15 if supple else 0.8, 1.5, run)
	shin_l.rotation.z = -(0.08 + fold * maxf(0.0, cos(phase + 0.4))) * moving
	shin_r.rotation.z = -(0.08 + fold * maxf(0.0, -cos(phase + 0.4))) * moving
	leg_l.scale = Vector3.ONE
	leg_r.scale = Vector3.ONE
	leg_l.position.y = HIP.y
	leg_r.position.y = HIP.y
	# Le genou passe un peu plus haut devant : le pied ne racle pas en revenant.
	for i in 2:
		var pass_by := wrapf(phase - 0.55 - PI * i, -PI, PI) / 1.3
		if absf(pass_by) < 1.0:
			var up := (0.5 + 0.5 * cos(pass_by * PI)) * moving
			(leg_l if i == 0 else leg_r).rotation.z += 0.35 * up
			(shin_l if i == 0 else shin_r).rotation.z -= 0.45 * up
	# Bras : à l'opposé des jambes, coudes pliés en courant.
	var breath := sin(_time * (1.5 + _rhythm * 0.5))
	var still := 1.0 - moving
	arm_l.rotation = Vector3(_spread + breath * 0.02 * still, 0, -s * stride * 0.85)
	arm_r.rotation = Vector3(-_spread - breath * 0.02 * still, 0, s * stride * 0.85)
	var elbow := lerpf(0.16, 0.3, moving) + run * 1.15
	fore_l.rotation = Vector3(0, 0, elbow + maxf(0.0, -s) * 0.3 * moving)
	fore_r.rotation = Vector3(0, 0, elbow + maxf(0.0, s) * 0.3 * moving)
	# Corps : rebond, épaules qui tournent, buste penché en courant, respiration à l'arrêt.
	body.position.y = absf(cos(phase)) * lerpf(0.022, 0.06, run) * moving - 0.012 * moving
	body.rotation = Vector3(sin(phase) * 0.035 * moving, s * lerpf(0.1, 0.16, run) * moving, -0.03 * moving - run * 0.13)
	head.position = Vector3(0, HEAD_Y + breath * 0.004 * still, 0)
	# La tête reste droite quand le corps tourne ; à l'arrêt, on regarde autour de soi.
	var glance := sin(_time * 0.37 + _rhythm * 9.0) * smoothstep(0.35, 0.8, absf(sin(_time * 0.21 + _rhythm * 4.0)))
	head.rotation = Vector3(0, -body.rotation.y * 0.9 + glance * 0.32 * still, run * 0.1 + 0.03 * sin(phase * 2.0) * moving)
	if alive:
		body.position.x = 0.0
		body.position.z = 0.0
	if supple:
		_lively(speed, moving, run, delta)
	if alive:
		vital().stance(delta, moving)
		if supple:
			expression = life.face()
		elif life.face() != "":
			expression = life.face()
	if expression != _shown and Engine.get_process_frames() != _face_frame:
		_face_frame = Engine.get_process_frames()
		if expression == "fear":
			# Sursaut quand il prend peur.
			_hop = 1.0
		_put_face(expression)
	if _hop > 0.0:
		_hop = maxf(0.0, _hop - delta * 3.5)
		body.position.y += sin(_hop * PI) * 0.22
	body.scale.y = 1.0
	if wave > 0.0:
		arm_r.rotation.z = lerpf(arm_r.rotation.z, 2.3, wave)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.6, wave)
		fore_r.rotation = Vector3(sin(_time * 11.0) * 0.45 * wave, 0, lerpf(fore_r.rotation.z, 0.35, wave))
	pivot.rotation = Vector3(0, 0, fall * PI / 2.1 + tumble)
	pivot.position.y = fall * 0.15
	pivot.position.x = 0.0
	if life and life.lying > 0.0:
		# FigureLife le couche et le relève ; projeté, il tourne autour de son ventre.
		var belly := Vector2(-0.2, 0.3)
		var off := belly - belly.rotated(tumble)
		pivot.rotation.z = tumble
		pivot.position = Vector3(off.x, off.y, 0)
	elif fall > 0.1:
		# À terre : membres relâchés.
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.9, fall)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.1, fall)
		shin_l.rotation.z = lerpf(shin_l.rotation.z, -0.6, fall)
	if flip != 0.0:
		# Un plongeon, un salto : il tourne autour de son ventre.
		var mid := Vector2(0.0, 0.62)
		var gap := mid - mid.rotated(flip)
		pivot.rotation.z += flip
		pivot.position += Vector3(gap.x, gap.y, 0)
	if supple:
		_airborne_pose(delta)
	if roll > 0.0:
		# Culbute en avant, roulé en boule : il passe sur l'épaule, le menton rentré, et ce qui est le plus bas (la
		# tête, le dos ou les semelles) pose toujours sur le sol, jamais dedans.
		var ball := sin(roll * PI)
		body.scale.y = 1.0 - 0.25 * ball
		head.rotation.z -= 0.75 * ball
		head.position += Vector3(0.17, -0.2, 0) * ball
		pivot.rotation.z -= roll * TAU
		pivot.rotation.x = 0.45 * ball
		for t: Array in [[leg_l, shin_l], [leg_r, shin_r]]:
			(t[0] as Node3D).rotation.z = lerpf((t[0] as Node3D).rotation.z, 1.7, ball)
			(t[1] as Node3D).rotation.z = lerpf((t[1] as Node3D).rotation.z, -1.9, ball)
		for t: Array in [[arm_l, fore_l], [arm_r, fore_r]]:
			(t[0] as Node3D).rotation.z = lerpf((t[0] as Node3D).rotation.z, 0.9, ball)
			(t[1] as Node3D).rotation.z = lerpf((t[1] as Node3D).rotation.z, 1.4, ball)
		pivot.position.y -= _lowest()
		pivot.position.x += (BELLY - pivot.basis * BELLY).x * ball
	if crouch > 0.01:
		# Accroupi derrière l'abri : plus bas, genoux pliés, tête rentrée.
		body.position.y -= 0.153 * crouch
		body.rotation.z -= 0.12 * crouch
		head.position.y -= 0.03 * crouch
		leg_l.rotation.z = lerpf(leg_l.rotation.z, 1.35, crouch)
		leg_r.rotation.z = lerpf(leg_r.rotation.z, 0.75, crouch)
		shin_l.rotation.z = lerpf(shin_l.rotation.z, -1.45, crouch)
		shin_r.rotation.z = lerpf(shin_r.rotation.z, -1.7, crouch)
	if sit > 0.0:
		# Assis au bord du banc : cuisses à plat, mollets qui pendent et se balancent un peu.
		var swing_feet := sin(_time * 1.3) * 0.12
		leg_l.rotation.z = lerpf(leg_l.rotation.z, 1.42, sit)
		leg_r.rotation.z = lerpf(leg_r.rotation.z, 1.42, sit)
		shin_l.rotation.z = lerpf(shin_l.rotation.z, -1.3 + swing_feet, sit)
		shin_r.rotation.z = lerpf(shin_r.rotation.z, -1.3 - swing_feet, sit)
		for t: Array in [[arm_l, fore_l], [arm_r, fore_r]]:
			(t[0] as Node3D).rotation.z = lerpf((t[0] as Node3D).rotation.z, 0.42, sit)
			(t[1] as Node3D).rotation.z = lerpf((t[1] as Node3D).rotation.z, 0.75, sit)
		pivot.position.y += sit * 0.094
		pivot.position.x = -sit * 0.1
	if driving:
		for t: Array in [[leg_l, shin_l], [leg_r, shin_r]]:
			(t[0] as Node3D).rotation.z = 1.35
			(t[1] as Node3D).rotation.z = -0.8
		arm_l.rotation = Vector3(0.0, 0, 0.75)
		arm_r.rotation = Vector3(0.0, 0, 0.75)
		fore_l.rotation = Vector3(-0.35, 0, 0.75)
		fore_r.rotation = Vector3(0.35, 0, 0.75)
		if steer != 0.0:
			# Les mains tournent le volant (l'une monte, l'autre descend), la tête regarde le virage.
			var turn := steer * deg_to_rad(GESTURES.WHEEL_TURN)
			arm_l.rotation.z += turn * 0.75
			arm_r.rotation.z -= turn * 0.75
			fore_l.rotation.x -= turn * 0.5
			fore_r.rotation.x -= turn * 0.5
			# Dans une voiture fermée, il ne penche pas contre sa vitre.
			body.rotation.x = steer * 0.05 if _tucked == null or steer > 0.0 else 0.0
			head.rotation.y = -steer * deg_to_rad(GESTURES.HEAD_TURN)
			head.rotation.x = -body.rotation.x
	if riding or scooting or not astride.is_empty():
		if astride.is_empty():
			_ride()
		else:
			_straddle()
		_stretched = true
	elif _stretched:
		_stretched = false
		for limb: Node3D in [arm_l, arm_r, leg_l, leg_r]:
			limb.scale = Vector3.ONE
	if _umbrella and _umbrella.visible:
		# Sous le parapluie : bras droit plié devant, il ne balance plus ; pas de téléphone.
		arm_r.rotation = Vector3(-0.05, 0, 0.35)
		fore_r.rotation = Vector3(0, 0, 0.95)
		_umbrella_step(delta)
		if fall > 0.1 or sit > 0.5:
			_umbrella.visible = false
	if _phone:
		_phone.visible = phone_out and not (_umbrella and _umbrella.visible)
	if _phone and _phone.visible and fall < 0.1 and swing <= 0 and aim <= 0:
		# Le nez sur son téléphone.
		arm_r.rotation = Vector3(0.12, 0, 0.5 + s * 0.04)
		fore_r.rotation = Vector3(0.3, 0, 1.45)
		head.rotation = Vector3(0, 0.0, -0.28)
	# Coups et visée par-dessus la marche
	var gun := weapon in GUNS
	if aim > 0:
		aim = maxf(0.0, aim - delta)
		arm_r.rotation = Vector3(0.12, 0, 1.52)
		fore_r.rotation = Vector3(0, 0, 0.05)
		if weapon in ["shotgun", "smg", "sniper"]:
			arm_l.rotation = Vector3(-0.5, 0, 1.25)
			fore_l.rotation = Vector3(-0.5, 0, 0.35)
	elif gun:
		arm_r.rotation.z = 0.3 + s * 0.15 * moving
		fore_r.rotation.z = 0.9
	if gun and _held:
		# Le canon reste vers l'avant : à l'horizontale en visant, un peu baissé sinon.
		_held.rotation.z = -(arm_r.rotation.z + fore_r.rotation.z) - (0.0 if aim > 0 else 0.55)
	match pose:
		"carry":
			arm_l.rotation = Vector3(0.05, 0, 0.75)
			arm_r.rotation = Vector3(-0.05, 0, 0.75)
			fore_l.rotation = Vector3(0, 0, 0.85)
			fore_r.rotation = Vector3(0, 0, 0.85)
		"check":
			arm_l.rotation = Vector3(-0.1, 0, 0.5)
			fore_l.rotation = Vector3(-0.3, 0, 1.0)
			arm_r.rotation = Vector3(0.1, 0, 0.45 + sin(_time * 5.0) * 0.06)
			fore_r.rotation = Vector3(0.35, 0, 1.15)
			head.rotation.z = -0.2
		"pick":
			# Penché sur la terre ou sur le rang : les mains travaillent l'une après l'autre.
			body.rotation.z = -0.35
			arm_l.rotation = Vector3(0.05, 0, 0.85 + sin(_time * 9.0) * 0.3)
			arm_r.rotation = Vector3(-0.05, 0, 0.85 - sin(_time * 9.0) * 0.3)
		"guide":
			# Grands signes : les deux bras montent et descendent ensemble.
			var up := 2.1 + sin(_time * 2.2) * 0.55
			arm_l.rotation = Vector3(-0.6, 0, up)
			arm_r.rotation = Vector3(0.6, 0, up)
	if swim > 0.01:
		_swim_pose(speed)
	if hands_up:
		# Les mains en l'air (braquage), avec un petit tremblement.
		var shake := sin(_time * 24.0) * 0.05
		# (Écartés : sinon la tête les cache.)
		arm_l.rotation = Vector3(-0.75, 0, 2.5 + shake)
		arm_r.rotation = Vector3(0.75, 0, 2.5 - shake)
		fore_l.rotation = Vector3(0, 0, 0.45)
		fore_r.rotation = Vector3(0, 0, 0.45)
	_hands_up = hands_up
	if acts and (supple or not acts.idle()):
		acts.joints(delta)
	var working := tasks != null and not tasks.quiet()
	var legs := false
	if working:
		var was := [leg_l.rotation.z, leg_r.rotation.z, shin_l.rotation.z, shin_r.rotation.z]
		tasks.pose(delta, speed)
		legs = absf(leg_l.rotation.z - was[0]) + absf(leg_r.rotation.z - was[1]) + absf(shin_l.rotation.z - was[2]) + absf(shin_r.rotation.z - was[3]) > 0.12
	if life:
		life.over(delta, speed)
	_drift(delta)
	if alive or handy or working or acts and acts.striking():
		_settle(delta, 55.0)
	elif not _joints.is_empty():
		_joints.clear()
		_pose.clear()
	if alive:
		if feet == null:
			feet = FigureFeet.new(self)
		feet.quick = feet.quick or shuffle
		feet.busy_legs = legs
		feet.hold(delta, speed, driving or riding or scooting or not astride.is_empty() or sit > 0.01 or airborne or _air_k > 0.0 or lift > 0.03 or roll > 0.0 \
			or swim > 0.01 or life != null and life.lying > 0.0 or fall > 0.1 or absf(flip) > 0.01 or absf(pivot.rotation.z) > 0.6)
	if acts:
		acts.lay()
	if life and life.doll():
		life.tumbling.show(Glide.part)
	if _prop and _prop.visible:
		# Ce qu'il tient reste d'aplomb, quoi que fasse son bras.
		var hung := (arm_l.basis * fore_l.basis if _prop.get_parent() == fore_l else arm_r.basis * fore_r.basis).orthonormalized()
		_prop.basis = (hung.inverse() * body.basis.orthonormalized().inverse()).scaled(Vector3.ONE * _prop_size)
		if _prop_id == "m_cup_0":
			# Une coupe se tient par le pied, la coupe en haut.
			_prop.basis = _prop.basis * Basis(Vector3.RIGHT, PI)


## À la nage : le corps presque droit dans l'eau, la tête dehors, les bras qui ouvrent la brasse ;
## sous l'eau (swim vers 2) il s'allonge et bat des jambes.
func _swim_pose(speed: float) -> void:
	var k := minf(1.0, swim)
	var under := clampf(swim - 1.0, 0.0, 1.0)
	var go := minf(1.0, speed / 2.0)
	var beat := _time * lerpf(3.2, 6.2, go)
	var open := 0.5 + 0.5 * sin(beat)
	var lean := lerpf(lerpf(-0.12, -0.42, go), -1.28, under)
	body.position.y = lerpf(body.position.y, lerpf(sin(_time * 2.1) * 0.025, 0.12, under), k)
	body.rotation = body.rotation.lerp(Vector3(sin(beat * 0.5) * 0.05, 0.0, lean), k)
	head.rotation = head.rotation.lerp(Vector3(0, 0, -lean * lerpf(0.75, 0.55, under)), k)
	for s: float in [1.0, -1.0]:
		var arm := arm_l if s > 0.0 else arm_r
		var fore := fore_l if s > 0.0 else fore_r
		arm.rotation = arm.rotation.lerp(Vector3(s * lerpf(0.25, 1.25, open), 0, lerpf(1.55, 0.9, open) + under * 0.7), k)
		fore.rotation = fore.rotation.lerp(Vector3(0, 0, lerpf(0.15, 0.6, open)), k)
		var leg := leg_l if s > 0.0 else leg_r
		var shin := shin_l if s > 0.0 else shin_r
		var kick := sin(beat * 1.6 + (0.0 if s > 0.0 else PI))
		leg.rotation.z = lerpf(leg.rotation.z, -0.15 + kick * lerpf(0.22, 0.42, go), k)
		shin.rotation.z = lerpf(shin.rotation.z, -0.35 - kick * 0.25, k)


## Modèle seul d'une arme (vignettes de l'interface) ; les poings : un avant-bras et sa main.
static func icon(id: String) -> Node3D:
	var root := Node3D.new()
	var maker := CharacterModel.new({"skin": "#e9b48b", "shirt": "#5ec4b6", "pants": "#4668a6", "hair": "#63402a"})
	var tint := {}
	for k: String in WEAPON_COLORS:
		tint[k] = Color(WEAPON_COLORS[k])
	var names: Array = weapon_parts(id)
	if id == "fists":
		names = ["fore_rib_r"]
		# La manche de son blouson de départ.
		tint = {"skin": Color("#d9a077"), "rib": Color("#17424d"), "cloth": Color("#235c69"), "cloth2": Color("#235c69")}
	maker._mesh(root, names, tint, {"grip": 3})
	maker.free()
	return root
