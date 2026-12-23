class_name FigureActs
extends RefCounted
## Les gestes d'une figurine (étape 39, témoin 2) : sortir et ranger une arme, la porter, viser, recharger,
## tendre la main vers une poignée, s'asseoir, parler, lever les mains, téléphoner. Ils se posent par-dessus
## la marche (CharacterModel.animate appelle joints, puis lay). Affichage seulement ; durées : data/gestures.gd.
##
## Repère du corps : x vers l'avant, y vers le haut, z vers la droite, en unités de figurine (1 = 1,83 m environ).

const DATA := preload("res://data/gestures.gd")

var m: CharacterModel

## — Armes —
## Ce qu'il doit avoir en main, et les armes qu'il possède (celles qu'on voit rangées sur lui).
var want := "fists"
var owned: Array = []
var _phase := ""
var _t := 0.0
var _last := {"hip": "", "back": ""}
var _slots := {}
var _slot_ids := {"hip": "", "back": ""}
## Vise (visée tenue), et recul du dernier tir (1 → 0).
var aiming := false
var _aim := 0.0
var _kick := 0.0
var _kick_deg := 0.0
## Rechargement en cours : avancement de 0 à 1 (négatif : non).
var reload := -1.0
## Écarte l'arme du corps, quelle que soit la pose (étape 40).
var _clear: WeaponClear
## La main revient de la ceinture ou du dos avec l'arme : où, et combien il en reste (1 → 0).
var _from := ["", 0.0]
var _long_l := false

## — Mains tendues vers un point du monde —
var goal_l := Vector3.INF
var goal_r := Vector3.INF
var _grab_l := 0.0
var _grab_r := 0.0
var _at_l := Vector3.ZERO
var _at_r := Vector3.ZERO

## — Corps —
## 0 debout … 1 assis au volant ; 0 … 1 mains en l'air ; 0 … 1 mains menottées dans le dos ;
## 0 … 1 téléphone à l'oreille ; coup de coude (1 → 0) ; plié pour passer sous un toit.
var seat := 0.0
var raised := 0.0
const STRETCH := 0.45
var _stretched := false
var cuffed := 0.0
var calling := 0.0
var elbow := 0.0
var duck := 0.0
var _phone: Node3D
var _cuffs: Node3D

## — Parler —
var _say_t := -1.0
var _say_kind := 0
var _bye := -1.0
var listening := false


func _init(model: CharacterModel) -> void:
	m = model


## Rien en cours : la figurine peut s'en passer.
func idle() -> bool:
	return _say_t < 0.0 and _bye < 0.0 and calling <= 0.0 and raised <= 0.0 and cuffed <= 0.0 and _grab_l <= 0.0 \
		and _grab_r <= 0.0 and goal_l == Vector3.INF and goal_r == Vector3.INF and not listening and not m.handy and not striking()


func striking() -> bool:
	return not _blow.is_empty() or _punched


## Mains libres, rien en route (étape 40) : ni arme qu'on sort ou qu'on recharge, ni porte, ni parole.
func quiet() -> bool:
	return idle() and _phase == "" and want == m.weapon and seat <= 0.0 and duck <= 0.0 and elbow <= 0.0 and reload < 0.0 and not aiming


# ————————————————————————— Coups (étape 40) —————————————————————————

## Coup en cours : durées, temps passé, arme, main (1 droite, -1 gauche), coup fort.
var _blow := []
var _blow_t := 0.0
var _blow_id := "fists"
var _hand := -1.0
var _heavy := false
var _wind := 0.0
var _hit := 0.0
var _after := 0.0
var _punched := false


## Place devant lui : où s'arrête le poing (sur le torse d'en face, jamais dedans) et combien il peut s'avancer
## ou doit reculer le buste pour que les deux grosses têtes ne se touchent pas.
var _far := 0.8
var _room := 1.0
const HEADS := 1.42
const CHEST := 0.44


## Il frappe. Un nouveau coup part de la pose en cours, sans attendre la fin du précédent.
## away : distance de celui qu'il touche (m).
func strike(id: String, heavy := false, away := INF) -> void:
	_far = clampf((away - CHEST) / CharacterModel.SCALE, 0.36, 0.8)
	_room = clampf((away - HEADS) / CharacterModel.SCALE, -0.3, 1.0)
	_blow_id = id
	_heavy = heavy
	_blow = DATA.BLOW["heavy" if heavy and id == "fists" else id if DATA.BLOW.has(id) else "fists"]
	_blow_t = 0.0
	# À mains nues : gauche, droite, puis le coup fort du droit.
	_hand = 1.0 if id != "fists" or heavy or _blow_side < 0.0 else -1.0
	_blow_side = _hand
	m.swing = 1.0


var _blow_side := 1.0


## Temps entre l'appui et l'impact.
static func lands_after(id: String, heavy := false) -> float:
	var b: Array = DATA.BLOW["heavy" if heavy and id == "fists" else id if DATA.BLOW.has(id) else "fists"]
	return b[0] + b[1]


func _step_blow(delta: float) -> void:
	if _blow.is_empty():
		if _punched:
			_punched = false
			m.arm_l.scale = Vector3.ONE
			m.arm_r.scale = Vector3.ONE
		return
	_blow_t += delta
	var a: float = _blow[0]
	var b: float = a + _blow[1]
	var c: float = b + _blow[2]
	var d: float = c + _blow[3]
	m.swing = maxf(0.0, 1.0 - _blow_t / d)
	_wind = smoothstep(0.0, a, _blow_t) * (1.0 - smoothstep(a, b, _blow_t))
	_hit = smoothstep(a, b, _blow_t) * (1.0 - smoothstep(c, d, _blow_t))
	_after = clampf((_blow_t - b) / float(_blow[2]), 0.0, 1.0)
	if _blow_t >= d:
		_blow = []
		m.swing = 0.0
		_wind = 0.0
		_hit = 0.0
		return
	if _blow_id == "fists":
		_punch()
	else:
		_sweep()


## Tout le corps frappe : il s'arme à l'opposé, se détend, et reste un instant au bout de son geste.
func _body_in(turn: float, lean: float, step: float) -> void:
	var on := _wind + _hit
	m.body.rotation.y = lerpf(m.body.rotation.y, 0.0, on) + turn
	m.body.rotation.z += lean
	m.head.rotation.y = lerpf(m.head.rotation.y, 0.0, on) - turn * 0.86
	m.head.rotation.z -= lean * 0.7
	# Trop près : il a reculé le buste en s'armant, et le bras fait le reste.
	step = minf(step, _room)
	if step < 0.0:
		m.body.position.x += step * minf(1.0, _wind + _hit)
		step = 0.0
	if m.airborne or m._pace > 1.5:
		return
	# Un pas en avant, l'autre jambe tendue derrière.
	var lead := m.leg_l if _hand > 0.0 else m.leg_r
	var lead_shin := m.shin_l if _hand > 0.0 else m.shin_r
	var rear := m.leg_r if _hand > 0.0 else m.leg_l
	var rear_shin := m.shin_r if _hand > 0.0 else m.shin_l
	m.body.position.x += step * _hit - 0.03 * _wind
	m.body.position.y -= 0.022 * _hit + 0.012 * _wind
	_to(lead, Vector3(lead.rotation.x, 0, 0.62), _hit)
	_to(lead_shin, Vector3(0, 0, -0.5), _hit)
	_to(rear, Vector3(rear.rotation.x, 0, -0.55), _hit)
	_to(rear_shin, Vector3(0, 0, -0.12), _hit)
	_to(rear, Vector3(rear.rotation.x, 0, 0.12), _wind)
	_to(rear_shin, Vector3(0, 0, -0.45), _wind)


func _punch() -> void:
	var s := _hand
	var right := s > 0.0
	_punched = true
	var arm := m.arm_r if right else m.arm_l
	var other := m.arm_l if right else m.arm_r
	arm.scale = Vector3.ONE * (1.0 + DATA.PUNCH_STRETCH * _hit)
	other.scale = Vector3.ONE
	if _heavy:
		# Coup montant : il se ramasse, puis tout le corps se déplie.
		_body_in(s * (-0.75 * _wind + 0.7 * _hit), -0.3 * _wind + 0.1 * _hit, 0.05)
		m.body.position.y += (0.075 * (1.0 - _after * 0.6)) * _hit - 0.05 * _wind
		reach(right, Vector3(0.02, 0.32, s * 0.3), _wind, Vector3(-1, 0.2, s * 0.6))
		reach(right, _front(minf(0.46, _far + 0.06), 1.02 - 0.05 * _after, 0.02 * s), _hit, Vector3(0.2, -1.0, s * 0.8))
	else:
		var far := 1.0 if right else 0.8
		_body_in(s * (-0.6 * _wind + 0.66 * far * _hit), 0.1 * _wind - 0.17 * far * _hit, 0.07 * far)
		reach(right, Vector3(-0.17, 0.56, s * 0.33), _wind, Vector3(-1, 0.3, s * 0.4))
		reach(right, _front(_far, 0.7 - 0.03 * _after, 0.0), _hit, Vector3(0, -0.6, s))
	# L'autre poing garde le menton.
	reach(not right, Vector3(0.21, 0.63, -s * 0.13), _wind + _hit, Vector3(-0.3, -1.0, -s * 0.8))


## Un point droit devant lui, quelle que soit la torsion du buste (repère des pieds → repère du corps).
func _front(x: float, y: float, z: float) -> Vector3:
	return m.body.transform.affine_inverse() * Vector3(x, y, z)


## Où pointe la lame ou la batte pendant le coup (repère du corps).
var _blade := Vector3.FORWARD


func _sweep() -> void:
	# Avancement de l'arc : armé (0), à l'impact (0,6), au bout de l'élan (1), puis retour.
	var a: float = _blow[0]
	var go := smoothstep(a, a + _blow[1], _blow_t) * 0.6 + smoothstep(0.0, 0.32, _after) * 0.4
	var on := _wind + _hit
	match _blow_id:
		"bat":
			var turn := lerpf(2.5, -1.05, go)
			_body_in(lerpf(-0.75, 0.6, go) * on, -0.08 * _hit, 0.07)
			_blade = Vector3(cos(turn), lerpf(0.55, 0.1, minf(1.0, go * 1.6)) + 0.35 * smoothstep(0.6, 1.0, go), sin(turn))
			var h := turn * 0.5
			var grip := Vector3(0.1 + 0.2 * cos(h), 0.6, 0.29 * sin(h) + 0.03)
			reach(true, grip, on, Vector3(-0.4, -1.0, 0.5))
		"wrench":
			# De haut en bas, en passant à côté de sa grosse tête : de l'épaule droite vers le genou gauche.
			var turn := lerpf(2.1, -0.75, go)
			_body_in(lerpf(-0.4, 0.45, go) * on, 0.16 * _wind - 0.22 * _hit, 0.06)
			_blade = Vector3(cos(turn), sin(turn), lerpf(0.75, -0.3, go))
			var h := lerpf(1.35, -0.35, go)
			reach(true, Vector3(0.05 + 0.27 * cos(h), 0.62 + 0.2 * sin(h), lerpf(0.4, 0.06, go)), on, Vector3(-0.2, -0.4, 1.0))
			reach(false, Vector3(0.18, 0.6, -0.17), on * 0.8, Vector3(-0.3, -1.0, -0.8))
		_:
			# Couteau : une entaille rapide, d'en haut à droite vers la gauche.
			_body_in(lerpf(-0.6, 0.55, go) * on, -0.12 * _hit, 0.08)
			var turn := lerpf(1.1, -0.9, go)
			_blade = Vector3(cos(turn), 0.12, sin(turn))
			reach(true, Vector3(lerpf(0.05, 0.3, minf(1.0, go * 1.7)), lerpf(0.74, 0.58, go), lerpf(0.36, -0.1, go)), on, Vector3(-0.5, -0.8, 1.0))
			reach(false, Vector3(0.16, 0.58, -0.2), on * 0.8, Vector3(-0.3, -1.0, -0.8))


## Une réplique : un geste, chaque fois différent.
func say(seed_value: int) -> void:
	_say_t = 0.0
	_say_kind = (absi(seed_value) + _say_kind + 1) % 4


func bye() -> void:
	_bye = 0.0


func kick(id: String) -> void:
	_kick = 1.0
	_cycle = 0.0
	_kick_deg = float(DATA.RECOIL.get(id, 6.0))
	_aim = 1.0


## Temps depuis le dernier coup, et recul de la pièce mobile (m) : la main gauche suit la pompe.
var _cycle := 9.0
var _slid := 0.0


## La mécanique après un coup : la culasse claque en arrière, la pompe va et vient, le barillet tourne d'un cran.
func _mechanism(delta: float) -> void:
	if _cycle > 2.0:
		return
	_cycle += delta
	var piece := m.moving
	if piece == null or not is_instance_valid(piece):
		_slid = 0.0
		return
	match m.weapon:
		"revolver":
			var k := smoothstep(0.0, 1.0, clampf(_cycle / DATA.DRUM, 0.0, 1.0))
			var axis := Transform3D(Basis(Vector3.RIGHT, k * TAU / 6.0), Vector3(0, 0.012, 0))
			piece.transform = axis * Transform3D(Basis(), Vector3(0, -0.012, 0))
		"shotgun":
			_slid = -0.1 * _there_and_back(DATA.PUMP)
			piece.position = Vector3(_slid, 0, 0)
		"pistol", "smg", "sniper":
			var d: Array = DATA.BOLT if m.weapon == "sniper" else DATA.SLIDE
			_slid = -(0.05 if m.weapon != "sniper" else 0.07) * _there_and_back([0.0, d[0], d[1]])
			piece.position = Vector3(_slid, 0, 0)


func _there_and_back(d: Array) -> float:
	var u := _cycle - float(d[0])
	return smoothstep(0.0, float(d[1]), u) * (1.0 - smoothstep(float(d[1]), float(d[1]) + float(d[2]), u))


## L'arme est tout de suite en main (il tire avant d'avoir fini de la sortir, ou partie relue).
func ready_now() -> void:
	_phase = ""
	_t = 0.0
	if m.weapon != want:
		_stowed(m.weapon)
		m._hold(want)
	_dress()


## L'arme voulue est-elle en main ?
func in_hand() -> bool:
	return m.weapon == want and _phase != "stow"


func _stowed(id: String) -> void:
	var p := String(DATA.PLACE.get(id, ""))
	if p != "":
		_last[p] = id


static func place_of(id: String) -> String:
	return String(DATA.PLACE.get(id, ""))


## Avance le changement d'arme. Renvoie [main vers quelle place, combien] pour la pose.
func _swap(delta: float) -> Array:
	if _phase == "":
		if want == m.weapon:
			return ["", 0.0]
		_t = 0.0
		_phase = "stow" if m.weapon != "fists" and place_of(m.weapon) != "" else "draw"
	_t += delta
	if _phase == "stow":
		var s: Array = DATA.STOW
		if want == m.weapon:
			# Il se ravise : l'arme n'a pas quitté sa main.
			_phase = ""
			return ["", 0.0]
		var from := place_of(m.weapon)
		if _t < s[0] + s[1]:
			return [from, smoothstep(0.0, s[0] + s[1], _t)]
		# La main est à sa place : l'arme y reste, et la suivante sort.
		_stowed(m.weapon)
		m._hold("fists")
		_dress()
		_t = 0.0
		_phase = "draw" if want != "fists" else "back"
		_put = from
		if _phase == "back":
			return [from, 1.0]
		if place_of(want) == from:
			# Déjà au bon endroit : pas besoin de repartir de loin.
			_t = float(DATA.DRAW[from][0])
	if _phase == "back":
		if _t >= DATA.STOW[2] or want != m.weapon:
			_phase = "" if want == m.weapon else "draw"
			_t = 0.0
		return [_put, 1.0 - clampf(_t / float(DATA.STOW[2]), 0.0, 1.0)]
	var to := place_of(want)
	if to == "":
		m._hold(want)
		_dress()
		_phase = ""
		return ["", 0.0]
	var d: Array = DATA.DRAW[to]
	var grab: float = d[0] + d[1] * 0.45
	if _t < grab:
		return [to, smoothstep(0.0, grab, _t)]
	if m.weapon != want:
		m._hold(want)
		_dress()
	var total: float = d[0] + d[1] + d[2]
	if _t >= total:
		_phase = ""
		return ["", 0.0]
	return [to, 1.0 - smoothstep(grab, total, _t)]


## Où il vient de poser l'arme rangée ("hip" ou "back") : la main en revient.
var _put := "hip"


## Montre les armes rangées : une à la ceinture, une dans le dos (la dernière portée, sinon la première possédée).
func _dress() -> void:
	for p: String in ["hip", "back"]:
		var id := ""
		if _last[p] != "" and _last[p] != m.weapon and owned.has(_last[p]):
			id = _last[p]
		else:
			for w: String in owned:
				if w != m.weapon and place_of(w) == p:
					id = w
		if id == _slot_ids[p]:
			continue
		_slot_ids[p] = id
		if _slots.has(p):
			(_slots[p] as Node3D).queue_free()
			_slots.erase(p)
		if id == "" or not PlantKit.has("weapon_" + id):
			continue
		var n := Node3D.new()
		m.body.add_child(n)
		n.transform = _slots_place(p, id)
		m._weapon_mesh(n, id)
		_slots[p] = n


var _places := {}


func _slots_place(p: String, id: String) -> Transform3D:
	var key := p + ("+" if id in CharacterModel.GUNS and id != "pepper" else "-")
	if not _places.has(key):
		_places[key] = _slot_place(p, id)
	return _places[key]


## Où se range une arme (repère du corps), mesuré sur ce qu'il porte : contre la hanche, un peu en arrière, canon ou
## lame vers le bas ; ou en travers du dos, sous la tête, la poignée du côté de la main droite.
func _slot_place(p: String, id: String) -> Transform3D:
	var gun: bool = id in CharacterModel.GUNS and id != "pepper"
	if p == "hip":
		# À plat contre la hanche, derrière le bras qui balance.
		var out := Vector3(-0.72, 0, 0.694)
		var side := Vector3(0.694, 0, 0.72)
		var top := CharacterModel.HIP.y + 0.085
		var far := _skin(func(q: Vector3) -> bool: return absf(q.dot(side)) < 0.05 and q.y > top - 0.22 and q.y < top + 0.05, out) + 0.036
		var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP))
		return Transform3D(turn * Basis(Vector3(0, 0, 1), -PI / 2.0 if gun else 0.0), out * far + Vector3(0, top, 0))
	# La sangle descend de l'épaule droite vers la hanche gauche.
	var along := Vector3(0, -0.46, -0.888)
	var grip := Vector3(0, 0.69, 0.27)
	var length := 0.76
	var deep := _skin(func(q: Vector3) -> bool:
		var t := clampf(Vector2(q.y - grip.y, q.z - grip.z).dot(Vector2(along.y, along.z)), -0.2, length)
		return Vector2(q.y - grip.y - along.y * t, q.z - grip.z - along.z * t).length() < 0.075, Vector3(-1, 0, 0))
	grip.x = -deep - 0.045
	if gun:
		return Transform3D(Basis(along, Vector3(0, 0.888, -0.46), Vector3(1, 0, 0)), grip)
	grip.x -= 0.03
	return Transform3D(Basis(Vector3(1, 0, 0), -along, Vector3(1, 0, 0).cross(-along)), grip)


## Demi-largeur de sa tenue aux hanches (manteau, robe).
func _girth() -> float:
	if not _places.has("girth"):
		_places["girth"] = Transform3D(Basis(), Vector3(0, 0, _skin(func(q: Vector3) -> bool: return q.y > 0.3 and q.y < 0.5, Vector3(0, 0, 1))))
	return _places["girth"].origin.z


## Jusqu'où va son vêtement (ou son sac) dans une direction, là où ce filtre le demande.
## Jusqu'où va son habit devant lui (ou derrière) à cette hauteur ; z : à droite (+) ou à gauche (−).
func ahead(y: float, z := 0.0) -> float:
	return _depth(y, z, Vector3(1, 0, 0))


func behind(y: float, z := 0.0) -> float:
	return _depth(y, z, Vector3(-1, 0, 0))


## Quelque chose a changé dans son dos (sac de butin) : les places se mesurent à nouveau.
func refit() -> void:
	_places.clear()
	for k: String in _slot_ids:
		_slot_ids[k] = "?"
	_dress()


func _depth(y: float, z: float, way: Vector3) -> float:
	var key := "%.2f|%.2f|%d" % [y, absf(z), int(way.x)]
	if not _places.has(key):
		_places[key] = Transform3D(Basis(), Vector3(_skin(func(q: Vector3) -> bool: return absf(q.y - y) < 0.05 and absf(q.z - z) < 0.06, way), 0, 0))
	return _places[key].origin.x


func _skin(near: Callable, way: Vector3) -> float:
	var most := 0.0
	for c in m.body.get_children():
		if c is MeshInstance3D and c != m.tails:
			var mi: MeshInstance3D = c
			most = maxf(most, _reach_of(mi.mesh, mi.transform, near, way))
	if m._locks and way.x < 0.0:
		# Les cheveux longs tombent dans le dos.
		most = maxf(most, _reach_of(m._locks.mesh, Transform3D(Basis.from_scale(m.head.scale), m.head.position) * m._locks.transform, near, way))
	return most


static func _reach_of(mesh: Mesh, xf: Transform3D, near: Callable, way: Vector3) -> float:
	var most := 0.0
	for v: Vector3 in CharacterModel.points_of(mesh):
		var q := xf * v
		if q.dot(way) > most and near.call(q):
			most = q.dot(way)
	return most


## Les armes possédées ont changé (achat, confiscation).
func set_owned(list: Array) -> void:
	if list == owned:
		return
	owned = list.duplicate()
	_dress()


# ————————————————————————— Poses —————————————————————————

## Bras qui atteint un point (repère du corps). pole : de quel côté va le coude. k : part du geste.
func reach(right: bool, to: Vector3, k: float, pole := Vector3.ZERO) -> void:
	if k <= 0.0:
		return
	var arm: Node3D = m.arm_r if right else m.arm_l
	var fore: Node3D = m.fore_r if right else m.fore_l
	var side := 1.0 if right else -1.0
	if pole == Vector3.ZERO:
		pole = Vector3(-0.5, -1.0, side * 0.7)
	var l1 := CharacterModel.UPPER * arm.scale.y
	var l2 := CharacterModel.FORE * arm.scale.y
	var t := to - arm.position
	var d := clampf(t.length(), absf(l1 - l2) + 0.03, l1 + l2 - 0.003)
	var dir := t.normalized()
	var side_v := (pole - dir * pole.dot(dir)).normalized()
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var u := (dir * cos(a) + side_v * sin(a)).normalized()
	var f := (dir * d - u * l1).normalized()
	var hinge := u.cross(f)
	if hinge.length() < 0.001:
		hinge = Vector3(0, 0, 1)
	hinge = hinge.normalized()
	var q := Basis((-u).cross(hinge), -u, hinge).orthonormalized().get_rotation_quaternion()
	arm.basis = Basis(arm.basis.orthonormalized().get_rotation_quaternion().slerp(q, k)).scaled_local(arm.scale)
	fore.rotation = Vector3(lerpf(fore.rotation.x, 0.0, k), lerpf(fore.rotation.y, 0.0, k), lerpf(fore.rotation.z, u.angle_to(f), k))


static func _to(n: Node3D, r: Vector3, k: float) -> void:
	n.rotation = n.rotation.lerp(r, k)


## La main va à la ceinture, ou derrière l'épaule.
func _hand_to(p: String, k: float) -> void:
	_from = [p, k]
	if p == "hip":
		var there := _slots_place(p, m.weapon if m.weapon != "fists" else want).origin
		var way := Vector3(0.03, 0.46, _girth() + 0.1).lerp(there, smoothstep(0.45, 1.0, k))
		reach(true, way, smoothstep(0.0, 0.45, k), Vector3(-1, 0.1, 0.8))
	elif p == "back":
		# Par le côté : devant, puis au large de l'épaule, puis derrière.
		var way := Vector3(0.02, 0.64, 0.46).lerp(Vector3(-0.2, 0.7, 0.33), smoothstep(0.5, 1.0, k))
		reach(true, way, smoothstep(0.0, 0.5, k), Vector3(-0.2, -0.5, 1.0))
		m.body.rotation.y -= 0.18 * k


## Avant le lissage des articulations.
func joints(delta: float) -> void:
	_from = ["", 0.0]
	if _long_l:
		_long_l = false
		m.arm_l.scale = Vector3.ONE
	if m.supple or m.handy:
		_armed(delta)
	_step_blow(delta)
	_grab_l = move_toward(_grab_l, 0.0 if goal_l == Vector3.INF else 1.0, delta * (12.0 if goal_l != Vector3.INF else 6.0))
	_grab_r = move_toward(_grab_r, 0.0 if goal_r == Vector3.INF else 1.0, delta * (12.0 if goal_r != Vector3.INF else 6.0))
	if goal_l != Vector3.INF:
		_at_l = m.body.global_transform.affine_inverse() * goal_l
	if goal_r != Vector3.INF:
		_at_r = m.body.global_transform.affine_inverse() * goal_r
	reach(false, _at_l, smoothstep(0.0, 1.0, _grab_l))
	reach(true, _at_r, smoothstep(0.0, 1.0, _grab_r))
	if duck > 0.0:
		m.body.rotation.z -= 0.55 * duck
		m.head.rotation.z += 0.25 * duck
	if seat > 0.0:
		for t: Array in [[m.leg_l, m.shin_l], [m.leg_r, m.shin_r]]:
			_to(t[0], Vector3(0, 0, 1.35), seat)
			_to(t[1], Vector3(0, 0, -0.8), seat)
	if elbow > 0.0:
		# Armé, puis détente du coude vers la vitre.
		var hit := 1.0 - elbow
		var k := smoothstep(0.0, 0.25, hit) * (1.0 - smoothstep(0.75, 1.0, hit))
		var go := smoothstep(0.35, 0.5, hit)
		_to(m.arm_r, Vector3(-0.55, 0, lerpf(0.3, 1.35, go)), k)
		_to(m.fore_r, Vector3(0, 0, 2.3), k)
		m.body.rotation.y += lerpf(-0.4, 0.55, go) * k
	_talk(delta)
	if calling > 0.0:
		_call(delta)
	if raised > 0.0:
		# Bras courts, grosse tête : ils s'étirent un peu, sinon ses mains resteraient sous le menton.
		var shake := sin(m._time * 22.0) * 0.012
		m.arm_l.scale = Vector3.ONE * (1.0 + STRETCH * raised)
		m.arm_r.scale = m.arm_l.scale
		_stretched = true
		reach(true, Vector3(0.10 + shake, 1.02, 0.42), raised, Vector3(0.2, -0.6, 1.0))
		reach(false, Vector3(0.10 - shake, 1.02, -0.42), raised, Vector3(0.2, -0.6, -1.0))
	elif _stretched:
		_stretched = false
		m.arm_l.scale = Vector3.ONE
		m.arm_r.scale = Vector3.ONE
	if cuffed > 0.0:
		var pole := Vector3(-0.6, 0.0, 1.0)
		reach(true, Vector3(-0.19, 0.42, 0.045), cuffed, pole)
		reach(false, Vector3(-0.19, 0.42, -0.045), cuffed, pole * Vector3(1, 1, -1))
		m.head.rotation.z -= 0.22 * cuffed
		m.body.rotation.z -= 0.06 * cuffed
	if cuffed > 0.9 and _cuffs == null:
		_cuffs = _cuff_mesh()
	elif cuffed <= 0.0 and _cuffs != null:
		_cuffs.queue_free()
		_cuffs = null


func _armed(delta: float) -> void:
	var gun := m.weapon in CharacterModel.GUNS
	var up := gun and (aiming or m.aim > 0.0) and reload < 0.0
	_aim = move_toward(_aim, 1.0 if up else 0.0, delta / (DATA.AIM_UP if up else DATA.AIM_DOWN))
	_kick = maxf(0.0, _kick - delta / DATA.RECOIL_BACK)
	_mechanism(delta)
	if m.swim > 0.01:
		return
	if m.roll > 0.0 or m.life and m.life.lying > 0.0 or m.pivot.rotation.z > 0.3:
		# En boule ou à terre : l'arme part sur le côté, loin de lui.
		if m.weapon != "fists" and m.roll > 0.0:
			reach(true, Vector3(0.06, 0.56, SIDE + 0.17), 1.0, Vector3(-0.4, -1.0, 0.4))
		return
	var hand := _swap(delta)
	if m.swing > 0.0 or m.pose != "":
		return
	var carry: String = DATA.CARRY.get(m.weapon, "one" if m.weapon != "fists" else "")
	var step := sin(m.phase) * minf(1.0, m._pace / 3.0)
	var aim := smoothstep(0.0, 1.0, _aim)
	var back := deg_to_rad(_kick_deg) * _kick * _kick
	match carry:
		"one":
			reach(true, Vector3(0.18 + step * 0.035, 0.47, maxf(SIDE, _girth() + 0.02)), 1.0 - aim, Vector3(-0.7, -0.9, 0.7))
		"shoulder":
			reach(true, Vector3(0.17, 0.6 + step * 0.008, SIDE + 0.01), 1.0, Vector3(-0.2, -1.0, 0.7))
		"two":
			# De profil : épaule gauche en avant, crosse contre l'épaule droite, sous le menton.
			m.body.rotation.y -= 0.5 * aim
			m.head.rotation.y += 0.46 * aim
			reach(true, Vector3(0.25, 0.48 + step * 0.01, 0.16).lerp(Vector3(0.27 - back * 0.2, 0.62, 0.1), aim), 1.0, Vector3(-0.4, -0.8, 1.0))
	if gun and aim > 0.0:
		if carry != "two":
			# Épaule en avant, bras presque tendu : on voit d'un coup ce qu'il vise.
			_to(m.arm_r, Vector3(0.1, 0, 1.5 + back), aim)
			_to(m.fore_r, Vector3(0, 0, 0.08 + back * 0.6), aim)
			m.body.rotation.y += 0.28 * aim
			m.head.rotation.y -= 0.26 * aim
			m.arm_r.rotation.y -= 0.24 * aim
			_to(m.arm_l, Vector3(0.12, 0, -0.25), aim * 0.8)
		m.body.rotation.z += back * 0.35 * aim
	if reload >= 0.0:
		_reload_pose()
	if hand[0] != "":
		_hand_to(hand[0], hand[1])


## Main d'une arme qui pend, juste à côté du blouson (z).
const SIDE := 0.31
## Où pointe une arme portée (repère du corps) : canon vers le bas, outil vers le haut, batte sur l'épaule, fusil en travers.
const REST := {"gun": Vector3(0.86, -0.46, 0.2), "tool": Vector3(0.88, 0.42, 0.2), "shoulder": Vector3(-0.6, 0.55, 0.46), "two": Vector3(0.1, 0.56, -0.8)}


## Il baisse l'arme devant lui ; la main gauche va chercher de quoi la remplir, et la remet (voir lay).
func _reload_pose() -> void:
	var k := smoothstep(0.0, 0.12, reload) * (1.0 - smoothstep(0.85, 1.0, reload))
	reach(true, Vector3(0.27, 0.5, 0.13), k)
	m.head.rotation.z -= 0.24 * k
	m.head.rotation.y += 0.08 * k


func _talk(delta: float) -> void:
	if _say_t >= 0.0:
		_say_t += delta
		var k := sin(clampf(_say_t / DATA.TALK, 0.0, 1.0) * PI)
		k = sqrt(maxf(0.0, k))
		match _say_kind:
			0:
				# Paumes ouvertes.
				_to(m.arm_l, Vector3(0.42, 0, 0.55), k)
				_to(m.arm_r, Vector3(-0.42, 0, 0.55), k)
				_to(m.fore_l, Vector3(0, 0, 1.0), k)
				_to(m.fore_r, Vector3(0, 0, 1.0), k)
			1:
				# Une main qui souligne.
				_to(m.arm_r, Vector3(-0.2, 0, 0.75 + sin(_say_t * 18.0) * 0.12), k)
				_to(m.fore_r, Vector3(0, 0, 1.2), k)
			2:
				# Haussement d'épaules.
				_to(m.arm_l, Vector3(0.65, 0, 0.25), k)
				_to(m.arm_r, Vector3(-0.65, 0, 0.25), k)
				_to(m.fore_l, Vector3(0, 0, 1.4), k)
				_to(m.fore_r, Vector3(0, 0, 1.4), k)
				m.body.position.y += 0.012 * k
				m.head.rotation.x += 0.16 * k
			3:
				_to(m.arm_l, Vector3(0.15, 0, 0.7), k)
				_to(m.fore_l, Vector3(0, 0, 1.5), k)
		m.head.rotation.z += sin(_say_t * 10.0) * 0.07 * k
		if _say_t > DATA.TALK:
			_say_t = -1.0
	elif listening:
		# Il écoute : un petit hochement de tête de temps en temps.
		var beat := fposmod(m._time, 1.7)
		if beat < 0.5:
			m.head.rotation.z -= sin(beat / 0.5 * TAU) * 0.09
	if _bye >= 0.0:
		_bye += delta
		var k := smoothstep(0.0, 0.12, _bye) * (1.0 - smoothstep(DATA.BYE - 0.15, DATA.BYE, _bye))
		_to(m.arm_r, Vector3(-0.55, 0, 2.2), k)
		_to(m.fore_r, Vector3(sin(_bye * 20.0) * 0.4, 0, 0.5), k)
		if _bye > DATA.BYE:
			_bye = -1.0


## Le téléphone à l'oreille, l'autre main contre lui.
func _call(_delta: float) -> void:
	if _phone == null and PlantKit.has("phone_0"):
		_phone = Node3D.new()
		# Dans le prolongement de la main, l'écran contre l'oreille.
		var b := Basis(Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT)
		_phone.transform = Transform3D(b, CharacterModel.HAND + Vector3(0.0, -0.035, -0.02) - b * Vector3(0.055, -0.32, 0.0))
		m.fore_r.add_child(_phone)
		m._mesh(_phone, ["phone_0"], {"case": Color("#2f2a3a"), "screen": Color("#8fd6ff")}, {})
	var k := smoothstep(0.0, 1.0, calling)
	if _phone:
		_phone.visible = calling > 0.35
	reach(true, Vector3(0.05, 0.88, 0.385), k, Vector3(0.6, -1.0, 0.5))
	m.head.rotation.x += 0.12 * k
	_to(m.arm_l, Vector3(-0.1, 0, 0.35), k * 0.7)
	_to(m.fore_l, Vector3(0, 0, 1.3), k * 0.7)


## Le téléphone disparaît de sa main (rangé, ou tombé par terre : on dit d'où).
func hang_up() -> Vector3:
	calling = 0.0
	if _phone == null or not _phone.visible:
		return Vector3.INF
	var at := _phone.global_position
	_phone.queue_free()
	_phone = null
	return at


func _cuff_mesh() -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(-0.2, 0.43, 0)
	m.body.add_child(n)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#c9ced6")
	mat.metallic = 0.6
	mat.roughness = 0.3
	for s: float in [-1.0, 1.0]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.026
		ring.outer_radius = 0.04
		ring.rings = 14
		ring.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = ring
		mi.material_override = mat
		mi.position = Vector3(0, 0, s * 0.045)
		n.add_child(mi)
	return n


## Après le lissage : l'arme se tient droite dans la main, quelle que soit la pose du bras, et ne traverse jamais le corps.
func lay() -> void:
	if m._held == null or m.weapon == "fists" or m.swim > 0.01:
		return
	var id := m.weapon
	var gun := id in CharacterModel.GUNS and id != "pepper"
	var carry: String = DATA.CARRY.get(id, "one")
	var aim := smoothstep(0.0, 1.0, _aim)
	# Droit devant lui, même quand le buste tourne ou se penche.
	var ahead := m.body.transform.basis.orthonormalized().inverse() * Vector3.RIGHT.rotated(Vector3(0, 0, 1), deg_to_rad(_kick_deg) * _kick * 1.3)
	var b: Basis
	if gun:
		var low: Vector3 = REST.two if carry == "two" else REST.gun
		b = _aimed_basis(low.normalized().slerp(ahead, aim))
	else:
		b = _pointing(REST[carry] if carry == "shoulder" else REST.tool)
	if m.swing > 0.0 and not gun:
		# L'arme prolonge le geste ; elle rejoint sa place à la fin du retour.
		b = b.slerp(_pointing(_blade), clampf((_wind + _hit) * 1.4, 0.0, 1.0))
	elif m.roll > 0.0 or m.life and m.life.lying > 0.0 or m.pivot.rotation.z > 0.3:
		# En boule : loin sur le côté. À terre : le long de la tête, à bout de bras.
		var out := Vector3(0.05, 0.12, 1.0) if m.roll > 0.0 else Vector3(0.15, 1.0, 0.3) if gun else Vector3(0.1, 0.55, 0.85)
		b = _aimed_basis(out) if gun else _pointing(out)
	if reload >= 0.0 and gun:
		var k := smoothstep(0.0, 0.12, reload) * (1.0 - smoothstep(0.85, 1.0, reload))
		b = b.slerp(_aimed_basis(Vector3(0.8, 0.42, -0.42).normalized()) * Basis(Vector3(1, 0, 0), -0.4), k)
	var grip := _grip()
	if _from[1] > 0.0:
		# Elle quitte sa place telle qu'elle y était rangée.
		var there := _slots_place(_from[0], id).basis.orthonormalized()
		if _from[0] == "back":
			# Dressée le temps de passer à côté de l'épaule.
			var up := Vector3(0.1, 0.9, 0.5)
			b = b.slerp(_aimed_basis(up) if gun else _pointing(up), smoothstep(0.0, 0.5, _from[1])).slerp(there, smoothstep(0.5, 1.0, _from[1]))
		else:
			b = b.slerp(there, smoothstep(0.0, 1.0, _from[1]))
	if _clear == null:
		_clear = WeaponClear.new(m)
	var free := _clear.clear(id, grip, b.orthonormalized(), 0.24 if _from[1] > 0.0 else 0.15)
	if _clear.left_in > 0.02 and m.life and m.life.lying > 0.0:
		# Il tombe ou se relève : on prend le côté le plus dégagé.
		var limb := (m.arm_r.basis * m.fore_r.basis).orthonormalized()
		var best := _clear.left_in
		for way: Vector3 in [limb.x, -limb.y, limb.z, -limb.x, Vector3(0.2, 0.2, 1.0), Vector3(1.0, 0.3, 0.5)]:
			var other := _clear.clear(id, grip, _aimed_basis(way) if gun else _pointing(way), 0.15)
			if _clear.left_in < best:
				best = _clear.left_in
				free = other
	var arm_was := m.arm_r.scale
	if free.origin.distance_to(grip) > 0.002:
		reach(true, free.origin - _palm(), 1.0, _elbow_way())
		m.arm_r.scale = arm_was
	m._held.basis = ((m.arm_r.basis * m.fore_r.basis).orthonormalized().inverse() * free.basis).orthonormalized()
	_left_hand(id, carry, gun, aim)


## La paume n'est pas tout à fait au bout de l'avant-bras.
func _palm() -> Vector3:
	return (m.arm_r.basis * m.fore_r.basis).orthonormalized() * Vector3(CharacterModel.HAND.x, 0, 0)


## Où est la main droite (repère du corps).
func _grip() -> Vector3:
	return m.arm_r.transform * (m.fore_r.transform * CharacterModel.HAND)


## De quel côté est son coude en ce moment : on le garde quand la main se décale.
func _elbow_way() -> Vector3:
	var elbow := m.arm_r.transform * m.fore_r.position
	return elbow - (m.arm_r.position + _grip()) * 0.5


## La main gauche tient l'arme longue, ou apporte de quoi la recharger : elle suit l'arme, où qu'elle soit.
func _left_hand(id: String, carry: String, gun: bool, aim: float) -> void:
	if m.life and m.life.lying > 0.0 or m.roll > 0.0 or _grab_l > 0.0:
		return
	var held := m.arm_r.transform * (m.fore_r.transform * m._held.transform)
	var out := 1.0 - smoothstep(0.0, 0.5, float(_from[1]))
	if reload >= 0.0 and gun:
		var k := smoothstep(0.0, 0.12, reload) * (1.0 - smoothstep(0.85, 1.0, reload))
		var way := smoothstep(0.12, 0.38, reload) - smoothstep(0.45, 0.66, reload)
		var tap := sin(clampf((reload - 0.66) / 0.14, 0.0, 1.0) * PI) * 0.05
		var under := held * Vector3(0.1 if carry == "two" else 0.0, -0.14, 0)
		var belt := Vector3(0.1, CharacterModel.HIP.y + 0.06, -0.31)
		reach(false, under.lerp(belt, way) + Vector3(0, -tap, 0), k)
		if carry == "two":
			_hold_left(held * Vector3(FORE_END[id], -0.05, 0), 1.0 - k)
		return
	if carry == "two":
		_hold_left(held * Vector3(FORE_END[id] + (_slid if id == "shotgun" else 0.0), -0.05, 0), out)
	elif id == "bat" and m.swing > 0.0:
		# Les deux mains sur le manche.
		_hold_left(held * Vector3(0, -0.11, 0), clampf((_wind + _hit) * 1.4, 0.0, 1.0) * out)


## Où la main gauche tient une arme longue (le long du canon).
const FORE_END := {"smg": 0.17, "shotgun": 0.25, "sniper": 0.24}


## Bras courts : il s'étire un peu s'il le faut, la main ne lâche pas l'arme.
func _hold_left(at: Vector3, k: float) -> void:
	if k <= 0.0:
		return
	var far := (at - m.arm_l.position).length() / (CharacterModel.UPPER + CharacterModel.FORE - 0.01)
	if far > 1.0:
		m.arm_l.scale = Vector3.ONE * lerpf(1.0, minf(far, 1.45), k)
		_long_l = true
	reach(false, at, k, Vector3(-0.2, -1.0, -0.6))


## Batte, clé, lame : l'arme pend sous la main (-y) ; ici elle pointe vers `to`.
static func _pointing(to: Vector3) -> Basis:
	var y := -to.normalized()
	var x := y.cross(Vector3.UP).cross(y)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	return Basis(x, y, x.cross(y))


static func _aimed_basis(barrel: Vector3) -> Basis:
	barrel = barrel.normalized()
	var z := barrel.cross(Vector3.UP)
	z = z.normalized() if z.length() > 0.01 else Vector3(0, 0, 1)
	return Basis(barrel, z.cross(barrel).normalized(), z)
