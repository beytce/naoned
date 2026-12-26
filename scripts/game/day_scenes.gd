class_name DayScenes
extends RefCounted
## Les gestes du quotidien (étape 40, morceau 4) : sortir son téléphone, ouvrir son coffre-fort et son armoire, se
## coucher et se lever, se faire couper les cheveux, essayer une tenue. Affichage seulement : le joueur ne quitte pas sa
## place dans le jeu, seule sa figurine est posée ailleurs le temps de la scène ; achats, nuit et sauvegarde sont ceux
## d'avant. Le moindre bouton écourte la scène. Durées : data/gestures.gd.

const DATA := preload("res://data/gestures.gd")
const FLOOR := HeistView.FLOOR
## Hauteur de la couette, du fauteuil de barbier et d'un banc (ce que suppose la pose assise).
const BED_TOP := 0.66
const CHAIR_TOP := 0.6
const BENCH_TOP := 0.45
## Le fondu entre deux plans (par seconde).
const BLINK := 9.0

var g: Node
var p: Player
## Scène en cours ("" : aucune), son temps, ce qui vient après.
var scene := ""
var t := 0.0
var _then := Callable()
var _cut := false
## Lit : 0 debout où il était, 1 au bord, 2 assis, 3 couché ; et dans quel sens on va.
var _stage := 0.0
var _way := 0
var _bed := Rect2()
var _from := Vector2.ZERO
var _walk := 0.35
## Coiffeur : le fauteuil, sa clé, le coiffeur. Cabine : son milieu, vers où elle s'ouvre, sa clé.
var _spot := Vector2.ZERO
var _key := ""
var _shop := ""
var _barber: Npc
var _out := Vector2(0, 1)
var _next := 0.0
## Meuble ouvert à la main : "safe", "wardrobe" ou "".
var opened := ""
var _asked := ""
var _open := Callable()
## Quand le battant est grand ouvert.
var _shown := 0.0


func _init(game: Node) -> void:
	g = game
	p = game.player


func busy() -> bool:
	return scene != "" or _asked != ""


## Il est encore devant le meuble ouvert.
func at_furniture() -> String:
	return opened if opened != "" else _asked


# ————————————————————————— Téléphone —————————————————————————

## Il sort son téléphone, puis l'écran s'ouvre. Au volant, dans l'eau ou les bras pris : tout de suite.
func phone(open: Callable) -> void:
	var h := p.model.hands()
	if p.vehicle or not p.alive or p.stun_time > 0.0 or p.swimming or p.carrying != "" or p.jumping or p.carried or busy():
		open.call()
		return
	g.sound.play("phone_click", -14.0)
	h.begin("phone", Vector3.INF, open, 1.0)


# ————————————————————————— Coffre-fort et armoire —————————————————————————

## Il ouvre le meuble de ses mains, puis on voit ce qu'il y a dedans. Pousser le stick avant suffit pour renoncer.
func open_furniture(kind: String, open: Callable) -> void:
	if busy():
		return
	_asked = kind
	_open = open
	t = 0.0
	p.facing = (g.home.spot(kind) - p.pos2).angle()
	var id := String(g.home.def.id)
	if kind == "safe":
		g.sound.play("safe_wheel", -9.0)
		p.model.hands().begin("safe", _handle(kind), func() -> void: _swing(id, kind, true), 0.75)
	else:
		p.model.hands().begin("wardrobe", _handle(kind), func() -> void: _swing(id, kind, true), 0.05)


func _swing(id: String, kind: String, open: bool) -> void:
	if open and _asked != kind:
		return
	for key: String in (["safe"] if kind == "safe" else ["wardrobe_0", "wardrobe_1"]):
		g._decor.rooms.swing(id, key, open)
	g.sound.play("cupboard" if kind == "wardrobe" else "vault_open", -11.0 if kind == "wardrobe" else -22.0, 0.05)
	opened = kind if open else ""
	_shown = t + float(DATA.SAFE_DOOR[0]) + float(DATA.SAFE_DOOR[1])


func _handle(kind: String) -> Vector3:
	var f: Vector2 = g.home.spot(kind)
	return Vector3(f.x, g.world.base_at(g.home.it.door_outside) + FLOOR + (0.75 if kind == "safe" else 1.05), f.y + 0.32)


## Le menu se ferme : il referme.
func close_furniture() -> void:
	if opened == "":
		return
	var kind := opened
	var id := String(g.home.def.id)
	p.model.hands().begin(kind, _handle(kind), func() -> void: _swing(id, kind, false), 0.0, [0.05, 0.3, 0.2])


## Où il se tient pour qu'on voie le battant tourner sans le prendre dans la figure (à l'écran seulement).
func stand_for(kind: String) -> Vector2:
	var f: Vector2 = g.home.spot(kind)
	return f + (Vector2(0.52, 0.86) if kind == "safe" else Vector2(0.78, 1.02))


# ————————————————————————— Le lit —————————————————————————

func to_bed(night: Callable, bed := Rect2()) -> void:
	if busy():
		return
	_bed = bed
	for f: Dictionary in (g.home.def.furniture if bed == Rect2() else []):
		if f.kind == "bed":
			_bed = Rect2(f.x, f.y, f.w, f.h)
	scene = "bed"
	_stage = 0.0
	_way = 1
	# (De là où on le voit : devant l'armoire ou le coffre, il est dessiné un pas à côté.)
	_from = p.pos2 + g.hands.stand
	_walk = maxf(DATA.BED.walk, _edge().distance_to(_from) / 4.2)
	_then = night
	_next = 0.0


## Le matin (ou le soir) : il s'assoit, se lève, s'étire.
func wake() -> void:
	if scene != "bed":
		return
	_stage = 3.0
	_way = -1
	_from = p.pos2


func _edge() -> Vector2:
	return Vector2(_bed.end.x + 0.34, _bed.end.y - 0.62)


func _bed_step(delta: float) -> void:
	if _way == 0:
		return
	var b: Dictionary = DATA.BED
	var spans: Array = [_walk, b.sit, b.lie] if _way > 0 else [_walk, b.up, b.wake]
	var k := clampi(int(_stage) if _way > 0 else ceili(_stage) - 1, 0, 2)
	var fast := 3.0 if _way < 0 and _pressed() else 1.0
	var before := _stage
	_stage += _way * delta / float(spans[k]) * fast
	if before < 2.0 and _stage >= 2.0:
		g.sound.play("blanket", -12.0, 0.05)
	if before > 2.35 and _stage <= 2.35:
		g.sound.play("blanket", -14.0, 0.05)
	if _way > 0 and _stage >= 3.0:
		_stage = 3.0
		_way = 0
		var f := _then
		_then = Callable()
		if f.is_valid():
			f.call()
	elif _way < 0 and _stage <= 1.0:
		# Debout au bord du lit : il s'étire en regagnant sa place, et l'on a déjà la main.
		if before > 1.0 and not _pressed():
			p.model.hands().begin("stretch")
		if _stage <= 0.0:
			_finish()


## Le sol sous ses pieds, là où il se tient dans le jeu : le même que celui des meubles de la pièce.
func _floor() -> float:
	return g.world.feet_at(p.pos2) + 0.05


## Où est la figurine et comment elle est tournée, selon le moment.
func _in_bed() -> void:
	var goes := (_edge() - _from).angle() if _way > 0 else (_from - _edge()).angle()
	bed_pose(p.model, _bed, _edge(), _from, _stage, _floor(), goes)


## Du bord du lit (s = 0 : debout, à from) jusqu'à couché (3). goes : cap pendant qu'il marche vers le lit.
static func bed_pose(m: CharacterModel, _bed: Rect2, edge: Vector2, _from: Vector2, s: float, floor_y: float, goes: float) -> void:
	var size := m.scale.x
	var seat := Vector2(_bed.end.x - 0.12, edge.y)
	# Couché : les pieds vers le bas du lit, la tête sur l'oreiller.
	# (Le sommet du crâne s'arrête devant la tête de lit.)
	var feet := Vector2(_bed.get_center().x + 0.12, minf(_bed.position.y + 0.34 + CharacterModel.HEAD_TOP * size, _bed.end.y - 0.02))
	var at := _from
	var y := floor_y
	var turn := goes
	m.sit = 0.0
	if s < 1.0:
		var u := smoothstep(0.0, 1.0, s)
		var round_it := Vector2(edge.x + 0.1, maxf(_from.y, edge.y))
		at = _from.lerp(round_it, u).lerp(round_it.lerp(edge, u), u)
		turn = lerp_angle(goes, 0.0, smoothstep(0.6, 1.0, s))
		m.global_transform = Transform3D(Basis(Vector3.UP, -turn).scaled_local(Vector3.ONE * size), Vector3(at.x, y, at.y))
		return
	var sat := smoothstep(0.0, 1.0, clampf(s - 1.0, 0.0, 1.0))
	var lie := clampf(s - 2.0, 0.0, 1.0)
	m.sit = sat * (1.0 - smoothstep(0.25, 0.9, lie))
	at = edge.lerp(seat, sat)
	y = floor_y + (BED_TOP - BENCH_TOP) * sat
	# Il pivote sur le matelas, puis s'allonge en arrière.
	var swivel := smoothstep(0.0, 0.6, lie) * PI / 2.0
	var back := smoothstep(0.25, 1.0, lie) * PI / 2.0
	var b := Basis(Vector3.UP, -swivel) * Basis(Vector3.BACK, back)
	var hips := Vector3(0, 0.36 * size, 0)
	# Ses hanches vont du bord au milieu du lit ; le reste du corps suit.
	var sitting := Vector3(at.x, y, at.y) + hips
	var lying := Vector3(feet.x, floor_y + BED_TOP + 0.2 * size, feet.y - 0.36 * size)
	var u2 := smoothstep(0.0, 1.0, lie)
	var middle := sitting.lerp(lying, u2) + Vector3(0, 0.12 * sin(u2 * PI), 0)
	m.global_transform = Transform3D(b.scaled_local(Vector3.ONE * size), middle - b * hips)


# ————————————————————————— Coiffeur et cabine —————————————————————————

## Une scène courte entre deux fondus. Rend faux si ce n'est pas le moment (recherché, meuble absent).
func after_shopping(shop: String, keeper: Npc, then: Callable) -> bool:
	if busy() or p.vehicle or not p.alive or g.police.stars > 0 or not is_instance_valid(keeper):
		return false
	var def: Dictionary = {}
	for it: Dictionary in g.world.interiors:
		if String(it.def.id) == String(keeper.get_meta("interior", "")):
			def = it.def
	if def.is_empty():
		return false
	var best := INF
	var chairs := 0
	for f: Dictionary in def.furniture:
		var r := Rect2(f.x, f.y, f.w, f.h)
		if shop == "salon" and f.kind == "barber_chair":
			var d := r.get_center().distance_to(p.pos2)
			if d < best:
				best = d
				_spot = r.get_center()
				_key = "chair_%d" % chairs
			chairs += 1
		elif shop == "clothes" and f.kind == "fitting":
			# La cabine la plus au sud : rien devant elle pour la cacher.
			var n := maxi(1, roundi(maxf(r.size.x, r.size.y)))
			var middle := Rect2(def.x, def.y, def.w, def.h).get_center()
			_out = Vector2(signf(middle.x - r.get_center().x), 0) if r.size.y > r.size.x else Vector2(0, signf(middle.y - r.get_center().y))
			var ry := atan2(_out.x, _out.y)
			var along := Vector2(cos(ry), -sin(ry))
			var k := n - 1 if along.y >= 0.0 else 0
			_spot = r.get_center() + along * maxf(r.size.x, r.size.y) * ((k + 0.5) / n - 0.5)
			_key = "curtain_%d" % k
			best = 0.0
	if best == INF:
		return false
	scene = {"salon": "hair", "clothes": "cabin"}[shop]
	_shop = String(def.id)
	_barber = keeper
	_then = then
	_cut = false
	t = -1.0 / BLINK
	_next = 0.1
	g.hud.blackout(true, BLINK)
	return true


func _length() -> float:
	return DATA.HAIRCUT if scene == "hair" else DATA.FITTING


func _show_step(delta: float) -> void:
	var was := t
	t += delta
	if was < 0.0 and t >= 0.0:
		g.hud.blackout(false, BLINK * 0.6)
		g.camera.snap(eye())
		if scene == "cabin":
			g._decor.rooms.swing(_shop, _key, true)
			g.sound.play("curtain", -10.0, 0.05)
	if scene == "cabin" and was < 0.62 and t >= 0.62:
		p.model.hands().begin("admire")
	if scene == "hair" and t >= 0.0 and t < 1.45:
		_next -= delta
		if _next <= 0.0:
			_next = randf_range(0.16, 0.26)
			g.sound.play("scissors", -13.0, 0.1)
			g.effects.lock(_head + Vector3(randf_range(-0.2, 0.2), 0.25, randf_range(-0.1, 0.25)), Color(String(p.look.get("hair", "#4a3326"))),
				_floor())
	if scene == "hair" and was < 1.5 and t >= 1.5:
		p.model.vital().feel("happy")
	var over := _length()
	if t >= 0.05 and not _cut and (_pressed() or t >= over):
		_cut = true
		t = maxf(t, over)
		g.hud.blackout(true, BLINK)
	if _cut and t >= over + 1.0 / BLINK:
		if scene == "cabin":
			g._decor.rooms.swing(_shop, _key, false)
		g._decor.rooms.turn(_shop, _key, 0.0)
		g.hud.blackout(false, BLINK * 0.6)
		_finish()
		g.camera.snap(p.pos2)


var _head := Vector3.ZERO


## Dans le fauteuil : on lui coupe les cheveux de dos, puis le fauteuil tourne et l'on voit le résultat.
func _in_chair() -> void:
	var m := p.model
	var size := m.scale.x
	var u := maxf(t, 0.0)
	var face := lerpf(deg_to_rad(-112.0), deg_to_rad(68.0), smoothstep(1.35, 1.8, u))
	g._decor.rooms.turn(_shop, _key, -(face + PI / 2.0))
	var y: float = _floor() + CHAIR_TOP - BENCH_TOP
	m.sit = 1.0
	var fwd := Vector2.from_angle(face)
	m.global_transform = Transform3D(Basis(Vector3.UP, -face).scaled_local(Vector3.ONE * size), Vector3(_spot.x + fwd.x * 0.04, y, _spot.y + fwd.y * 0.04))
	m.hands().work = "seated"
	_head = m.head.global_position


## Le coiffeur, debout derrière lui, ciseaux en main ; il recule d'un pas quand le fauteuil tourne.
func _behind_chair() -> void:
	if not is_instance_valid(_barber):
		return
	var u := maxf(t, 0.0)
	var aside := Vector2(1.04, 0.14).lerp(Vector2(1.2, -0.18), smoothstep(1.3, 1.6, u))
	aside = aside.rotated(-0.5 * smoothstep(0.55, 0.85, u) * (1.0 - smoothstep(1.3, 1.6, u)))
	var at := _spot + aside
	var m := _barber.model
	m.position = Vector3(at.x - _barber.position.x, _floor(), at.y - _barber.position.z)
	m.rotation.y = -(_spot - at).angle()
	var h := m.hands()
	h.work = "haircut" if u < 1.4 else ""
	h.work_at = p.model.head.global_position + Vector3(0, 0.22, 0)


func _in_cabin() -> void:
	var m := p.model
	var size := m.scale.x
	var u := maxf(t, 0.0)
	var step := smoothstep(0.28, 0.66, u)
	var at := _spot + _out * lerpf(-0.04, 1.42, step) + Vector2(0.0, 0.4 * smoothstep(0.6, 1.0, step))
	m.hands().work = "button" if u < 0.4 else ""
	# Il sort de face, puis se tourne vers la salle pour qu'on le voie.
	var face := lerp_angle(_out.angle(), PI / 2.0 + 0.35 * signf(_out.x), smoothstep(0.55, 0.85, u))
	m.global_transform = Transform3D(Basis(Vector3.UP, -face).scaled_local(Vector3.ONE * size),
		Vector3(at.x, _floor(), at.y))


## Ce que regarde la caméra pendant la scène : lui, là où on le voit ; INF le reste du temps.
func eye() -> Vector2:
	match scene:
		"hair", "cabin": return _spot + _out * 0.4 if scene == "cabin" and t >= 0.0 else (_spot if t >= 0.0 else Vector2.INF)
		"bed": return _from.lerp(_bed.get_center() + Vector2(0.4, 0.0), smoothstep(0.0, 2.6, _stage))
	return Vector2.INF


# ————————————————————————— L'échelle des grues —————————————————————————

## Hauteur montée avant le fondu (m), et sa durée.
const RUNGS := 1.5
const CLIMB := 0.45


func _foot_of(cab: Dictionary) -> Vector2:
	var best := Vector2.INF
	for x: float in ([-3.2, 3.2] if cab.jib else [-7.5, 7.5]):
		for y: float in ([3.7] if cab.jib else [-5.42, 6.58]):
			var q: Vector2 = cab.crane.pos + Vector2(x, y)
			if q.distance_to(p.pos2) < best.distance_to(p.pos2):
				best = q
	return best + Vector2(0, 0.42)


func up_ladder(cab: Dictionary, then: Callable) -> void:
	if busy():
		return
	_start_ladder(cab, 1)
	_then = then


func down_ladder(cab: Dictionary) -> void:
	if busy() or not p.alive or p.stun_time > 0.0 or cab.is_empty():
		return
	_start_ladder(cab, -1)
	t = _walk + CLIMB
	g.hud.blackout(false, BLINK * 0.6)


func _start_ladder(cab: Dictionary, way: int) -> void:
	scene = "ladder"
	_way = way
	_from = p.pos2
	_spot = _foot_of(cab)
	_walk = clampf(_spot.distance_to(p.pos2) / 6.0, 0.1, 0.5)
	t = 0.0
	_cut = false
	_next = 0.0


func _ladder_step(delta: float) -> void:
	var whole := _walk + CLIMB
	t += _way * delta
	if t > _walk:
		_next -= delta
		if _next <= 0.0:
			_next = 0.16
			g.sound.play("ladder", -16.0, 0.1)
		if p.model.hands().what != "ladder":
			p.model.hands().begin("ladder", Vector3.INF, Callable(), 0.0, [0.05, CLIMB, 0.1])
	if _way > 0 and t >= whole - 1.0 / BLINK and not _cut:
		_cut = true
		g.hud.blackout(true, BLINK)
	if _way > 0 and t >= whole:
		g.hud.blackout(false, BLINK * 0.6)
		_finish()
	elif _way < 0 and t <= 0.0:
		_finish()


func _on_ladder() -> void:
	var m := p.model
	var size := m.scale.x
	var up := maxf(0.0, t - _walk) / CLIMB
	var u := smoothstep(0.0, 1.0, clampf(t / _walk, 0.0, 1.0))
	var at := _from.lerp(_spot, u)
	var goes := (_spot - _from).angle() if _way > 0 else (_from - _spot).angle()
	var face := lerp_angle(goes, -PI / 2.0, smoothstep(0.6, 1.0, clampf(t / _walk, 0.0, 1.0)))
	m.global_transform = Transform3D(Basis(Vector3.UP, -face).scaled_local(Vector3.ONE * size), Vector3(at.x, g._floor_y + up * RUNGS, at.y))


# ————————————————————————— Commun —————————————————————————

func _pressed() -> bool:
	return Controls.move().length() > 0.5 or Controls.just("roll") or Controls.just("jump")


## Avant l'animation des figurines : le temps passe ; renvoie l'allure du pas à montrer.
func update(delta: float) -> float:
	if _asked != "":
		t += delta
		if p.stun_time > 0.0 or not p.alive or Controls.move().length() > 0.5:
			# Il renonce.
			_asked = ""
			close_furniture()
		elif opened != "" and t >= _shown or t > 1.0:
			_asked = ""
			_open.call()
	if scene == "":
		return 0.0
	if not p.alive or p.stun_time > 0.0 or p.vehicle:
		_abort()
		return 0.0
	p.acting = true
	p.vel2 = Vector2.ZERO
	if scene == "bed":
		_bed_step(delta)
	elif scene == "ladder":
		_ladder_step(delta)
	else:
		_show_step(delta)
	match scene:
		"bed": return _edge().distance_to(_from) / _walk if _stage < 1.0 else 0.0
		"cabin": return 3.0 if t > 0.28 and t < 0.6 else 0.0
		"ladder": return _spot.distance_to(_from) / _walk if t < _walk else 0.0
	return 0.0


## Après l'animation : la figurine est posée à sa place dans la scène.
func place() -> void:
	match scene:
		"bed":
			p.model.hands().work = "asleep" if _stage > 2.4 else ("seated" if _stage > 1.5 else "")
			if _stage > 2.5:
				p.model.vital().feel("asleep")
			_in_bed()
		"ladder":
			_on_ladder()
		"hair":
			if t >= 0.0:
				_in_chair()
		"cabin":
			if t >= 0.0:
				_in_cabin()


## Après la foule : le coiffeur vient derrière le fauteuil.
func place_others() -> void:
	if scene == "hair" and t >= 0.0:
		_behind_chair()


func _abort() -> void:
	g.hud.blackout(false, BLINK)
	if scene == "cabin":
		g._decor.rooms.swing(_shop, _key, false)
	if scene == "hair":
		g._decor.rooms.turn(_shop, _key, 0.0)
	_then = Callable()
	_finish()


func _finish() -> void:
	scene = ""
	_way = 0
	p.acting = false
	var m := p.model
	m.sit = 0.0
	m.rotation = Vector3(0, -p.glide.yaw, 0)
	m.hands().work = ""
	if is_instance_valid(_barber) and _barber.model.tasks:
		_barber.model.tasks.work = ""
	_barber = null
	var f := _then
	_then = Callable()
	if f.is_valid():
		f.call()
