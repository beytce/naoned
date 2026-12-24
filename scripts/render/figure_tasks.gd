class_name FigureTasks
extends RefCounted
## Les gestes utiles d'une figurine (étape 40, parcours témoin) : payer, ramasser, porter une caisse, mettre un masque,
## forcer une porte, écouter un coffre, parler à la radio, sursauter, se pencher pour voir… Posés après la marche et
## les armes (CharacterModel.animate). Affichage seulement ; durées : data/gestures.gd (TASK, WORK).
## Repère du corps : x devant, y en haut, z à droite, en unités de figurine.

const DATA := preload("res://data/gestures.gd")

## Poses qui sortent un objet, et le rangent avec elles.
const WITH_PROP := {"hitch": "m_sign_0", "map": "m_map_0", "shoot": "m_camera_0", "binoculars": "m_binoculars_0"}

var m: CharacterModel

## Geste en cours, temps passé, main libre (vrai : la droite), point visé (monde) et ce qui se passe au contact.
var what := ""
var t := 0.0
var _times: Array = []
var _right := true
var at := Vector3.INF
var _touch := Callable()
var _touch_at := 0.0
var _queue: Array = []

## Travail qui dure : son nom, son point (monde), de quoi l'animer (molette, forêt : 0 … 1).
var work := ""
var work_at := Vector3.INF
var turn := 0.0
## Chacun tremble à son rythme.
var phase := randf() * TAU
var _work_k := 0.0
var _work_was := ""

## Il arme son coup (0 … 1), donné par celui qui mène le combat.
var wind := 0.0
var _wind := 0.0
## Ce qu'il fuit (monde) ; reprend son calme (1 → 0) ; vers où il se retourne.
var haste := 0.0
var _haste := 0.0
var relief := 0.0
var behind := 0.0
## Pied-de-biche en main pendant qu'il force ; vitesse de marche (les genoux ne plient pas en courant).
var bar := true
var _bar: Node3D
var _pace := 0.0
## Caisse portée : son dessous (repère du corps), sa demi-largeur ; INF : rien.
var crate := Vector3.INF
var crate_half := 0.164


func _init(model: CharacterModel) -> void:
	m = model


static func length_of(id: String) -> float:
	var d: Array = DATA.TASK[id]
	return d[0] + d[1] + d[2]


## touch : appelé quand la main arrive (fin de l'action, ou à la part donnée de l'action).
## times : d'autres durées que celles de data/gestures.gd (un saut plus long).
func begin(id: String, point := Vector3.INF, touch := Callable(), part := 0.0, times: Array = []) -> void:
	_finish()
	what = id
	t = 0.0
	_times = times if not times.is_empty() else DATA.TASK[id]
	at = point
	_touch = touch
	_touch_at = _times[0] + _times[1] * part
	# Une arme en main : l'autre travaille.
	_right = m.weapon == "fists" and not (m._umbrella and m._umbrella.visible)


## Après celui en cours.
func then(id: String, point := Vector3.INF, touch := Callable(), part := 0.0) -> void:
	if what == "":
		begin(id, point, touch, part)
	else:
		_queue.append([id, point, touch, part])


## Coupé (stick, coup reçu) : ce qui devait être fait l'est, la pose se défait toute seule.
func stop() -> void:
	_queue.clear()
	_finish()


func _finish() -> void:
	var f := _touch
	_touch = Callable()
	what = ""
	if f.is_valid():
		f.call()


func busy() -> bool:
	return what != "" or work != "" or _work_k > 0.01


func quiet() -> bool:
	return what == "" and work == "" and _work_k <= 0.0 and wind <= 0.0 and _wind <= 0.0 and haste <= 0.0 and _haste <= 0.0 and relief <= 0.0 \
		and crate == Vector3.INF and not m.keep_prop and slant == 0.0


## Avancement du geste : 0 pendant l'anticipation, 0 … 1 pendant l'action, 1 ensuite.
func go() -> float:
	return clampf((t - float(_times[0])) / maxf(0.01, float(_times[1])), 0.0, 1.0) if what != "" else 1.0


func _in_body(p: Vector3) -> Vector3:
	return m.body.global_transform.affine_inverse() * p


## Au comptoir, il se tient de trois quarts (tour ajouté au corps, rad) et se sert de la main que l'on voit
## (1 la droite, -1 la gauche, 0 comme d'habitude). Donné par HandWork.
var slant := 0.0
var near := 0


## Sur le comptoir, du côté de la main que l'on voit : sinon sa propre tête la cacherait.
func _on_desk(p: Vector3) -> Vector3:
	var q := _reachable(p)
	return Vector3(0.36, q.y, 0.27 * near) if near != 0 else q


## Le point visé, ramené devant lui à portée de main.
func _reachable(p: Vector3, high := 0.95, low := 0.2) -> Vector3:
	if p == Vector3.INF:
		return Vector3(0.33, 0.55, 0.05)
	var q := _in_body(p)
	return Vector3(clampf(q.x, 0.2, 0.42), clampf(q.y, low, high), clampf(q.z, -0.3, 0.3))


func pose(delta: float, speed := 0.0) -> void:
	_pace = clampf(speed / 3.0, 0.0, 1.0)
	_wind = move_toward(_wind, wind, delta / 0.14)
	_haste = move_toward(_haste, haste, delta / 0.12)
	relief = maxf(0.0, relief - delta)
	if _haste > 0.0:
		_run_away(_haste)
	if relief > 0.0:
		_calm_down()
	if _wind > 0.0 and m.swing <= 0.0:
		_arm_the_blow(smoothstep(0.0, 1.0, _wind))
	_works(delta)
	if slant != 0.0 and near != 0:
		m.head.rotation.y -= slant * 0.65
	if crate != Vector3.INF:
		_hold_crate()
	elif m.keep_prop and what == "" and not (_work_was == "trophy" and _work_k > 0.0):
		# Le sachet dans la main, le bras plié.
		var side := -1.0 if m.prop_left else 1.0
		m.gestures().reach(not m.prop_left, Vector3(0.17, 0.44, 0.2 * side), 0.9, Vector3(-0.6, -0.4, side))
	if what == "":
		return
	t += delta
	if _touch.is_valid() and t >= _touch_at:
		var f := _touch
		_touch = Callable()
		f.call()
	var total: float = _times[0] + _times[1] + _times[2]
	if t >= total:
		what = ""
		if m._prop_id in ["notes_0", "paperbag_0", "phone_1"] and not m.keep_prop:
			m.hold_prop(m._prop_id, false)
		if not _queue.is_empty():
			var q: Array = _queue.pop_front()
			begin(q[0], q[1], q[2], q[3])
		return
	var k := smoothstep(0.0, 1.0, clampf(t / maxf(0.01, _times[0]), 0.0, 1.0)) * (1.0 - smoothstep(total - _times[2], total, t))
	_shot(what, go(), k)


func _shot(id: String, u: float, k: float) -> void:
	var a := m.gestures()
	var r := _right if near == 0 or not id in ["pay", "receive"] else near > 0
	var s := 1.0 if r else -1.0
	var mir := Vector3(1, 1, s)
	match id:
		"skid":
			# Talons plantés, buste en arrière, un bras devant l'autre derrière.
			var q := 1.0 - smoothstep(_times[1], _times[1] + _times[2], t)
			m.body.rotation.z += 0.34 * q
			m.body.position.y -= 0.03 * q
			m.head.rotation.z -= 0.2 * q
			m.leg_l.rotation.z = lerpf(m.leg_l.rotation.z, 0.42, q)
			m.leg_r.rotation.z = lerpf(m.leg_r.rotation.z, 0.12, q)
			m.shin_l.rotation.z = lerpf(m.shin_l.rotation.z, -0.12, q)
			m.shin_r.rotation.z = lerpf(m.shin_r.rotation.z, -0.6, q)
			m.arm_l.rotation = m.arm_l.rotation.lerp(Vector3(0.7, 0, -0.35), q)
			m.arm_r.rotation = m.arm_r.rotation.lerp(Vector3(-0.7, 0, 0.3), q)
		"pay":
			# La main va à la poche, puis pose les billets devant lui.
			var pocket := Vector3(a.ahead(0.42, 0.16) - 0.04, 0.4, 0.2)
			var there := _on_desk(at)
			var way := pocket.lerp(there, smoothstep(0.0, 0.8, u)) * (mir if at == Vector3.INF else Vector3.ONE)
			if at != Vector3.INF:
				way = (pocket * mir).lerp(there, smoothstep(0.0, 0.8, u))
			a.reach(r, way, k, Vector3(-0.3, -0.5, s))
			if m.weapon == "fists" or not r:
				m.prop_left = not r
				m.hold_prop("notes_0", _touch.is_valid() and u > 0.02, Color("#7fa37a"))
			m.body.rotation.z -= 0.1 * k * u
			m.head.rotation.z -= 0.14 * k
		"receive":
			# Il prend ce qu'on lui tend et le range à sa ceinture.
			var there := _on_desk(at)
			m.prop_left = not r and m.weapon == "fists"
			var belt := Vector3(a.ahead(0.44, 0.17) - 0.02, 0.44, 0.24 * s)
			a.reach(r, there.lerp(belt, smoothstep(0.35, 1.0, u)), k, Vector3(-0.4, -0.3, s))
			m.head.rotation.z -= 0.12 * k
		"mask":
			# Les deux mains au visage, la tête baissée ; il la relève masqué.
			for side: float in ([1.0, -1.0] if m.weapon == "fists" else [-1.0]):
				a.reach(side > 0.0, Vector3(0.24, 0.8 + 0.1 * u, side * 0.13), k, Vector3(0.1, -0.7, side))
			m.head.rotation.z -= 0.34 * k * (1.0 - smoothstep(0.55, 1.0, u))
			m.body.rotation.z -= 0.06 * k
		"grab":
			# Il se penche, attrape, et ramène la main vers le sac.
			var bend := k * (1.0 - smoothstep(0.35, 1.0, u))
			m.body.rotation.z -= 0.34 * bend
			m.head.rotation.z += 0.1 * bend
			var q := _reachable(at, 0.9, 0.12) if at != Vector3.INF else Vector3(0.34, 0.36, 0.1 * s)
			a.reach(r, q.lerp(Vector3(-0.06, 0.5, 0.27 * s), smoothstep(0.3, 1.0, u)), k, Vector3(-0.5, -0.1, s))
		"lift", "unload":
			# Genoux pliés, deux mains dessous, il se redresse et cale la caisse contre lui.
			var low := k * (1.0 - smoothstep(0.15, 1.0, u)) * (1.0 if id == "lift" else 0.45)
			_squat(low)
		"drop", "load":
			var low := k * smoothstep(0.0, 0.8, u) * (1.0 if id == "drop" else 0.4)
			_squat(low)
		"radio":
			# La main à l'épaule, la tête penchée vers le micro.
			a.reach(false, Vector3(a.ahead(0.72, -0.12) + 0.02, 0.72, -0.13), k, Vector3(-0.2, -0.6, -1.0))
			m.head.rotation.y += 0.34 * k
			m.head.rotation.x -= (0.16 + sin(t * 24.0) * 0.025) * k
			m.head.rotation.z -= 0.12 * k
		"startle":
			# Un sursaut : épaules hautes, mains ouvertes, la tête vers le bruit.
			var up := k * (1.0 - 0.6 * u)
			m.body.position.y += 0.045 * up
			m.body.rotation.z += 0.16 * up
			m.head.position.y -= 0.02 * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.24, 0.74, side * 0.27), k, Vector3(-0.3, -0.7, side))
		"peek":
			# Il se penche d'un côté puis de l'autre pour mieux voir ; l'un filme avec son téléphone.
			var sway := sin(t * 1.7)
			m.body.rotation.z -= 0.16 * k
			m.body.rotation.x += sway * 0.12 * k
			m.head.rotation.z += 0.12 * k
			m.head.rotation.x -= sway * 0.06 * k
			if m.phone_out and m._phone:
				a.reach(true, Vector3(0.3, 0.8, 0.12), k, Vector3(-0.1, -0.7, 0.9))
			else:
				# La main en visière, un moment.
				a.reach(true, Vector3(0.24, 0.98, 0.16), k * smoothstep(0.1, 0.2, u) * (1.0 - smoothstep(0.5, 0.6, u)), Vector3(-0.1, -0.5, 1.0))
		"emerge":
			# Il sort de la voiture : plié sous le toit, un pied, puis debout.
			var q := 1.0 - smoothstep(0.1, 1.0, u)
			m.body.rotation.z -= 0.5 * q
			m.body.position.y -= 0.12 * q
			m.head.rotation.z += 0.3 * q
			for leg: Array in [[m.leg_l, m.shin_l, 1.25], [m.leg_r, m.shin_r, 0.6]]:
				(leg[0] as Node3D).rotation.z = lerpf((leg[0] as Node3D).rotation.z, leg[2], q)
				(leg[1] as Node3D).rotation.z = lerpf((leg[1] as Node3D).rotation.z, -float(leg[2]) * 1.1, q)
			a.reach(false, Vector3(0.12, 0.74, -0.32), k * q, Vector3(-0.3, -0.5, -1.0))
		"cash":
			# Le marchand prend les billets et les range au tiroir.
			var drawer := _reachable(at, 0.8, 0.5)
			a.reach(true, Vector3(0.33, 0.62, 0.02).lerp(drawer, smoothstep(0.3, 1.0, u)), k, Vector3(-0.3, -0.3, 1.0))
			m.prop_left = false
			m.hold_prop("notes_0", u > 0.1 and u < 0.98, Color("#7fa37a"))
			m.body.rotation.z -= 0.12 * k
			m.head.rotation.z -= 0.16 * k
			m.head.rotation.y -= clampf(drawer.z, -0.3, 0.3) * u * k
		"hand":
			# Il tend l'achat par-dessus le comptoir.
			a.reach(true, Vector3(0.14, 0.5, 0.2).lerp(Vector3(0.34, 0.64, 0.03), smoothstep(0.0, 0.7, u)), k, Vector3(-0.3, -0.3, 1.0))
			m.hold_prop("paperbag_0", _touch.is_valid())
			m.body.rotation.z -= 0.1 * k * u
		_:
			_daily(id, u, k)


## Le reste des gestes (étape 40, morceau 4).
func _daily(id: String, u: float, k: float) -> void:
	var a := m.gestures()
	# Au coffre, la main du côté de la caméra.
	var r := near > 0 if near != 0 else _right
	var s := 1.0 if r else -1.0
	match id:
		"leap":
			# Un pied sur le bord, il se ramasse, s'élance une jambe devant, retombe genoux pliés.
			var up := smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.78, 1.0, u))
			var land := smoothstep(0.82, 1.0, u)
			_squat((0.5 * (1.0 - smoothstep(0.0, 0.2, u)) + 0.55 * land) * k)
			m.body.rotation.z -= 0.16 * up
			m.head.rotation.z += 0.1 * up
			for leg: Array in [[m.leg_l, m.shin_l, 1.15, -0.85], [m.leg_r, m.shin_r, -0.55, -0.6]]:
				_turn(leg[0], leg[2], up)
				_turn(leg[1], leg[3], up)
			var back := k * (1.0 - smoothstep(0.0, 0.15, u))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(-0.16, 0.52, side * 0.33), back, Vector3(-1.0, 0.2, side))
				a.reach(side > 0.0, Vector3(0.14, 0.8 - 0.1 * side, side * 0.42), up, Vector3(-0.2, -0.8, side))
		"climb":
			# Les deux mains sur le bord : il se tire, pose un genou, puis un pied, et se redresse.
			var hang := k * (1.0 - smoothstep(0.62, 0.95, u))
			var knee := smoothstep(0.22, 0.55, u) * (1.0 - smoothstep(0.0, 1.0, clampf((t - _times[0] - _times[1]) / _times[2], 0.0, 1.0)))
			m.body.rotation.z -= 0.2 * hang + 0.5 * knee
			m.head.rotation.z += 0.2 * hang + 0.3 * knee
			_turn(m.leg_l, 1.75, knee)
			_turn(m.shin_l, -1.7, knee)
			_turn(m.leg_r, lerpf(-0.25, 0.7, smoothstep(0.6, 1.0, u)), maxf(hang, knee))
			_turn(m.shin_r, lerpf(-0.5, -1.4, smoothstep(0.6, 1.0, u)), maxf(hang, knee))
			var edge := _in_body(at) if at != Vector3.INF else Vector3(0.3, 0.7, 0.0)
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, edge + Vector3(0.03, 0.03, side * 0.19), hang, Vector3(-0.5, 0.5, side))
		"shake":
			# Il s'ébroue : la tête, puis les bras, comme un chien mouillé mais plus digne.
			var on := k * (1.0 - _pace)
			var beat := sin(t * 34.0)
			m.head.rotation.y += beat * 0.34 * on * (1.0 - smoothstep(0.35, 0.7, u))
			m.body.rotation.y -= beat * 0.1 * on
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.12, 0.4 + 0.05 * sin(t * 30.0 + side), side * 0.4), on, Vector3(-0.4, -0.3, side))
		"phone":
			# De la poche à hauteur du menton ; le pouce de l'autre main tape l'écran.
			var pocket := Vector3(a.ahead(0.42, 0.18) - 0.06, 0.4, 0.23)
			var up := Vector3(0.33, 0.62, 0.1)
			var tap := 0.012 * maxf(0.0, sin(t * 26.0)) * smoothstep(0.9, 1.0, u)
			m.prop_left = false
			m.hold_prop("phone_1", u > 0.05 and _open_phone(k))
			a.reach(true, pocket.lerp(up, smoothstep(0.0, 1.0, u)), k, Vector3(-0.3, -0.6, 1.0))
			a.reach(false, Vector3(0.34, 0.6 - tap, 0.0), k * smoothstep(0.4, 1.0, u), Vector3(-0.2, -0.7, -1.0))
			m.head.rotation.z -= 0.24 * k * u
		"safe":
			# Accroupi de trois quarts : la main tourne le volant, puis tire le battant.
			_squat(0.5 * k)
			m.body.rotation.z += 0.16 * k
			var turn := u * TAU * 1.25
			var knob := _reachable(at, 0.8, 0.3)
			a.reach(r, knob + Vector3(0, cos(turn) * 0.05, sin(turn) * 0.05), k, Vector3(-0.3, -0.4, s))
			m.head.rotation.z -= 0.1 * k
			m.head.rotation.x += 0.1 * k * s
		"wardrobe":
			# Une main sur chaque battant ; elles s'écartent avec eux.
			var wide := smoothstep(0.05, 0.8, u)
			for side: float in ([1.0, -1.0] if m.weapon == "fists" else [-1.0]):
				a.reach(side > 0.0, Vector3(0.4 - 0.22 * wide, 0.62, side * (0.05 + 0.34 * wide)), k, Vector3(-0.4, -0.5, side))
			m.body.rotation.z -= 0.1 * k * (1.0 - wide)
		"stretch":
			# Les bras au ciel, le dos creusé, la tête en arrière, puis tout retombe.
			var up := k * smoothstep(0.0, 0.3, u)
			m.body.rotation.z += 0.16 * up
			m.head.rotation.z += 0.24 * up
			m.body.position.y += 0.015 * up
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(-0.06, 1.28, side * (0.2 + 0.12 * u)), up, Vector3(-0.3, 0.1, side))
			if up > 0.4:
				m.vital().feel("asleep")
		"admire":
			# Il écarte les bras, se regarde d'un côté puis de l'autre, et relève la tête, content.
			var side_to := sin(u * PI * 2.0)
			m.body.rotation.y += 0.32 * side_to * k
			m.head.rotation.y += 0.3 * side_to * k
			m.head.rotation.z -= 0.36 * k * (1.0 - smoothstep(0.7, 0.95, u))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.12, 0.42, side * 0.4), k, Vector3(-0.5, -0.2, side))
			if u > 0.7:
				m.vital().feel("happy")
		"ladder":
			# Barreau après barreau : une main, un genou, l'autre main, l'autre genou.
			var climb := u * 3.0 * PI
			for side: float in [1.0, -1.0]:
				var beat := 0.5 + 0.5 * sin(climb + (0.0 if side > 0.0 else PI))
				a.reach(side > 0.0, Vector3(0.32, 0.72 + 0.34 * beat, side * 0.13), k, Vector3(-0.4, -0.5, side))
				_turn(m.leg_r if side > 0.0 else m.leg_l, 0.35 + 0.95 * (1.0 - beat), k)
				_turn(m.shin_r if side > 0.0 else m.shin_l, -0.4 - 1.0 * (1.0 - beat), k)
			m.head.rotation.z += 0.24 * k
		"halt":
			# « Halte ! » Le bras tendu, la paume devant, l'autre main au sifflet puis au ceinturon.
			a.reach(false, Vector3(0.47, 0.8, -0.08), k, Vector3(-0.2, -0.7, -1.0))
			m.fore_l.rotation.y -= 0.2 * k
			if m.weapon == "fists" or m.weapon == "":
				a.reach(true, Vector3(0.27, 0.92, 0.05).lerp(Vector3(0.05, 0.45, 0.28), smoothstep(0.35, 0.6, u)), k, Vector3(-0.2, -0.7, 1.0))
			m.body.rotation.y += 0.22 * k
			m.head.rotation.y -= 0.2 * k
		"toss":
			# Le bras part en arrière puis passe par-dessus l'épaule.
			var throw := smoothstep(0.0, 1.0, u)
			m.body.rotation.y -= 0.4 * k * (1.0 - 1.7 * throw)
			m.body.rotation.z -= 0.16 * k * throw
			a.reach(true, Vector3(-0.2, 0.86, 0.34).lerp(Vector3(0.42, 0.82, 0.08), throw), k, Vector3(-0.8, 0.3, 0.7))
			a.reach(false, Vector3(0.36, 0.8, -0.16).lerp(Vector3(0.02, 0.5, -0.32), throw), k, Vector3(-0.3, -0.5, -1.0))
			if m._held:
				m._held.visible = u < 0.5
		"raise":
			# Il attrape le deux-roues couché et le redresse en se relevant.
			_squat(k * (1.0 - smoothstep(0.1, 1.0, u)))
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.36, lerpf(0.2, 0.62, u), side * 0.2), k, Vector3(-0.5, 0.1, side))
		_:
			FigureMoments.shot(self, id, u, k)


## Le téléphone disparaît dans la poche à la fin du geste.
func _open_phone(k: float) -> bool:
	return go() < 1.0 or k > 0.25


static func _turn(n: Node3D, z: float, k: float) -> void:
	n.rotation.z = lerpf(n.rotation.z, z, k)


## Les jambes plient, le buste suit ; low : 0 debout … 1 la main au sol.
func _squat(low: float) -> void:
	low *= 1.0 - _pace
	m.body.position.y -= 0.19 * low
	m.body.rotation.z -= 0.6 * low
	m.head.rotation.z += 0.22 * low
	for leg: Array in [[m.leg_l, m.shin_l, 1.7], [m.leg_r, m.shin_r, 1.35]]:
		(leg[0] as Node3D).rotation.z = lerpf((leg[0] as Node3D).rotation.z, float(leg[2]), low)
		(leg[1] as Node3D).rotation.z = lerpf((leg[1] as Node3D).rotation.z, -float(leg[2]) * 1.15, low)


## Les deux mains de chaque côté de la caisse, où qu'elle soit (au sol, dans les bras, au bord du coffre).
func _hold_crate() -> void:
	var a := m.gestures()
	for side: float in [1.0, -1.0]:
		# Par le haut des côtés tant qu'elle est basse, par-dessous dans les bras.
		a.reach(side > 0.0, crate + Vector3(-0.055, lerpf(0.19, 0.04, clampf(crate.y / 0.4, 0.0, 1.0)), side * (crate_half + 0.012)), 1.0, Vector3(-0.5, -0.5, side * 0.8))
	m.body.rotation.z += 0.05


# ————————————————————————— Travaux qui durent —————————————————————————

func _works(delta: float) -> void:
	if work != "":
		_work_was = work
	_work_k = move_toward(_work_k, 1.0 if work != "" else 0.0, delta / DATA.WORK[0 if work != "" else 1])
	var k := smoothstep(0.0, 1.0, _work_k)
	if _bar:
		_bar.visible = k > 0.4 and bar and _work_was in ["pry", "heave"]
	if work != "haircut" and _work_was == "haircut" and m._prop_id.begins_with("scissors"):
		m.hold_prop(m._prop_id, false)
	if _camera and (_work_was != "film" or k < 0.35):
		_camera.visible = false
	if work != _work_was and WITH_PROP.has(_work_was) and k < 0.4:
		m.hold_prop(WITH_PROP[_work_was], false)
	if k <= 0.0:
		return
	var a := m.gestures()
	var time := m._time
	var spot := _reachable(work_at)
	match _work_was:
		"pry", "heave":
			# Le pied-de-biche à deux mains : il pousse par à-coups, tout le poids dessus.
			var push := pow(0.5 + 0.5 * sin(time * 7.0), 2.0)
			var heave := _work_was == "heave"
			var mid := Vector3(0.27, 0.47 + (0.12 * push if heave else 0.0), 0.02)
			var tip := Vector3(0.52, 0.5 if not heave else 0.16 + 0.12 * push, -0.1 + 0.12 * push * (0.0 if heave else 1.0))
			_hold_bar(mid, tip)
			var way := (tip - mid).normalized()
			a.reach(true, mid - way * 0.12, k, Vector3(-0.4, -0.3, 1.0))
			a.reach(false, mid + way * 0.05, k, Vector3(-0.2, -0.5, -1.0))
			m.body.rotation.z -= (0.16 + 0.1 * push) * k
			m.body.rotation.y += (0.18 - 0.36 * push) * k * (0.3 if heave else 1.0)
			m.head.rotation.z -= 0.08 * k
			m.head.rotation.y -= (0.18 - 0.36 * push) * 0.6 * k
			m.leg_l.rotation.z = lerpf(m.leg_l.rotation.z, 0.5, k)
			m.shin_l.rotation.z = lerpf(m.shin_l.rotation.z, -0.65, k)
			m.leg_r.rotation.z = lerpf(m.leg_r.rotation.z, -0.2, k)
			m.shin_r.rotation.z = lerpf(m.shin_r.rotation.z, -0.25, k)
		"pick":
			# Accroupi devant la serrure, deux doigts qui travaillent, la tête penchée.
			_squat(0.42 * k)
			m.body.rotation.z += 0.12 * k
			a.reach(true, Vector3(0.34, 0.56 + sin(time * 5.1) * 0.012, 0.05), k, Vector3(-0.4, -0.5, 1.0))
			a.reach(false, Vector3(0.35, 0.54, -0.04 + sin(time * 3.7) * 0.01), k, Vector3(-0.4, -0.5, -1.0))
			m.head.rotation.x -= 0.2 * k
			m.head.rotation.z -= 0.06 * k
		"listen":
			# L'oreille contre l'acier, une main sur la molette.
			_squat(0.3 * k)
			m.body.rotation.z -= 0.08 * k
			m.head.rotation.y += 1.15 * k
			m.head.rotation.x -= 0.12 * k
			var c := Vector3(0.35, 0.56, 0.13)
			a.reach(true, c + Vector3(0, cos(turn * TAU) * 0.035, sin(turn * TAU) * 0.035), k, Vector3(-0.3, -0.4, 1.0))
			a.reach(false, Vector3(0.36, 0.7, -0.2), k, Vector3(-0.2, -0.6, -1.0))
		"drill":
			# Les bras vibrent avec la perceuse, le corps pousse.
			var buzz := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.006
			m.body.rotation.z -= 0.2 * k
			m.body.position += buzz * 0.6 * k
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.34, 0.555, side * 0.07) + buzz, k, Vector3(-0.5, -0.2, side))
			m.leg_r.rotation.z = lerpf(m.leg_r.rotation.z, -0.32, k)
			m.head.rotation.z -= 0.1 * k
		"cut":
			# Un cercle tracé dans la vitre, le souffle retenu.
			var ang := turn * TAU
			m.body.rotation.z -= 0.24 * k
			a.reach(true, Vector3(0.33 + sin(ang) * 0.05, 0.6, 0.03 + cos(ang) * 0.09), k, Vector3(-0.3, -0.1, 1.0))
			a.reach(false, Vector3(0.3, 0.6, -0.17), k, Vector3(-0.3, -0.2, -1.0))
			m.head.rotation.z -= 0.18 * k
		"fill":
			# Penché sur le butin, une main puis l'autre jusqu'au sac.
			m.body.rotation.z -= 0.36 * k
			_squat(0.22 * k)
			for side: float in ([1.0, -1.0] if m.weapon == "fists" else [-1.0]):
				var u := 0.5 + 0.5 * sin(time * 9.0 + (0.0 if side > 0.0 else PI))
				a.reach(side > 0.0, Vector3(0.35, 0.33, side * 0.12).lerp(Vector3(-0.02, 0.5, side * 0.3), smoothstep(0.2, 0.9, u)), k, Vector3(-0.5, 0.0, side))
		"seated":
			# Assis bien droit, les mains sur les cuisses.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(0.27, 0.42, side * 0.15), k, Vector3(-0.5, -0.1, side))
		"button":
			# Dans la cabine : il finit de se boutonner, les coudes au corps.
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(a.ahead(0.6) + 0.04, 0.62 - 0.09 * fposmod(time * 1.1, 1.0), side * (0.04 + 0.015 * sin(time * 11.0 + side))), k, Vector3(-0.3, -1.0, side * 0.3))
			m.head.rotation.z -= 0.2 * k
		"asleep":
			# Sur le dos, les mains croisées sur le ventre, qui montent et descendent.
			var slow := sin(time * 1.6) * 0.012
			for side: float in [1.0, -1.0]:
				a.reach(side > 0.0, Vector3(a.ahead(0.52) + 0.03 + slow, 0.52, side * 0.06), k, Vector3(-0.2, -0.2, side))
			_turn(m.leg_l, 0.08, k)
			_turn(m.leg_r, 0.02, k)
			_turn(m.shin_l, -0.12, k)
			_turn(m.shin_r, -0.05, k)
		"haircut":
			# Ciseaux d'une main, une mèche tendue de l'autre ; il penche la tête pour juger.
			var snip := absf(sin(time * 13.0))
			var hair := _in_body(work_at) if work_at != Vector3.INF else Vector3(0.4, 0.95, 0.0)
			hair = Vector3(clampf(hair.x - 0.18, 0.26, 0.44), clampf(hair.y, 0.7, 1.06), clampf(hair.z, -0.1, 0.1))
			var drift := Vector3(0.0, sin(time * 2.3) * 0.05, sin(time * 1.7) * 0.07)
			m.prop_left = false
			m.hold_prop("scissors_0" if snip > 0.4 else "scissors_1", work != "")
			a.reach(true, hair + drift + Vector3(0, 0.02 * snip, 0.09), k, Vector3(-0.2, -0.6, 1.0))
			a.reach(false, hair + drift * 0.6 + Vector3(0.0, 0.05, -0.12), k, Vector3(-0.2, -0.6, -1.0))
			m.head.rotation.x += 0.14 * sin(time * 1.1) * k
			m.head.rotation.z -= 0.08 * k
		"type":
			# Au clavier : les deux mains devant lui, les doigts qui pianotent, la tête un peu penchée vers l'écran.
			var spin := time * 13.0
			for side: float in [1.0, -1.0]:
				var hit := maxf(0.0, sin(spin * (1.0 if side > 0.0 else 0.83) + side))
				a.reach(side > 0.0, Vector3(a.ahead(0.56) + 0.17, 0.56 - 0.02 * hit, side * (0.1 + 0.03 * sin(time * 1.7 + side))), k, Vector3(-0.5, -0.5, side))
			m.head.rotation.z -= (0.13 + 0.05 * sin(time * 0.9)) * k
			m.head.rotation.y += 0.16 * sin(time * 0.55) * k
		"pilfer":
			# Penché vers son dos, deux doigts tendus, l'autre main en retrait : il décroche le badge.
			a.reach(_right, Vector3(0.44, 0.6 + 0.02 * sin(time * 16.0), 0.05 * (1.0 if _right else -1.0)), k, Vector3(-0.4, -0.4, 1.0 if _right else -1.0))
			_squat(0.16 * k)
			m.body.rotation.z -= 0.2 * k
			m.head.rotation.y += 0.5 * sin(time * 5.0) * k
		"tap":
			# Une main sur le boîtier.
			a.reach(_right, spot + Vector3(0, 0, sin(time * 12.0) * 0.012), k, Vector3(-0.3, -0.4, 1.0 if _right else -1.0))
			m.head.rotation.z -= 0.08 * k
		_:
			FigureMoments.work(self, _work_was, k, time)


## Le téléphone couché, tenu à deux mains pour filmer : l'écran vers lui, l'objectif et son point rouge vers la scène.
func film(k: float) -> void:
	if _camera == null:
		_camera = Node3D.new()
		_camera.position = Vector3(0.39, 0.965, 0.0)
		m.body.add_child(_camera)
		for part: Array in [[Vector3(0.022, 0.115, 0.215), Vector3.ZERO, Color("#23222b"), false], [Vector3(0.006, 0.095, 0.19), Vector3(-0.013, 0, 0), Color("#9fd9f2"), true],
				[Vector3(0.012, 0.034, 0.034), Vector3(0.014, 0.026, 0.07), Color("#0e0e14"), false], [Vector3(0.012, 0.024, 0.024), Vector3(0.014, 0.026, 0.03), Color("#ff3b30"), true]]:
			var box := BoxMesh.new()
			box.size = part[0]
			var mat := StandardMaterial3D.new()
			mat.albedo_color = part[2]
			mat.roughness = 0.35
			if part[3]:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			box.material = mat
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.position = part[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_camera.add_child(mi)
	_camera.visible = k > 0.4


## Il ne l'a plus (pris, tombé) : d'où il est parti (monde), INF s'il ne filmait pas.
func lose_camera() -> Vector3:
	if _camera == null or not _camera.visible:
		return Vector3.INF
	_camera.visible = false
	return _camera.global_position


var _camera: Node3D


## Le pied-de-biche, tenu dans le repère du corps : son milieu et son bec.
func _hold_bar(mid: Vector3, tip: Vector3) -> void:
	if _bar == null:
		_bar = m._mesh(m.body, ["crowbar_0"], {"shiny": Color("#8d3a30"), "band": Color("#2c2a30")}, {})
	var x := (tip - mid).normalized()
	var z := x.cross(Vector3.UP).normalized()
	_bar.transform = Transform3D(Basis(x, z.cross(x), z), mid + x * 0.02)


# ————————————————————————— Se battre, avoir peur —————————————————————————

## Il recule l'épaule et lève le poing (ou l'arme) : on voit le coup venir.
func _arm_the_blow(k: float) -> void:
	var a := m.gestures()
	m.body.rotation.y -= 0.5 * k
	m.body.rotation.z += 0.12 * k
	m.head.rotation.y += 0.42 * k
	m.head.rotation.z -= 0.08 * k
	m.leg_l.rotation.z = lerpf(m.leg_l.rotation.z, 0.34, k * 0.7)
	m.leg_r.rotation.z = lerpf(m.leg_r.rotation.z, -0.26, k * 0.7)
	if m.weapon == "fists":
		a.reach(true, Vector3(-0.12, 0.74, 0.36), k, Vector3(-1.0, 0.1, 0.5))
	else:
		m.arm_r.rotation = m.arm_r.rotation.lerp(Vector3(0.35, 0, 2.2), k)
		m.fore_r.rotation = m.fore_r.rotation.lerp(Vector3(0, 0, 0.7), k)
	a.reach(false, Vector3(0.26, 0.66, -0.1), k, Vector3(-0.2, -0.6, -1.0))


## Il fuit : buste en avant ; les uns lèvent les bras, les autres serrent leur sac.
func _run_away(k: float) -> void:
	var a := m.gestures()
	m.body.rotation.z -= 0.16 * k
	m.head.rotation.z += 0.1 * k
	var kind := int(m.get_instance_id() / 16) % 3
	if kind == 0:
		var flap := sin(m._time * 15.0) * 0.05
		for side: float in [1.0, -1.0]:
			a.reach(side > 0.0, Vector3(0.12, 0.93 + flap * side, side * 0.36), k, Vector3(-0.4, -0.5, side))
	elif kind == 1:
		for side: float in [1.0, -1.0]:
			a.reach(side > 0.0, Vector3(a.ahead(0.56) + 0.05, 0.56, side * 0.05), k, Vector3(-0.3, -0.6, side))


## La peur est passée : il ralentit, regarde derrière lui, ses épaules retombent.
func _calm_down() -> void:
	var u := 1.0 - relief / DATA.CALM_DOWN
	var k := smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.8, 1.0, u))
	var back := sin(clampf((u - 0.08) / 0.5, 0.0, 1.0) * PI)
	m.head.rotation.y += behind * 1.15 * back
	m.body.rotation.y += behind * 0.3 * back
	var sigh := sin(clampf((u - 0.6) / 0.35, 0.0, 1.0) * PI)
	m._step_squash -= sigh * 0.03
	m.body.rotation.z += (0.06 * sigh - 0.05) * k
