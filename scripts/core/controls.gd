class_name Controls
## Commandes du jeu : clavier (QWERTY et AZERTY), manette, et tactile (écrit par TouchControls).
## Une seule source pour toute la logique. À la manette (choix du porteur, étape 34) : clic du stick
## gauche = courir, L1 = changer d'arme, Triangle = action (monter en voiture, parler, entrer),
## R2 = frapper ou tirer, Croix = sauter, Rond = roulade ; au volant, le clic du stick gauche klaxonne.

const DEADZONE := 0.18

## Joystick tactile (repère écran : x vers la droite, y vers le bas), et bouton frein tenu.
static var touch_stick := Vector2.ZERO
static var touch_active := false
static var touch_handbrake := false
static var touch_attack := false
static var _pressed := {}
## Dernier appareil utilisé : "keyboard", "gamepad" ou "touch" (pour les aides à l'écran).
static var last_device := "keyboard"
## Famille de la dernière manette : "xbox", "playstation" ou "nintendo" (noms des boutons à l'écran ;
## sur une manette Nintendo, « A » à droite sert d'action, comme dans les jeux de la console).
static var pad_family := "xbox"

## Noms des boutons par famille (position sur la manette : bas, droite, gauche, haut…).
const PAD_LABELS := {
	"xbox": {"action": "Y", "jump": "A", "roll": "B", "driveby": "B", "handbrake": "X", "attack": "RT", "run": "L3", "horn": "L3",
		"confirm": "A", "back": "B", "lb": "LB", "rb": "RB", "lt": "LT", "rt": "RT", "menu": "Start", "map": "View",
		"phone": "croix haut", "mask": "croix bas", "radio": "croix droite"},
	"playstation": {"action": "Triangle", "jump": "Croix", "roll": "Rond", "driveby": "Rond", "handbrake": "Carré", "attack": "R2", "run": "L3", "horn": "L3",
		"confirm": "Croix", "back": "Rond", "lb": "L1", "rb": "R1", "lt": "L2", "rt": "R2", "menu": "Options", "map": "Pavé tactile",
		"phone": "flèche haut", "mask": "flèche bas", "radio": "flèche droite"},
	"nintendo": {"action": "X", "jump": "B", "roll": "A", "driveby": "A", "handbrake": "Y", "attack": "ZR", "run": "clic du stick gauche", "horn": "clic du stick gauche",
		"confirm": "A", "back": "B", "lb": "L", "rb": "R", "lt": "ZL", "rt": "ZR", "menu": "+", "map": "−",
		"phone": "flèche haut", "mask": "flèche bas", "radio": "flèche droite"},
}


static func setup(family := "xbox") -> void:
	pad_family = family
	# Godot nomme les boutons par position : JOY_BUTTON_A en bas, JOY_BUTTON_B à droite.
	# Valider = bas (Xbox A, PlayStation Croix) ; sur Nintendo, « A » est le bouton de droite.
	var confirm := JOY_BUTTON_A
	var back := JOY_BUTTON_B
	if family == "nintendo":
		confirm = JOY_BUTTON_B
		back = JOY_BUTTON_A
	_action("ui_accept", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], [confirm], [])
	_action("ui_cancel", [KEY_ESCAPE], [back], [])
	# (La croix directionnelle ne fait plus marcher : elle sert au téléphone et au masque.)
	_action("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_action("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_action("move_up", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_action("move_down", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	# Courir : Maj au clavier (maintenu, ou à bascule selon les options) ; à la manette, un clic du stick
	# gauche lance la course jusqu'à ce qu'on lâche le stick (voir running).
	_action("run", [KEY_SHIFT], [], [])
	_action("sprint", [], [JOY_BUTTON_LEFT_STICK], [])
	# Le bouton du haut (Triangle, Y, X) : monter en voiture, parler, entrer, ramasser.
	_action("action", [KEY_E, KEY_ENTER], [JOY_BUTTON_Y], [])
	# Le bouton du bas (Croix, A, B) : sauter.
	_action("jump", [KEY_SPACE], [JOY_BUTTON_A], [])
	# À pied : F ou la gâchette droite pour frapper ou tirer.
	_action("attack", [KEY_F], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_action("weapon_next", [KEY_TAB], [JOY_BUTTON_LEFT_SHOULDER], [])
	# Croix vers la droite : ouvre tout de suite le bandeau des armes (étape 35).
	_action("arms", [], [JOY_BUTTON_DPAD_RIGHT], [])
	# Au volant, la même croix : station de radio suivante (étape 41).
	_action("radio", [KEY_R], [JOY_BUTTON_DPAD_RIGHT], [])
	_action("weapon_prev", [KEY_Q], [JOY_BUTTON_RIGHT_SHOULDER], [])
	# Menus et carte : onglet ou zoom de gauche et de droite.
	_action("page_left", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], [])
	_action("page_right", [KEY_TAB], [JOY_BUTTON_RIGHT_SHOULDER], [])
	for i in 10:
		_action("weapon_%d" % (i + 1), [KEY_1 + i if i < 9 else KEY_0], [], [])
	# Le bouton de droite (Rond, B, A) : roulade à pied (Ctrl au clavier), tir par la fenêtre au volant (F).
	_action("roll", [KEY_CTRL], [JOY_BUTTON_B], [])
	_action("driveby", [KEY_F], [JOY_BUTTON_B], [])
	# À pied : gâchette gauche (ou C) tenue = visée verrouillée ; stick droit d'un coup sec = cible suivante.
	_action("aim", [KEY_C], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_action("horn", [KEY_H], [JOY_BUTTON_LEFT_STICK], [])
	# Mettre ou retirer le masque (étape 17).
	_action("mask", [KEY_M], [JOY_BUTTON_DPAD_DOWN], [])
	# Changer de tenue n'importe où (étape 29) : O au clavier, croix vers la gauche à la manette.
	_action("outfit", [KEY_O], [JOY_BUTTON_DPAD_LEFT], [])
	_action("handbrake", [KEY_SPACE], [JOY_BUTTON_X], [])
	# La caméra ne tourne pas (étape 35). Stick droit (J / L) : cible voisine en visant, portrait dans les menus.
	_action("look_left", [KEY_J], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_action("look_right", [KEY_L], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	# Zoom de la vue (étape 38) : stick droit vers le bas = plus loin, vers le haut = plus près ; clic = normal.
	# (Au clavier : + et -, lus au caractère, voir typed_zoom ; à la souris : la molette.)
	_action("zoom_out", [KEY_KP_SUBTRACT, KEY_PAGEDOWN], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_action("zoom_in", [KEY_KP_ADD, KEY_PAGEUP], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_action("zoom_reset", [KEY_K], [JOY_BUTTON_RIGHT_STICK], [])
	_action("menu", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])
	# Carte plein écran (étape 20.6) : V, ou le bouton « Select » (View, pavé tactile, −).
	_action("map", [KEY_V], [JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD], [])
	# Téléphone (étape 20.7) : T, ou la croix directionnelle vers le haut.
	_action("phone", [KEY_T], [JOY_BUTTON_DPAD_UP], [])
	_action("accelerate", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_action("brake", [KEY_CTRL], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])


static func _action(name: String, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(name):
		InputMap.erase_action(name)
	InputMap.add_action(name, DEADZONE)
	for k in keys:
		var e := InputEventKey.new()
		# Touche physique : la même place sur un clavier AZERTY (Z) que QWERTY (W).
		e.physical_keycode = k
		InputMap.action_add_event(name, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(name, e)
	for a in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(name, e)


## Mémorise l'appareil utilisé (appelé par le jeu pour chaque événement).
static func note_event(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		last_device = "gamepad"
		var info := Input.get_joy_info(e.device)
		var family := family_of(Input.get_joy_name(e.device), int(info.get("vendor_id", 0)))
		if family != pad_family:
			setup(family)
	elif e is InputEventKey:
		last_device = "keyboard"
	elif e is InputEventScreenTouch:
		last_device = "touch"


## Direction voulue, repère carte : x vers l'est, y vers le sud. Longueur ≤ 1.
static func move() -> Vector2:
	if touch_active:
		return touch_stick
	# Peu de manettes atteignent vraiment le bout de leur course : à 85 %, c'est déjà à fond.
	return (Input.get_vector("move_left", "move_right", "move_up", "move_down") / 0.85).limit_length(1.0)


## Course lancée d'un clic (stick gauche, ou Maj en mode « à bascule »), et temps depuis que le stick est au repos.
static var _run_on := false
static var _idle_since := 0
static var _run_frame := -1


## Court-on ? À la manette, un clic du stick gauche lance la course (un autre l'arrête) ; elle s'arrête
## d'elle-même quand on lâche le stick, avec un court délai : un demi-tour passe par le centre.
static func running() -> bool:
	if touch_active:
		return touch_stick.length() > 0.9
	# Une seule lecture par tour de jeu, même si plusieurs endroits posent la question.
	var frame := Engine.get_physics_frames()
	if frame != _run_frame:
		_run_frame = frame
		var now := Time.get_ticks_msec()
		var click := Input.is_action_just_pressed("sprint") or (Settings.run_mode == "toggle" and Input.is_action_just_pressed("run"))
		if move().length() > 0.2:
			_idle_since = now
		if click:
			_run_on = not _run_on
			# On clique souvent juste avant de pousser le stick.
			_idle_since = now + 350
		elif now - _idle_since > 220:
			_run_on = false
	return _run_on or (Settings.run_mode != "toggle" and Input.is_action_pressed("run"))


## Attaque tenue (les armes tirent en continu tant qu'on appuie).
static func attacking() -> bool:
	return touch_attack or Input.is_action_pressed("attack")


## Stick droit (-1 vers la gauche … 1 vers la droite) : cible voisine, portrait des menus.
static func look_side() -> float:
	return Input.get_action_strength("look_right") - Input.get_action_strength("look_left")


## Zoom demandé en ce moment : -1 (plus près) … 1 (plus loin). En visant, le stick droit choisit la cible.
static func zoom_axis() -> float:
	var z := Input.get_action_strength("zoom_out") - Input.get_action_strength("zoom_in")
	# Le stick poussé de côté n'est pas un zoom.
	return z if absf(z) > 0.35 and absf(z) > absf(look_side()) else 0.0


## Un cran de zoom donné par cet événement (molette, pincement du pavé tactile, touches + et -), ou 0.
static func typed_zoom(e: InputEvent) -> float:
	if e is InputEventMouseButton and e.pressed:
		return -1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else (1.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0.0)
	if e is InputEventMagnifyGesture:
		return -log(maxf(0.2, e.factor)) / log(1.18)
	if e is InputEventKey and e.pressed and not (e.physical_keycode in [KEY_KP_ADD, KEY_KP_SUBTRACT]):
		return {"+": -1.0, "=": -1.0, "-": 1.0}.get(String.chr(e.unicode), 0.0) if e.unicode > 0 else 0.0
	return 0.0


static func handbrake() -> bool:
	return touch_handbrake or Input.is_action_pressed("handbrake")


## Les pédales seules (-1 frein/arrière … 1) : gâchettes de la manette, ou Ctrl pour freiner.
static func pedals() -> float:
	return Input.get_action_strength("accelerate") - Input.get_action_strength("brake")


## Accélérateur (-1 frein/arrière … 1) de la conduite au volant : les gâchettes à la manette, haut / bas au clavier.
static func throttle() -> float:
	var t := pedals()
	if absf(t) > 0.05 or last_device == "gamepad" and not touch_active:
		return t
	return -move().y


## Vibration de la manette (weak : petit moteur, strong : gros moteur, 0…1), si activée dans les options.
static func rumble(weak: float, strong: float, seconds: float) -> void:
	if not Settings.rumble or last_device != "gamepad":
		return
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)


## Appui ponctuel venant de l'interface tactile.
static func press(name: String) -> void:
	_pressed[name] = true


## Vrai une seule fois par appui.
static func just(name: String) -> bool:
	if _pressed.has(name):
		_pressed.erase(name)
		return true
	return Input.is_action_just_pressed(name)


## Famille d'une manette d'après son nom (DualSense, Pro Controller…).
static func family_of(joy_name: String, vendor := 0) -> String:
	# Fabricants : Sony 0x054c, Nintendo 0x057e.
	if vendor == 0x054c:
		return "playstation"
	if vendor == 0x057e:
		return "nintendo"
	var n := joy_name.to_lower()
	for k in ["ps3", "ps4", "ps5", "dualsense", "dualshock", "playstation", "sony"]:
		if n.contains(k):
			return "playstation"
	for k in ["nintendo", "switch", "pro controller", "joy-con", "joycon"]:
		if n.contains(k):
			return "nintendo"
	return "xbox"


## Tous les noms de boutons et de touches qui peuvent apparaître dans une aide.
static func button_names() -> Array:
	return PAD_LABELS[pad_family].values() + ["Maj", "Espace", "E", "F", "H", "Tab", "Échap", "ZQSD / flèches", "ZQSD", "Stick gauche", "Stick", "Ctrl", "M", "O"]


## Nom à l'écran d'un bouton de la manette courante (« action », « rt »…).
static func pad(key: String) -> String:
	return PAD_LABELS[pad_family][key]
