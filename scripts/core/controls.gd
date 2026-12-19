class_name Controls
## Commandes du jeu : clavier (QWERTY et AZERTY), manette, et tactile (écrit par TouchControls).
## Une seule source pour toute la logique : move, run, action, horn, handbrake, menu, throttle,
## attack (à pied), weapon_next / weapon_prev et weapon_1…6.

const DEADZONE := 0.18

## Joystick tactile (repère écran : x vers la droite, y vers le bas), et bouton frein tenu.
static var touch_stick := Vector2.ZERO
static var touch_active := false
static var touch_handbrake := false
static var touch_attack := false
static var _pressed := {}
## Dernier appareil utilisé : "keyboard", "gamepad" ou "touch" (pour les aides à l'écran).
static var last_device := "keyboard"


static func setup() -> void:
	_action("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_action("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_action("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_action("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_action("run", [KEY_SHIFT], [JOY_BUTTON_B], [])
	_action("action", [KEY_E, KEY_ENTER], [JOY_BUTTON_A], [])
	# À pied : Espace / F ou X / gâchette droite pour frapper ou tirer.
	_action("attack", [KEY_SPACE, KEY_F], [JOY_BUTTON_X], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_action("weapon_next", [KEY_TAB], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_action("weapon_prev", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], [])
	for i in 6:
		_action("weapon_%d" % (i + 1), [KEY_1 + i], [], [])
	_action("horn", [KEY_H], [JOY_BUTTON_Y], [])
	_action("handbrake", [KEY_SPACE], [JOY_BUTTON_X], [])
	_action("menu", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])
	_action("accelerate", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_action("brake", [], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])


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
	elif e is InputEventKey:
		last_device = "keyboard"
	elif e is InputEventScreenTouch:
		last_device = "touch"


## Direction voulue, repère carte : x vers l'est, y vers le sud. Longueur ≤ 1.
static func move() -> Vector2:
	if touch_active:
		return touch_stick
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


static func running() -> bool:
	if touch_active:
		return touch_stick.length() > 0.9
	return Input.is_action_pressed("run")


## Attaque tenue (les armes tirent en continu tant qu'on appuie).
static func attacking() -> bool:
	return touch_attack or Input.is_action_pressed("attack")


static func handbrake() -> bool:
	return touch_handbrake or Input.is_action_pressed("handbrake")


## Accélérateur (-1 frein/arrière … 1) : gâchettes de manette, sinon haut/bas.
static func throttle() -> float:
	var t := Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
	if absf(t) > 0.05:
		return t
	return -move().y


## Appui ponctuel venant de l'interface tactile.
static func press(name: String) -> void:
	_pressed[name] = true


## Vrai une seule fois par appui.
static func just(name: String) -> bool:
	if _pressed.has(name):
		_pressed.erase(name)
		return true
	return Input.is_action_just_pressed(name)
