class_name FigureLife
extends RefCounted
## Ce qui fait qu'une figurine a l'air vivante (étape 40) : une posture, des gestes d'attente, un regard, la
## douleur d'un coup, la fatigue d'une blessure, tomber et se relever, un foulard dans le vent.
## CharacterModel.animate appelle stance (juste après la marche), puis over (tout à la fin). Affichage seulement ;
## durées : data/gestures.gd. Repère du corps : x devant, y en haut, z à droite, en unités de figurine.

const DATA := preload("res://data/gestures.gd")
const HIP := CharacterModel.HIP

var m: CharacterModel

## Rien ne presse : il peut faire ses petits gestes (le jeu le retire au combat, dans un menu…).
var calm := true
## Santé basse (0 … 1).
var wounded := 0.0
var _wound := 0.0

var _side := 1.0
var _side_goal := 1.0
var _side_t := 3.0

var _still := 0.0
var _next := 0.0
var _act := ""
var _act_t := 0.0
var _act_on := 1.0
var _act_dir := 1.0
var _last_act := ""

## Point du monde qu'il regarde (INF : rien de spécial).
var look_at := Vector3.INF
var _yaw := 0.0
var _pitch := 0.0
var _heed := 0.0

var _tip := Vector2.ZERO
var _tip_v := Vector2.ZERO
var _pain := 0.0

## 0 debout … 1 à terre ; rising : il se relève (ce n'est pas la chute à l'envers).
var lying := 0.0
var rising := false
var _fell := false

var _wind := Vector3.ZERO
var _wind_v := Vector3.ZERO


func _init(model: CharacterModel) -> void:
	m = model
	_next = randf_range(0.0, 2.0)


func _free_hands() -> bool:
	return m.weapon == "fists" and m.pose == "" and not m.hands_full() and (m.acts == null or m.acts.quiet())


# ————————————————————————— Posture —————————————————————————

## Pieds ancrés, bras décollés du corps, menton un peu baissé ; le poids passe d'une jambe à l'autre.
func stance(delta: float, moving: float) -> void:
	_wound = move_toward(_wound, wounded, delta * 2.0)
	if m.swim > 0.01 or m.driving or m.riding or m.scooting or not m.astride.is_empty():
		return
	var k := (1.0 - moving) * (1.0 - m.crouch) * (1.0 - m.sit) * (1.0 - m._air_k)
	_side_t -= delta
	if _side_t <= 0.0:
		_side_goal = -_side_goal
		_side_t = randf_range(DATA.SHIFT[0], DATA.SHIFT[1])
	_side = lerpf(_side, _side_goal, 1.0 - exp(-3.6 * delta))
	var breath := sin(m._time * lerpf(1.9, 4.6, _wound))
	if k > 0.001:
		var own: Dictionary = DATA.ROLES.get(m.role, {})
		var hip := _side * 0.02 * k
		var tilt := -_side * 0.035 * k
		m.body.position.z += hip
		m.body.rotation.x += tilt
		m.body.rotation.y += 0.12 * k
		m.body.rotation.z += (0.02 - 0.12 * _wound) * k
		# Les pieds ne glissent pas quand le bassin se déplace.
		var hold := hip / 0.32 - tilt
		for i in 2:
			var leg: Node3D = [m.leg_l, m.leg_r][i]
			var shin: Node3D = [m.shin_l, m.shin_r][i]
			var out := 1.0 - 2.0 * i
			# La jambe libre se détend, genou plié.
			var free := clampf(0.5 + 0.5 * _side * out, 0.0, 1.0)
			leg.rotation.x += (0.2 * out + hold) * k
			leg.rotation.z += (0.04 + 0.05 * out + 0.2 * free + 0.12 * _wound) * k
			shin.rotation.z -= (0.08 + 0.34 * free) * k
		m._step_squash += breath * lerpf(0.007, 0.018, _wound) * k
		if not own.is_empty():
			# Sa façon à lui de se tenir : buste, menton, écart des pieds ; les mains : voir _rest.
			var lean := deg_to_rad(float(own.lean))
			m.body.rotation.z += lean * k
			m.head.rotation.z += (deg_to_rad(float(own.chin)) - lean * 0.8) * k
			for i in 2:
				var leg: Node3D = [m.leg_l, m.leg_r][i]
				leg.rotation.z -= lean * k
				leg.rotation.x += 0.2 * (float(own.feet) - 1.0) * (1.0 - 2.0 * i) * k
		m.arm_l.rotation += Vector3(0.27 + breath * 0.025, 0, -0.1) * k
		m.arm_r.rotation += Vector3(-0.27 - breath * 0.025, 0, 0.04) * k
		m.fore_l.rotation.z += 0.3 * k
		m.fore_r.rotation.z += 0.36 * k
		m.head.rotation.y -= 0.12 * k
		m.head.rotation.x -= tilt * 0.8
		m.head.rotation.z -= 0.05 * k
	if _wound > 0.0 and moving > 0.0:
		# Il boite : la jambe droite porte peu, le corps s'affaisse dessus. L'allure ne change pas.
		var limp := _wound * moving
		m.leg_r.rotation.z *= 1.0 - 0.45 * limp
		m.shin_r.rotation.z *= 1.0 - 0.4 * limp
		var sag := maxf(0.0, sin(m.phase + 0.4)) * limp
		m.body.position.y -= 0.028 * sag
		m.body.rotation.x += 0.09 * sag
		m.head.rotation.x -= 0.05 * sag
		m.body.rotation.z -= 0.09 * limp
		m.leg_l.rotation.z += 0.09 * limp
		m.leg_r.rotation.z += 0.09 * limp


# ————————————————————————— Par-dessus tout le reste —————————————————————————

func over(delta: float, speed: float) -> void:
	var busy := m.swing > 0.0 or m.acts != null and m.acts.brawl != null and m.acts.brawl.up() > 0.15 or m.aim > 0.0 or m.roll > 0.0 or m.airborne or m.swim > 0.01 or lying > 0.0 or m.pivot.rotation.z > 0.2
	_rest(delta, speed, busy)
	_wait(delta, speed, busy)
	if _wound > 0.01 and _free_hands() and not busy and _act == "":
		# Une main sur les côtes.
		m.gestures().reach(false, Vector3(0.155, 0.5, -0.03), _wound, Vector3(-0.6, -0.3, -1.0))
	_look(delta, speed, busy)
	_feel(delta)
	if not busy and not m.driving and not m.riding and not m.scooting and m.astride.is_empty() and m.sit < 0.01 and m.crouch < 0.01:
		_soles(lerpf(1.0, _wound, clampf(speed, 0.0, 1.0)))
	if lying > 0.0:
		_lie()
		_stay_above()


## Talon et pointe de la semelle (repère du tibia).
const SOLE := [Vector3(-0.085, -0.171, 0.02), Vector3(-0.085, -0.171, -0.02), Vector3(0.12, -0.171, 0.06), Vector3(0.12, -0.171, -0.06), Vector3(0.18, -0.168, 0)]


## Debout, plié en deux ou boitant, ses semelles restent posées sur le sol, jamais dedans. (La marche en bonne santé
## garde son rebond tel quel.)
func _soles(k: float) -> void:
	if k < 0.01:
		return
	var low := 0.0
	for t: Array in [[m.leg_l, m.shin_l], [m.leg_r, m.shin_r]]:
		for p: Vector3 in SOLE:
			low = minf(low, (m.pivot.transform * (m.body.transform * (t[0].transform * (t[1].transform * p)))).y)
	m.body.position.y -= low * k


## Points du corps qui touchent le sol en premier, [où (repère du corps), rayon] : la tête, le dos, les pans du blouson.
const HULL := [[Vector3(-0.03, 1.15, 0), 0.37], [Vector3(-0.03, 0.6, 0), 0.17], [Vector3(-0.02, 0.34, 0), 0.2]]


## Il roule et tombe sur le sol, jamais dedans.
func _stay_above() -> void:
	var low := 0.0
	for h: Array in HULL:
		var at: Vector3 = m.pivot.transform * (m.body.transform * (h[0] as Vector3))
		low = minf(low, at.y - h[1])
	m.pivot.position.y += maxf(0.0, -low - m.lift / CharacterModel.SCALE)


## Un coup reçu. push : direction du choc (monde) ; force : 0 … 1 ; where : « face », « side », « belly », « chin »
## (data/brawl.gd), « » : n'importe où ; side : d'où vient un crochet (1 : le bras gauche de l'autre, -1 : le droit).
func hit(push: Vector2, force: float, where := "", side := 0.0) -> void:
	var local := push.rotated(m.rotation.y)
	if push.length() < 0.01:
		local = Vector2(-1, 0)
	local = local.normalized()
	var hard := lerpf(5.5, 14.0, clampf(force, 0.0, 1.0))
	var odd := randf_range(-1.0, 1.0)
	_belly = 0.0
	match where:
		"face":
			# La tête part la première, le corps suit.
			_tip_v += local.rotated(odd * 0.25) * hard * 0.7
			_nod_v += Vector3(odd * 5.0, odd * 6.0, -local.x * 15.0) * (0.6 + force)
		"side":
			# Elle tourne avec le poing, tout le corps vrille derrière.
			_tip_v += (local * 0.55 + Vector2(-local.y, local.x) * side * signf(-local.x + 0.001) * 0.6) * hard * 0.8
			_nod_v += Vector3(9.0 * side * signf(-local.x), 17.0 * side, -local.x * 5.0) * (0.6 + force)
			_twist_v += 7.0 * side * (0.5 + force)
		"belly":
			# Plié en deux, les bras au ventre, le souffle coupé.
			_tip_v += local * hard * 0.25
			_belly = 1.0
			_nod_v += Vector3(odd * 2.0, odd * 2.0, -7.0) * (0.6 + force)
		"chin":
			_tip_v += local * hard
			_nod_v += Vector3(odd * 4.0, odd * 5.0, 19.0) * (0.6 + force)
			m._hop = maxf(m._hop, 0.35)
		_:
			_tip_v += local * hard
			_nod_v += Vector3(odd * 2.0, odd * 3.0, -local.x * 5.0)
	_pain = DATA.FLINCH if where == "" else DATA.REEL
	_reel = DATA.REEL
	_cut()


## Tête qui part et revient (x : sur le côté, y : tourne, z : + en arrière), buste qui vrille, ventre plié.
var _nod := Vector3.ZERO
var _nod_v := Vector3.ZERO
var _twist := 0.0
var _twist_v := 0.0
var _belly := 0.0
var _belly_k := 0.0
## Sonné : combien de temps encore ses pieds rattrapent le corps au lieu de marcher (s).
var _reel := 0.0


## Ébranlé par un coup : il se rattrape, un vrai pas après l'autre.
func reeling() -> bool:
	return _reel > 0.0


## Le corps part dans le sens du coup, la tête suit, un pied se rattrape ; retour en ressort.
func _feel(delta: float) -> void:
	_pain = maxf(0.0, _pain - delta)
	_mood_t -= delta
	_reel = maxf(0.0, _reel - delta)
	var dt := minf(delta, 0.033)
	if _nod != Vector3.ZERO or _nod_v != Vector3.ZERO or _twist != 0.0 or _twist_v != 0.0:
		_nod_v += (-_nod * 170.0 - _nod_v * 13.0) * dt
		_nod = (_nod + _nod_v * dt).limit_length(0.75)
		_twist_v += (-_twist * 110.0 - _twist_v * 12.0) * dt
		_twist = clampf(_twist + _twist_v * dt, -0.7, 0.7)
		if _nod.length_squared() < 1e-5 and _nod_v.length_squared() < 1e-3 and absf(_twist) < 0.003 and absf(_twist_v) < 0.03:
			_nod = Vector3.ZERO
			_nod_v = Vector3.ZERO
			_twist = 0.0
			_twist_v = 0.0
		m.head.rotation += Vector3(_nod.x, _nod.y, _nod.z)
		m.body.rotation.y += _twist
		m.arm_l.rotation.x += absf(_twist) * 0.9 + maxf(0.0, _nod.z) * 0.8
		m.arm_r.rotation.x -= absf(_twist) * 0.9 + maxf(0.0, _nod.z) * 0.8
	if _belly > 0.0 or _belly_k > 0.0:
		_belly = maxf(0.0, _belly - delta / (DATA.REEL * 1.3))
		_belly_k = move_toward(_belly_k, smoothstep(0.0, 0.45, _belly), delta / 0.07)
		m.body.rotation.z -= 0.42 * _belly_k
		m.body.position.x -= 0.24 * _belly_k
		m.body.position.y -= 0.03 * _belly_k
		m.head.rotation.z -= 0.05 * _belly_k
		if m.weapon == "fists":
			m.gestures().reach(true, Vector3(m.acts.ahead(0.46) + 0.05, 0.46, 0.06), _belly_k, Vector3(-0.4, -0.4, 1.0))
			m.acts.reach(false, Vector3(m.acts.ahead(0.52) + 0.05, 0.52, -0.05), _belly_k, Vector3(-0.4, -0.4, -1.0))
	_tip_v += (-_tip * 190.0 - _tip_v * 15.0) * dt
	_tip = (_tip + _tip_v * dt).limit_length(0.6)
	if _tip.length_squared() < 1e-5:
		return
	m.body.rotation.z -= _tip.x
	m.body.rotation.x += _tip.y
	m.head.rotation.z -= _tip.x * 0.5 + _tip_v.x * 0.03
	m.head.rotation.x += _tip.y * 0.5 + _tip_v.y * 0.03
	var amount := _tip.length()
	m.arm_l.rotation.x += amount * 1.3
	m.arm_r.rotation.x -= amount * 1.3
	m.leg_l.rotation.z += _tip.x * 0.8
	m.leg_r.rotation.z -= _tip.x * 0.9
	m.leg_l.rotation.x -= _tip.y * 1.2
	m.leg_r.rotation.x -= _tip.y * 1.2


## Le visage qui va avec ce qu'il vit ("" : le sien).
func face() -> String:
	if lying >= 1.0 and not rising:
		return "ko"
	if _pain > 0.0 or lying > 0.0:
		return "pain"
	if m.swing > 0.0:
		return "effort"
	return mood if _mood_t > 0.0 else ""


## Une expression demandée par le jeu ; elle s'efface dès qu'on ne la demande plus.
var mood := ""
var _mood_t := 0.0


func feel(what: String) -> void:
	mood = what
	_mood_t = 0.25


# ————————————————————————— Attente —————————————————————————

var _rest_k := 0.0


## Où vont les mains d'un habitant à l'arrêt, selon son rôle : au ceinturon, croisées devant, sur le comptoir…
func _rest(delta: float, speed: float, busy: bool) -> void:
	var own: Dictionary = DATA.ROLES.get(m.role, {})
	if own.is_empty():
		return
	var on := speed < 0.3 and not busy and m.sit < 0.01 and m.crouch < 0.01 and _free_hands()
	_rest_k = move_toward(_rest_k, 1.0 if on else 0.0, delta / 0.3)
	var k := smoothstep(0.0, 1.0, _rest_k)
	if k <= 0.0:
		return
	var a := m.gestures()
	var out := Vector3(-0.3, -0.2, 1.0)
	var pair := func(at: Vector3, pole: Vector3) -> void:
		a.reach(true, at, k, pole)
		a.reach(false, at * Vector3(1, 1, -1), k, pole * Vector3(1, 1, -1))
	match String(own.rest):
		"belt":
			# Pouces dans le ceinturon, coudes larges.
			pair.call(Vector3(a.ahead(0.42, 0.13) - 0.005, 0.44, 0.15), out)
		"crossed":
			a.reach(true, Vector3(a.ahead(0.4) + 0.035, 0.41, 0.035), k, out)
			a.reach(false, Vector3(a.ahead(0.4) + 0.06, 0.43, -0.03), k, out * Vector3(1, 1, -1))
		"counter":
			pair.call(Vector3(0.29, 0.5, 0.21), Vector3(-0.4, -0.1, 1.0))
		"bag":
			a.reach(true, Vector3(a.ahead(0.46) + 0.03, 0.46, 0.04), k, out)
			a.reach(false, Vector3(a.ahead(0.46) + 0.045, 0.48, -0.03), k, out * Vector3(1, 1, -1))
		"back":
			pair.call(Vector3(-a.behind(0.42) - 0.03, 0.42, 0.045), Vector3(-0.5, 0.0, 1.0))
		"sides":
			# Les mains dans les poches du manteau, coudes décollés.
			pair.call(Vector3(a.ahead(0.42, 0.17) - 0.02, 0.43, 0.2), Vector3(-0.8, 0.1, 1.0))
		"pockets":
			pair.call(Vector3(a.ahead(0.48, 0.09) - 0.01, 0.49, 0.1), Vector3(-0.5, -0.3, 1.0))
		"belly":
			# Les deux mains dans la poche ventrale du sweat.
			pair.call(Vector3(a.ahead(0.47, 0.06) + 0.005, 0.475, 0.06), Vector3(-0.4, -0.2, 1.0))
		"arms":
			# Bras croisés haut sur la poitrine, coudes larges.
			a.reach(true, Vector3(a.ahead(0.58) + 0.06, 0.585, -0.05), k, Vector3(0.1, -0.5, 1.0))
			a.reach(false, Vector3(a.ahead(0.55) + 0.02, 0.545, 0.05), k, Vector3(0.1, -0.5, -1.0))
		"torch":
			# La lampe basse devant lui, l'autre pouce au ceinturon.
			a.reach(false, Vector3(a.ahead(0.44, -0.1) + 0.1, 0.44, -0.13), k, Vector3(-0.5, 0.0, -1.0))
			a.reach(true, Vector3(a.ahead(0.42, 0.13) - 0.005, 0.44, 0.15), k, out)
		"straps":
			# Pouces passés dans le gilet ou les bretelles.
			pair.call(Vector3(a.ahead(0.6, 0.09) + 0.02, 0.6, 0.095), Vector3(-0.3, -0.5, 1.0))
		"hips":
			pair.call(Vector3(0.05, 0.4, 0.235), Vector3(-0.5, 0.1, 1.0))
		"joined":
			a.reach(true, Vector3(a.ahead(0.54) + 0.05, 0.54, 0.03), k, out)
			a.reach(false, Vector3(a.ahead(0.54) + 0.05, 0.54, -0.03), k, out * Vector3(1, 1, -1))


func _cut() -> void:
	_still = 0.0
	if _act != "":
		_act_on = minf(_act_on, 0.999)


## Le geste d'attente en cours ("" : aucun).
func waiting() -> String:
	return _act


func _wait(delta: float, speed: float, busy: bool) -> void:
	if speed > 0.35 or busy or not calm or m.sit > 0.0 or m.driving or m.riding or m.scooting or not m.astride.is_empty() or (m.acts != null and not m.acts.quiet()):
		_cut()
	else:
		_still += delta
	if _act == "" and _still > DATA.IDLE_AFTER:
		_next -= delta
		if _next <= 0.0:
			begin(_choose())
	if _act == "":
		return
	if _act_on < 1.0:
		_act_on = move_toward(_act_on, 0.0, delta / DATA.IDLE_CUT)
	_act_t += delta
	var d: Array = DATA.IDLE[_act]
	var total: float = d[0] + d[1] + d[2]
	var k := smoothstep(0.0, d[0], _act_t) * (1.0 - smoothstep(d[0] + d[1], total, _act_t)) * smoothstep(0.0, 1.0, _act_on)
	_pose(_act, clampf((_act_t - d[0]) / d[1], 0.0, 1.0), k)
	if _act_t >= total or _act_on <= 0.0:
		_last_act = _act
		_act = ""
		_next = randf_range(DATA.IDLE_EVERY[0], DATA.IDLE_EVERY[1])


func begin(what: String) -> void:
	_act = what
	_act_t = 0.0
	_act_on = 1.0
	_act_dir = 1.0 if randf() < 0.5 else -1.0


func _choose() -> String:
	var own: Dictionary = DATA.ROLES.get(m.role, {})
	if not own.is_empty():
		var mine: Array = own.idle
		if not _free_hands():
			mine = ["look"]
		var other := mine.filter(func(a: String) -> bool: return a != _last_act)
		return mine[0] if other.is_empty() else other.pick_random()
	var list := ["look", "neck"]
	if _free_hands() and _wound < 0.1:
		list.append_array(["hips", "cuff", "shrug"])
		if m.tails:
			list.append_array(["scarf", "scarf"])
	list = list.filter(func(a: String) -> bool: return a != _last_act)
	return list.pick_random()


## u : avancement de la tenue (0 … 1) ; k : part du geste.
func _pose(what: String, u: float, k: float) -> void:
	var a := m.gestures()
	match what:
		"scarf":
			# Il resserre son foulard : deux mains au cou, une petite traction, le menton se dégage.
			var pull := sin(clampf(u * 1.6 - 0.3, 0.0, 1.0) * PI)
			a.reach(true, Vector3(0.2, 0.68 - pull * 0.045, 0.06 + pull * 0.05), k, Vector3(-0.3, -0.8, 1.0))
			a.reach(false, Vector3(0.2, 0.68 - pull * 0.045, -0.06 - pull * 0.05), k, Vector3(-0.3, -0.8, -1.0))
			m.head.rotation.z += (0.1 + 0.1 * pull) * k
			m.head.rotation.x += sin(u * TAU) * 0.08 * k
		"look":
			# Par-dessus une épaule, puis l'autre.
			var way := _act_dir * (1.0 - 2.0 * smoothstep(0.42, 0.62, u))
			m.body.rotation.y += way * 0.24 * k
			m.head.rotation.y += way * 0.62 * k
			m.leg_l.rotation.y -= way * 0.24 * k
			m.leg_r.rotation.y -= way * 0.24 * k
		"hips":
			a.reach(true, Vector3(0.05, 0.4, 0.235), k, Vector3(-0.5, 0.1, 1.0))
			a.reach(false, Vector3(0.05, 0.4, -0.235), k, Vector3(-0.5, 0.1, -1.0))
			m.body.rotation.z += 0.05 * k
			m.head.rotation.y += sin(u * TAU) * 0.22 * _act_dir * k
		"cuff":
			# Il remonte sa manche gauche.
			var tug := sin(clampf(u * 1.5 - 0.25, 0.0, 1.0) * PI)
			a.reach(false, Vector3(0.25, 0.5, -0.06), k, Vector3(-0.2, -0.8, -1.0))
			a.reach(true, Vector3(0.21 - tug * 0.06, 0.53, 0.0 - tug * 0.05), k, Vector3(-0.2, -0.6, 1.0))
			m.head.rotation.z -= 0.2 * k
			m.head.rotation.y += 0.12 * k
		"shrug":
			m.arm_l.rotation = m.arm_l.rotation.lerp(Vector3(0.5, 0, 0.15), k)
			m.arm_r.rotation = m.arm_r.rotation.lerp(Vector3(-0.5, 0, 0.15), k)
			m.body.position.y += 0.014 * sin(u * PI) * k
			m.head.rotation.x += 0.2 * _act_dir * cos(u * PI) * k
		"radio":
			# La main gauche à la radio de l'épaule, la tête s'incline pour parler, puis elle écoute.
			a.reach(false, Vector3(a.ahead(0.72, -0.12) + 0.02, 0.72, -0.13), k, Vector3(-0.2, -0.6, -1.0))
			m.head.rotation.y += 0.34 * k
			m.head.rotation.x -= (0.16 + sin(u * 26.0) * 0.02 * (1.0 - smoothstep(0.5, 0.6, u))) * k
			m.head.rotation.z -= 0.14 * k
		"belt":
			# Il remonte son ceinturon d'un petit coup.
			var up := sin(clampf(u * 1.6 - 0.2, 0.0, 1.0) * PI)
			m.body.position.y += 0.02 * up * k
			m.body.rotation.x += sin(u * TAU) * 0.06 * k
			m.head.rotation.z += 0.08 * up * k
		"lapel":
			# Il tire sur ses revers, le menton haut.
			var pull := sin(clampf(u * 1.5 - 0.2, 0.0, 1.0) * PI)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(a.ahead(0.64, 0.07) + 0.02 + pull * 0.03, 0.64 - pull * 0.04, side * 0.075), k, Vector3(-0.2, -0.6, side))
			m.body.rotation.z += 0.06 * pull * k
			m.head.rotation.z += 0.12 * k
			m.head.rotation.x += sin(u * TAU) * 0.1 * k
		"knuckles":
			# Un poing dans la paume.
			var press := absf(sin(u * PI * 2.0)) * 0.05
			a.reach(true, Vector3(a.ahead(0.56) + 0.08, 0.56, 0.07 - press), k, Vector3(-0.2, -0.4, 1.0))
			a.reach(false, Vector3(a.ahead(0.56) + 0.08, 0.56, -0.07 + press * 0.4), k, Vector3(-0.2, -0.4, -1.0))
			m.head.rotation.y += _act_dir * 0.2 * sin(u * PI) * k
		"wipe":
			# Il essuie son comptoir en larges ronds, le nez dessus.
			var turn := u * TAU * 3.0
			a.reach(true, Vector3(0.31 + sin(turn) * 0.035, 0.5, 0.08 + cos(turn) * 0.13), k, Vector3(-0.3, -0.1, 1.0))
			m.hold_prop("rag_0", k > 0.5)
			m.body.rotation.y += cos(turn) * 0.1 * k
			m.body.rotation.z -= 0.08 * k
			m.head.rotation.z -= 0.2 * k
		"lock":
			# Elle remet une mèche derrière l'oreille.
			var back := smoothstep(0.2, 0.8, u)
			a.reach(true, Vector3(0.2 - back * 0.17, 0.86 + back * 0.03, 0.3 + back * 0.05), k, Vector3(-0.1, -0.7, 1.0))
			m.head.rotation.x -= 0.14 * k
			m.head.rotation.y += 0.2 * k
		"ache":
			# Les mains sur les reins, il se redresse.
			var up := sin(u * PI)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(-a.behind(0.48) + 0.02, 0.49, side * 0.12), k, Vector3(-0.4, 0.2, side))
			m.body.rotation.z += 0.3 * up * k
			m.head.rotation.z += 0.14 * up * k
			for leg: Node3D in [m.leg_l, m.leg_r]:
				leg.rotation.z -= 0.3 * up * k
		"nod":
			# Une chanson en tête.
			var beat := sin(u * TAU * 5.0)
			m.head.rotation.z += (beat * 0.09 - 0.04) * k
			m.body.position.y -= absf(beat) * 0.012 * k
		"watch":
			# L'heure à son poignet.
			a.reach(false, Vector3(a.ahead(0.58) + 0.06, 0.6, -0.02), k, Vector3(0.1, -0.3, -1.0))
			m.head.rotation.z -= 0.26 * k
			m.head.rotation.y += 0.05 * k
		"dust":
			# Il s'époussette.
			var brush := sin(u * PI * 5.0) * 0.045
			a.reach(true, Vector3(0.2, 0.55 + brush, -0.03), k, Vector3(-0.3, -0.6, 1.0))
			m.head.rotation.z -= 0.2 * k
		"bounce":
			# Il se balance sur ses genoux, les mains dans la poche, les pieds bien plantés.
			var beat := absf(sin(u * PI * 5.0))
			var way := 1.0 if int(u * 5.0) % 2 == 0 else -1.0
			m.body.position.y -= beat * 0.03 * k
			m.body.rotation.x += way * beat * 0.07 * k
			m.head.rotation.x -= way * beat * 0.06 * k
		"neck":
			# La nuque raide : la tête roule d'une épaule à l'autre.
			m.head.rotation.x += sin(u * TAU) * 0.3 * k
			m.head.rotation.z += 0.12 * k
		"sweep":
			# La lampe balaie devant lui, d'un côté puis de l'autre ; la tête suit le rond de lumière.
			var way := sin(u * TAU) * _act_dir
			a.reach(false, Vector3(a.ahead(0.5, -0.06) + 0.13, 0.5, -0.09 + way * 0.07), k, Vector3(-0.4, -0.2, -1.0))
			m.body.rotation.y -= way * 0.3 * k
			m.head.rotation.y -= way * 0.3 * k
			m.leg_l.rotation.y += way * 0.3 * k
			m.leg_r.rotation.y += way * 0.3 * k
		"brow":
			# Il s'éponge le front du revers du bras.
			var pass_by := smoothstep(0.15, 0.85, u)
			# Les bras sont courts, la tête grosse : c'est elle qui se penche vers la main.
			a.reach(true, Vector3(0.36, 0.86, 0.17 - pass_by * 0.12), k, Vector3(0.0, -0.4, 1.0))
			m.head.rotation.z -= 0.3 * k
			m.head.rotation.x += lerpf(-0.2, 0.16, pass_by) * k
		"wring":
			# Il s'essuie les mains à un chiffon.
			var twist := sin(u * TAU * 3.0) * 0.03
			a.reach(true, Vector3(a.ahead(0.52) + 0.08, 0.52 + twist, 0.045), k, Vector3(-0.3, -0.4, 1.0))
			a.reach(false, Vector3(a.ahead(0.52) + 0.08, 0.52 - twist, -0.045), k, Vector3(-0.3, -0.4, -1.0))
			m.hold_prop("rag_0", k > 0.5)
			m.head.rotation.z -= 0.16 * k
		"measure":
			# Elle tend un mètre imaginaire entre ses mains, puis juge d'un coup d'œil.
			var wide := smoothstep(0.1, 0.5, u) * 0.17
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(a.ahead(0.6) + 0.1, 0.6, side * (0.05 + wide)), k, Vector3(-0.3, -0.5, side))
			m.head.rotation.x += 0.16 * smoothstep(0.5, 0.7, u) * k
			m.head.rotation.z -= 0.08 * k
		"snip":
			# Deux doigts en ciseaux près de l'oreille : clic, clic, clic.
			var clip := absf(sin(u * PI * 4.0))
			a.reach(true, Vector3(0.27 + clip * 0.03, 0.83, 0.26), k, Vector3(-0.2, -0.7, 1.0))
			m.head.rotation.x -= (0.1 + clip * 0.05) * k
			m.head.rotation.y += 0.14 * k
		"inspect":
			# Une pierre à la lumière : la main monte devant l'œil, il se penche.
			a.reach(true, Vector3(0.4, 0.86 + sin(u * TAU) * 0.015, 0.09), k, Vector3(-0.1, -0.8, 1.0))
			m.head.rotation.x += 0.16 * k
			m.head.rotation.y += 0.1 * k
			m.body.rotation.z -= 0.05 * k
		"tap":
			# Les doigts pianotent sur le comptoir.
			var beat := absf(sin(u * PI * 6.0)) * 0.035
			a.reach(true, Vector3(0.3, 0.5 + beat, 0.17), k, Vector3(-0.4, -0.1, 1.0))
			m.head.rotation.x += 0.12 * _act_dir * k
		"rub":
			# Il se frotte les mains.
			var slide := sin(u * TAU * 3.0) * 0.025
			a.reach(true, Vector3(a.ahead(0.56) + 0.08 + slide, 0.56, 0.02), k, Vector3(-0.3, -0.4, 1.0))
			a.reach(false, Vector3(a.ahead(0.56) + 0.08 - slide, 0.56, -0.02), k, Vector3(-0.3, -0.4, -1.0))
			m.body.rotation.z -= 0.05 * k
			m.head.rotation.y += _act_dir * 0.18 * k
		"call":
			# Une main en porte-voix, il appelle le client.
			a.reach(true, Vector3(0.3, 0.8, 0.17), k, Vector3(-0.2, -0.7, 1.0))
			m.head.rotation.z += (0.12 + 0.06 * absf(sin(u * PI * 3.0))) * k
			m.body.rotation.y += _act_dir * 0.18 * k
			m.leg_l.rotation.y -= _act_dir * 0.18 * k
			m.leg_r.rotation.y -= _act_dir * 0.18 * k


# ————————————————————————— Regard —————————————————————————

func _look(delta: float, speed: float, busy: bool) -> void:
	var want := Vector2.ZERO
	var on := 0.0
	if look_at != Vector3.INF and not busy and _act != "look":
		var to := m.to_local(look_at)
		var yaw := atan2(-to.z, to.x)
		if absf(yaw) < 2.1:
			var most := deg_to_rad(lerpf(DATA.GAZE_TURN, DATA.GAZE_WALK, clampf(speed / 3.0, 0.0, 1.0)))
			want = Vector2(clampf(yaw, -most, most), clampf(atan2(to.y - CharacterModel.HEAD_Y, Vector2(to.x, to.z).length()), -0.3, 0.3))
			on = 1.0
	_heed = move_toward(_heed, on, delta * (6.0 if on > 0.0 else 3.0))
	_yaw = lerpf(_yaw, want.x, 1.0 - exp(-10.0 * delta))
	_pitch = lerpf(_pitch, want.y, 1.0 - exp(-10.0 * delta))
	var k := smoothstep(0.0, 1.0, _heed)
	m.head.rotation.y = lerpf(m.head.rotation.y, _yaw - m.body.rotation.y, k)
	m.head.rotation.z += _pitch * k
	# Les yeux vont voir avant la tête, puis se recentrent quand elle arrive.
	var ahead := want.x - _yaw
	if on == 0.0 and not busy:
		ahead = sin(m._time * 0.37 + 0.55 + m._rhythm * 9.0) * 0.35 * smoothstep(0.35, 0.8, absf(sin(m._time * 0.21 + 0.3 + m._rhythm * 4.0)))
	var eyes := Vector2(clampf(-ahead * 0.05, -0.02, 0.02), clampf(want.y * 0.05, -0.012, 0.012))
	var now := m.gaze.lerp(eyes, 1.0 - exp(-28.0 * delta))
	if now.distance_squared_to(m.gaze) > 1e-8:
		m.set_gaze(now)


# ————————————————————————— Tomber, se relever —————————————————————————

## Étapes : [moment, bassin, buste (0 droit, + en arrière), pied gauche, pied droit, torsion, écart des jambes].
const DROP := [
	[0.0, Vector2(0.0, 0.324), 0.0, Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.0, 0.1],
	[0.45, Vector2(-0.15, 0.25), 0.55, Vector2(0.06, 0.02), Vector2(0.13, 0.08), 0.15, 0.16],
	[1.0, Vector2(-0.33, 0.15), 1.17, Vector2(-0.02, 0.05), Vector2(-0.01, 0.045), 0.0, 0.2]]
const RISE := [
	[0.0, Vector2(-0.33, 0.15), 1.17, Vector2(-0.02, 0.05), Vector2(-0.01, 0.045), 0.0, 0.2],
	[0.34, Vector2(-0.29, 0.125), 0.62, Vector2(-0.02, 0.0), Vector2(-0.1, 0.0), -0.4, 0.16],
	[0.68, Vector2(-0.1, 0.175), -0.5, Vector2(0.07, 0.0), Vector2(-0.2, 0.01), -0.12, 0.12],
	[1.0, Vector2(0.0, 0.324), 0.0, Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.0, 0.1]]


## Relevé depuis le ventre : il pousse sur ses mains, ramène un genou, se redresse.
const RISE_PRONE := [
	[0.0, Vector2(-0.12, 0.165), -1.3, Vector2(-0.43, 0.05), Vector2(-0.42, 0.05), 0.0, 0.2],
	[0.34, Vector2(-0.2, 0.2), -0.85, Vector2(-0.43, 0.03), Vector2(-0.41, 0.03), 0.12, 0.16],
	[0.68, Vector2(-0.09, 0.19), -0.55, Vector2(0.07, 0.0), Vector2(-0.31, 0.02), 0.1, 0.12],
	[1.0, Vector2(0.0, 0.324), 0.0, Vector2(0.0, 0.0), Vector2(0.0, 0.0), 0.0, 0.1]]

## Sa chute physique (Ragdoll), quand il tombe sous nos yeux ; et le cap qu'il prend en se relevant (NAN : rien).
var tumbling: FigureFall
var new_heading := NAN


## Il tombe pour de vrai. push : élan reçu (m/s, monde) ; how : ce qui l'a frappé (data/falls.gd) ; ground : hauteur du sol.
func collapse(push: Vector3, how: String, carry: Vector3, ground: float, dead: bool) -> Ragdoll:
	if tumbling == null:
		tumbling = FigureFall.new(m)
	rising = false
	if lying <= 0.0:
		lying = 0.01
	_cut()
	return tumbling.begin(push, how, carry, ground, dead)


func doll() -> Ragdoll:
	return tumbling.doll if tumbling else null


func _start_rising() -> void:
	rising = true
	if doll():
		new_heading = doll().get_up()


## Où il en est : à appeler à chaque image, avant animate. down : au sol (assommé, projeté, K.-O.) ;
## left : temps qu'il lui reste à terre (s) ; fast : quelqu'un l'attend ou il court déjà. Renvoie 0 … 1.
func floor_step(delta: float, down: bool, left: float, fast: bool) -> float:
	if down and lying <= 0.0:
		# Presque rien : il plie et se redresse, sans s'étaler.
		rising = left < DATA.GET_UP + DATA.FALL
	var up := 1.0
	if down:
		up = 0.0 if left > DATA.GET_UP or not rising and lying < 1.0 else 1.0 - left / DATA.GET_UP
		if lying >= 1.0 and left <= DATA.GET_UP and not rising:
			_start_rising()
	elif lying > 0.0 and not rising:
		if lying < 1.0:
			# Relâché avant d'avoir touché terre : on finit la chute, puis on se relève.
			up = 0.0
		else:
			_start_rising()
	var goal := 1.0 - up
	var was := lying
	if goal > lying:
		lying = move_toward(lying, goal, delta / DATA.FALL)
		if lying >= 1.0:
			rising = false
	else:
		# Debout pile quand on reprend la main ; s'il doit déjà courir, il se presse.
		var rate := maxf(1.0 / DATA.GET_UP, lying / maxf(left, 0.12)) if down else 1.0 / (DATA.GET_UP_FAST if fast else DATA.GET_UP)
		lying = move_toward(lying, goal, delta * rate)
	_fell = _fell or lying >= 1.0
	if rising and doll():
		doll().rise = 1.0 - lying
	if was > 0.0 and lying <= 0.0:
		rising = false
		if tumbling:
			tumbling.doll = null
			m.press(Vector3(NAN, 0, 0))
		if _fell and calm and (not down or left < 0.06):
			begin("dust")
		_fell = false
	return lying


static func _key(list: Array, u: float) -> Array:
	for i in range(1, list.size()):
		if u <= list[i][0]:
			var a: Array = list[i - 1]
			var b: Array = list[i]
			var k := smoothstep(0.0, 1.0, (u - a[0]) / (b[0] - a[0]))
			return [u, a[1].lerp(b[1], k), lerpf(a[2], b[2], k), a[3].lerp(b[3], k), a[4].lerp(b[4], k), lerpf(a[5], b[5], k), lerpf(a[6], b[6], k)]
	return list[-1]


## Un point du sol (repère des pieds) vu depuis le corps.
func _from_ground(p: Vector3) -> Vector3:
	return m.body.transform.affine_inverse() * p


func _lie() -> void:
	var u := 1.0 - lying if rising else lying
	var fallen := doll()
	var prone := rising and fallen != null and fallen.prone
	var p := _key((RISE_PRONE if prone else RISE) if rising else DROP, u)
	# Relevé d'une vraie chute : ses pieds sont déjà à leur place, c'est lui qui vient au-dessus.
	var ahead := Vector2.ZERO
	if rising and fallen:
		ahead.x = fallen.shift() / m.size * (1.0 - smoothstep(0.0, 1.0, u))
		p[1] += ahead
		p[3] += ahead
		p[4] += ahead
	# La pose laisse la place à la posture debout.
	var k := 1.0 - smoothstep(0.78, 1.0, u) if rising else smoothstep(0.0, 0.25, u)
	var torso: float = p[2]
	var body := m.body
	var stand_at := body.position
	var stand := body.rotation
	body.rotation = Vector3(0, 0, torso)
	body.position = Vector3(p[1].x, p[1].y, 0) - Vector3(-HIP.y * sin(torso), HIP.y * cos(torso), 0)
	for i in 2:
		var leg: Node3D = [m.leg_l, m.leg_r][i]
		var shin: Node3D = [m.shin_l, m.shin_r][i]
		var foot: Vector2 = p[3 + i]
		var b := CharacterModel._bend(m._to_body(foot) - Vector2(HIP.x, HIP.y), CharacterModel.THIGH, CharacterModel.SHIN)
		leg.rotation = leg.rotation.lerp(Vector3(p[6] * (1.0 - 2.0 * i), 0, b.x + b.y), k)
		shin.rotation = shin.rotation.lerp(Vector3(0, 0, -b.y - b.z), k)
	body.rotation = stand.lerp(Vector3(0, p[5], torso), k)
	body.position = stand_at.lerp(body.position, k)
	m.head.rotation = m.head.rotation.lerp(Vector3(0, -p[5] * 0.5, -torso * 0.12 - (0.2 if rising and u > 0.4 else 0.0)), k)
	# Bras : ouverts en tombant ; en se relevant, une main pousse sur le sol, l'autre sur le genou.
	var a := m.gestures()
	var flat := smoothstep(0.2, 0.9, u) if not rising else 1.0 - smoothstep(0.0, 0.25, u)
	m.arm_l.rotation = m.arm_l.rotation.lerp(Vector3(lerpf(0.9, 1.1, flat), 0, lerpf(1.3, 0.45, flat)), k)
	m.arm_r.rotation = m.arm_r.rotation.lerp(Vector3(lerpf(-0.9, -1.1, flat), 0, lerpf(1.3, 0.45, flat)), k)
	m.fore_l.rotation = m.fore_l.rotation.lerp(Vector3(0, 0, 0.35), k)
	m.fore_r.rotation = m.fore_r.rotation.lerp(Vector3(0, 0, 0.35), k)
	if prone:
		var on := (1.0 - smoothstep(0.42, 0.72, u)) * k
		a.reach(true, _from_ground(Vector3(0.12 + ahead.x, 0.0, 0.2)), on)
		a.reach(false, _from_ground(Vector3(0.13 + ahead.x, 0.0, -0.2)), on)
	elif rising:
		var push := (1.0 - flat) * k
		var hand := Vector3(-0.5, 0.0, 0.3).lerp(Vector3(0.1, 0.02, 0.24), smoothstep(0.36, 0.62, u)) + Vector3(ahead.x, 0, 0)
		a.reach(true, _from_ground(hand), push)
		a.reach(false, _from_ground(Vector3(0.08 + ahead.x, 0.2, -0.13)), push * smoothstep(0.3, 0.6, u))


# ————————————————————————— Foulard —————————————————————————

## Les pans se couchent derrière lui quand il court, retombent, suivent la gravité quand il est penché.
func scarf(delta: float, vel: Vector3) -> void:
	if m.tails == null:
		return
	var dt := minf(delta, 0.033)
	var goal := (-vel * 0.24).limit_length(2.6)
	_wind_v += ((goal - _wind) * 95.0 - _wind_v * 11.0) * dt
	_wind = (_wind + _wind_v * dt).limit_length(3.2)
	var turn := m.tails.global_basis.orthonormalized().inverse()
	var air := turn * _wind
	# Le poids : à plat ventre ou en boule, « en bas » n'est plus vers ses pieds.
	air += (turn * Vector3.DOWN - Vector3.DOWN) * 0.9
	# Couché, il est allongé dessus.
	air = air.lerp(Vector3(0.45, 0, 0), smoothstep(0.35, 0.8, lying) * (0.0 if rising and lying < 0.6 else 1.0))
	if lying > 0.35:
		m.tails.set_instance_shader_parameter("sway", Vector4(air.x, air.y, air.z, 4.0))
		return
	# Jamais à travers le dos.
	air.x = minf(air.x, 0.05)
	air.y = clampf(air.y, -1.0, 0.75)
	m.tails.set_instance_shader_parameter("sway", Vector4(air.x, air.y, air.z, 4.0))
