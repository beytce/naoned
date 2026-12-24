class_name Ragdoll
extends RefCounted
## Un corps qui tombe pour de vrai (retour du porteur : « une physique un peu aléatoire, comme dans GTA »). Treize points
## reliés (bassin, épaules, tête, coudes, mains, genoux, pieds) : ils prennent le choc là où il arrive, pèsent, se plient
## dans le bon sens, touchent le sol, les murs, les bancs et les voitures. Rien n'est animé à l'avance : la hauteur du
## coup, le côté, le temps que tiennent les jambes et le réflexe des bras changent à chaque fois. Le corps du jeu (Npc,
## Player) suit son bassin ; les durées (assommé, relevé) restent celles du jeu. Réglages : data/falls.gd.

const DATA := preload("res://data/falls.gd")

enum { HIP_L, HIP_R, SHO_L, SHO_R, HEAD, ELB_L, ELB_R, WRI_L, WRI_R, KNE_L, KNE_R, FOO_L, FOO_R }
const COUNT := 13
## Masse de chaque point.
const MASS := [3.0, 3.0, 2.6, 2.6, 2.0, 0.6, 0.6, 0.4, 0.4, 1.3, 1.3, 0.8, 0.8]
## Épaisseur du corps autour de chaque point (unités de figurine).
const THICK := [0.185, 0.185, 0.17, 0.17, 0.39, 0.06, 0.06, 0.06, 0.06, 0.075, 0.075, 0.05, 0.05]
## Os : [de, à].
const BONES := [[0, 1], [2, 3], [0, 2], [1, 3], [0, 3], [1, 2], [4, 2], [4, 3], [2, 5], [5, 7], [3, 6], [6, 8], [0, 9], [9, 11], [1, 10], [10, 12]]

## Où tout cela se passe (réglé par le jeu) ; sans carte, un sol plat à la hauteur du départ.
static var world: ZoneWorld
static var cars: Array = []

## Positions (monde, m), au tour d'avant, et vitesses.
var p := PackedVector3Array()
var was := PackedVector3Array()
var v := PackedVector3Array()
## Il bouge encore ; sinon il est posé, et suit le corps du jeu.
var awake := true
var age := 0.0
## Pont d'un navire, d'un train : sol à hauteur fixe (NAN : le relief).
var level := NAN
## Rien ne le retient plus (mort) : ni réflexe des bras, ni jambes qui tiennent.
var limp := false

## Se relever : 0 au sol … 1 debout, sur le ventre ou sur le dos, dans quel sens.
var rise := 0.0
var rising := false
var prone := false
var heading := 0.0

var _size := 1.0
var _len := PackedFloat32Array()
var _r := PackedFloat32Array()
var _w := PackedFloat32Array()
var _floor := PackedFloat32Array()
var _base := 0.0
var _tick := 0
var _still := 0.0
var _hold := [0.0, 0.0]
var _way := Vector3.ZERO
var _how := {}
var _reach := [0.0, 0.0]
var _guard := 0.0
var _knee := 0
var _walls := []
var _near := []
var _down := 0.0
var _toe := [0.0, 0.0]
var _leg := 0.0
var _arm := 0.0
var _neck := 0.0
var _rose := 0.0
## Le choc avec le sol, une fois par chute (son, poussière) : vitesse en m/s, 0 : pas encore, ou déjà lu.
var thud := 0.0
var _thudded := false


## pose : les treize points de la figurine en ce moment (monde) ; rest : les mêmes debout, en unités ; size : m par unité.
func _init(pose: PackedVector3Array, rest: PackedVector3Array, size: float, ground: float) -> void:
	p = pose.duplicate()
	was = pose.duplicate()
	v.resize(COUNT)
	_size = size
	_base = ground
	for b: Array in BONES:
		_len.append(rest[b[0]].distance_to(rest[b[1]]) * size)
	_leg = (rest[HIP_L].distance_to(rest[KNE_L]) + rest[KNE_L].distance_to(rest[FOO_L])) * size
	_arm = (rest[SHO_L].distance_to(rest[ELB_L]) + rest[ELB_L].distance_to(rest[WRI_L])) * size
	_neck = rest[HEAD].distance_to((rest[HIP_L] + rest[HIP_R]) * 0.5) * size
	for i in COUNT:
		_r.append(THICK[i] * size)
		_w.append(1.0 / MASS[i])
		_floor.append(ground)
	_look_down(true)


## Un choc. push : vitesse donnée au corps (m/s, monde) ; how : d'où il vient (data/falls.gd) ; carry : vitesse qu'il
## avait déjà.
func strike(push: Vector3, how: String, carry := Vector3.ZERO) -> void:
	_how = DATA.HOW.get(how, DATA.HOW.fist)
	awake = true
	rising = false
	rise = 0.0
	age = 0.0
	_still = 0.0
	_thudded = false
	var speed := Vector2(push.x, push.z).length()
	_way = Vector3(push.x, 0, push.z).normalized() if speed > 0.05 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
	var side := _way.cross(Vector3.UP)
	var mid := (p[HIP_L] + p[HIP_R] + p[SHO_L] + p[SHO_R]) * 0.25
	# À quel point le choc est de travers : c'est ce qui fait tourner le corps, jamais pareil deux fois.
	var off := randf_range(-1.0, 1.0)
	off = signf(off) * lerpf(0.25, 1.0, absf(off))
	var spin := Vector3.UP * off * float(_how.spin) * randf_range(0.6, 1.2) + _way * randf_range(-0.6, 0.6) * float(_how.spin) * 0.6
	var strong := randf_range(0.88, 1.14)
	# Le corps entier reçoit l'élan voulu ; la tête, le ventre ou les pieds en prennent plus ou moins que leur part.
	var share := []
	var sum := 0.0
	var mass := 0.0
	for i in COUNT:
		var h := clampf((p[i].y - _base) / (1.25 * _size), 0.0, 1.0)
		share.append(lerpf(_how.low, _how.mid, h * 2.0) if h < 0.5 else lerpf(_how.mid, _how.high, h * 2.0 - 1.0))
		sum += share[i] * MASS[i]
		mass += MASS[i]
	for i in COUNT:
		var k: float = share[i] * mass / sum
		var out := (p[i] - mid).dot(side) / (0.3 * _size)
		v[i] = v[i] * 0.4 + carry + Vector3(push.x, 0, push.z) * k * strong * (1.0 + 0.3 * off * out) + Vector3(0, push.y, 0) \
			+ spin.cross(p[i] - mid) + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * float(_how.loose)
	# Les jambes tiennent un instant, pas autant l'une que l'autre : il se plie, bascule d'un bloc ou vrille.
	var hold: Array = _how.hold
	_hold = [randf_range(hold[0], hold[1]), randf_range(hold[0], hold[1])]
	if randf() < 0.35:
		_hold[randi() % 2] = 0.0
	if limp:
		_hold = [_hold[0] * 0.5, _hold[1] * 0.5]
	# Le réflexe : les mains vont chercher le sol, l'une plus vite que l'autre ; puis l'une tient ce qui fait mal.
	_reach = [randf_range(0.4, 1.0), randf_range(0.4, 1.0)]
	_guard = randf()
	_knee = randi() % 3


## Milieu du bassin, et là où il est au sol.
func pelvis() -> Vector3:
	return (p[HIP_L] + p[HIP_R]) * 0.5


## Le sol sous lui, en plan : hauteur = x + y * X + z * Z (monde).
func ground_plane() -> Vector3:
	var c := pelvis()
	var tilt := Vector2.ZERO
	if world and is_nan(level):
		tilt = world.terrain.slope(Vector2(c.x, c.z))
	return Vector3(_base - tilt.x * c.x - tilt.y * c.z, tilt.x, tilt.y)


## Vitesse à donner au corps du jeu pour qu'il suive (il garde ses propres murs) ; à appeler à chaque tour.
func lead(at: Vector2, delta: float) -> Vector2:
	if rising:
		# Debout, ses pieds sont là où ils étaient posés : le corps avance de ce qu'il faut au-dessus d'eux.
		var s := smoothstep(0.0, 1.0, rise)
		var go := (s - _rose) * shift()
		_rose = s
		return Vector2.from_angle(heading) * go / maxf(delta, 0.001)
	if not awake:
		return Vector2.ZERO
	var c := pelvis()
	var gap := Vector2(c.x, c.z) - at
	if gap.length() > 1.6:
		# On l'a posé ailleurs : il y va d'un bloc.
		for i in COUNT:
			p[i] -= Vector3(gap.x, 0, gap.y)
			was[i] -= Vector3(gap.x, 0, gap.y)
		return Vector2.ZERO
	return gap / maxf(delta, 0.001)


## Du bassin couché aux pieds une fois debout (m).
func shift() -> float:
	return (DATA.RISE_BACK if not prone else DATA.RISE_FRONT) * _size


## Il se relève : de quel côté il est couché décide comment. Renvoie son nouveau cap.
func get_up() -> float:
	var up := (p[SHO_L] + p[SHO_R]) * 0.5 - pelvis()
	var front := up.normalized().cross((p[HIP_R] - p[HIP_L]).normalized())
	prone = front.y < 0.0
	var along := Vector2(up.x, up.z) * (1.0 if prone else -1.0)
	heading = along.angle()
	awake = false
	rising = true
	rise = 0.0
	_rose = 0.0
	return heading


# ————————————————————————— Un tour —————————————————————————

func step(delta: float) -> void:
	was = p.duplicate()
	if not awake:
		return
	var dt := minf(delta, 0.034)
	age += dt
	_tick += 1
	_look_down(false)
	var before := p.duplicate()
	var drop := DATA.GRAVITY * dt
	for i in COUNT:
		v[i].y -= drop
	_reflex(dt)
	for i in COUNT:
		p[i] += v[i] * dt
	for k in DATA.ROUNDS:
		_solve()
		_joints()
		if k == 0 or k == DATA.ROUNDS - 1:
			_things()
		for i in COUNT:
			var low := _floor[i] + _r[i] + (float(_toe[i - FOO_L]) if i >= FOO_L else 0.0)
			if p[i].y < low:
				p[i].y = low
	# Vitesses, frottement, rebond.
	var fast := 0.0
	var touching := 0
	for i in COUNT:
		var old := v[i]
		var now := (p[i] - before[i]) / dt
		if p[i].y < _floor[i] + _r[i] + (float(_toe[i - FOO_L]) if i >= FOO_L else 0.0) + 0.006:
			touching += 1
			var hit := -old.y
			if hit > 2.2:
				now.y = maxf(now.y, hit * DATA.BOUNCE)
				if i < 5:
					if not _thudded:
						thud = hit
						_thudded = true
			var grip: float = DATA.GRIP_FEET if i >= FOO_L and age < float(_hold[i - FOO_L]) else DATA.GRIP
			var flat := Vector2(now.x, now.z)
			flat *= maxf(0.0, 1.0 - grip * dt / maxf(flat.length(), 0.02))
			now.x = flat.x
			now.z = flat.y
		v[i] = now.limit_length(15.0) * (1.0 - DATA.DRAG * dt * (1.0 if touching < 3 else 3.0))
		fast = maxf(fast, v[i].length())
	_down = _down + dt if touching >= 4 else 0.0
	var tired := maxf(0.0, age - 1.3) * 6.0 if touching > 0 else 0.0
	if _down > 0.25 or tired > 0.0:
		# Étalé, ou coincé contre quelque chose : le reste d'agitation s'éteint.
		for i in COUNT:
			v[i] *= 1.0 - minf(0.5, (DATA.CALM + tired) * dt)
	_still = _still + dt if fast < 0.25 or _down > DATA.LONGEST else 0.0
	if _still > 0.08 and _down > 0.25 and age > 0.5 or age > 2.0 and touching >= 2 and fast < 1.5 or age > 3.0 and touching > 0 or age > 5.0:
		awake = false
		was = p.duplicate()


func _solve() -> void:
	for k in BONES.size():
		var a: int = BONES[k][0]
		var b: int = BONES[k][1]
		var d := p[b] - p[a]
		var l := maxf(d.length(), 0.0001)
		var fix := d * ((l - _len[k]) / (l * (_w[a] + _w[b])))
		p[a] += fix * _w[a]
		p[b] -= fix * _w[b]


## Écart entre deux points, au moins ou au plus.
func _apart(a: int, b: int, least: float, most := INF, stiff := 1.0) -> void:
	var d := p[b] - p[a]
	var l := maxf(d.length(), 0.0001)
	var want := clampf(l, least, most)
	if want == l:
		return
	var fix := d * ((l - want) * stiff / (l * (_w[a] + _w[b])))
	p[a] += fix * _w[a]
	p[b] -= fix * _w[b]


## Ce que le corps ne peut pas faire : la nuque qui se casse, un genou à l'envers, un bras dans le ventre.
func _joints() -> void:
	var hips := (p[HIP_L] + p[HIP_R]) * 0.5
	var chest := (p[SHO_L] + p[SHO_R]) * 0.5
	var up := (chest - hips).normalized()
	var right := (p[HIP_R] - p[HIP_L] + p[SHO_R] - p[SHO_L])
	right = (right - up * right.dot(up)).normalized()
	var front := up.cross(right)
	# La tête : un peu de jeu autour du cou, en ressort.
	var top := chest + up * (_neck - (chest - hips).length())
	var lean := p[HEAD] - top
	var free := DATA.NECK * _size
	if lean.length() > free:
		var fix := lean * (1.0 - free / lean.length())
		p[HEAD] -= fix * 0.7
		p[SHO_L] += fix * 0.27
		p[SHO_R] += fix * 0.27
	p[HEAD] -= lean * 0.06
	p[SHO_L] += lean * 0.023
	p[SHO_R] += lean * 0.023
	var given := Vector3.ZERO
	for s in 2:
		var hip := HIP_L + s
		var knee := KNE_L + s
		var foot := FOO_L + s
		var out := -1.0 if s == 0 else 1.0
		# Jambe qui tient encore, ou qui se plie jusqu'à un certain point.
		_apart(hip, foot, _leg * (0.985 if age < float(_hold[s]) else 0.42))
		var line := (p[foot] - p[hip])
		var along := line.normalized()
		var bent := p[knee] - p[hip] - along * (p[knee] - p[hip]).dot(along)
		var ahead := front - along * front.dot(along)
		if ahead.length() < 0.3:
			# Jambe droit devant : le genou plie vers le haut du corps.
			ahead = up
		ahead = ahead.normalized()
		# Genou plié vers le sol : la pointe du pied aussi, elle demande sa place.
		var tip := bent.length() / _size
		_toe[s] = 0.15 * _size * maxf(0.0, -bent.y / maxf(bent.length(), 0.001)) * smoothstep(0.04, 0.1, tip)
		var wrong := -bent.dot(ahead)
		if wrong > 0.0:
			p[knee] += ahead * wrong * 0.7
			p[foot] -= ahead * wrong * 0.3
			given += ahead * wrong * (0.7 * MASS[KNE_L] - 0.3 * MASS[FOO_L])
		# La cuisse : pas loin derrière, pas à travers l'autre, pas en grand écart.
		var thigh := p[knee] - p[hip]
		var back := -thigh.dot(front) - _len[12] * 0.35
		if back > 0.0:
			p[knee] += front * back * 0.6
			p[foot] += front * back * 0.2
			given += front * back * (0.6 * MASS[KNE_L] + 0.2 * MASS[FOO_L])
		var wide := thigh.dot(right) * out
		if wide < -0.03 * _size:
			var fix := right * out * (-0.03 * _size - wide) * 0.7
			p[knee] += fix
			given += fix * MASS[KNE_L]
		elif wide > _len[12] * 0.62:
			var fix := right * out * (wide - _len[12] * 0.62) * 0.6
			p[knee] -= fix
			given -= fix * MASS[KNE_L]
		_apart(SHO_L + s, knee, 0.3 * _size)
		_apart(HEAD, knee, 0.46 * _size)
		_apart(HEAD, foot, 0.44 * _size)
		# Le bras : ni dans le buste, ni dans la tête.
		var elbow := ELB_L + s
		var hand := WRI_L + s
		_apart(SHO_L + s, hand, _arm * 0.42)
		for q: int in [elbow, hand]:
			var t := clampf((p[q] - hips).dot(up) / maxf((chest - hips).length(), 0.01), -0.35, 1.0)
			var core := hips + up * t * (chest - hips).length()
			var side := p[q] - core
			var r := DATA.CHEST * _size
			if side.length() < r:
				var to := core + (side.normalized() if side.length() > 0.001 else right * out) * r
				given += (to - p[q]) * MASS[q]
				p[q] = to
			_apart(HEAD, q, 0.43 * _size)
	# Ce qu'un membre a reçu, le buste le rend : rien n'avance tout seul.
	given /= MASS[0] + MASS[1] + MASS[2] + MASS[3]
	for i in 4:
		p[i] -= given
	_apart(KNE_L, KNE_R, 0.14 * _size)
	_apart(FOO_L, FOO_R, 0.11 * _size)


## Tant qu'il est conscient : les mains partent vers le sol qui arrive, puis se replient ; un genou remonte.
func _reflex(dt: float) -> void:
	if limp:
		return
	var hips := (p[HIP_L] + p[HIP_R]) * 0.5
	var chest := (p[SHO_L] + p[SHO_R]) * 0.5
	var stiff := float(_how.get("stiff", 0.0))
	if stiff > 0.0 and age < stiff:
		# Taser : raide des pieds à la tête, il tremble.
		for i in COUNT:
			v[i] += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 60.0 * dt
		return
	if _down < 0.05 and age < 0.9:
		var way := _way
		var moving := (v[HEAD] - v[FOO_L]) * Vector3(1, 0, 1)
		if moving.length() > 0.6:
			way = moving.normalized()
		var right := (p[SHO_R] - p[SHO_L]).normalized()
		for s in 2:
			var to := chest + way * 0.3 * _size + Vector3.DOWN * 0.24 * _size + right * (0.14 if s == 1 else -0.14) * _size
			var pull := (to - p[WRI_L + s]) * DATA.REFLEX * float(_reach[s])
			v[WRI_L + s] += pull * dt
			v[ELB_L + s] += pull * dt * 0.4
	elif _down > 0.05 and _down < 1.1:
		var hand := WRI_L + int(_guard * 2.0)
		var sore := hips.lerp(chest, 0.55) if fmod(_guard * 4.0, 1.0) < 0.6 else p[HEAD]
		v[hand] += (sore + Vector3.UP * 0.2 * _size - p[hand]) * DATA.REFLEX * 0.35 * dt
		if _knee < 2:
			v[KNE_L + _knee] += (chest.lerp(hips, 0.4) + Vector3.UP * 0.24 * _size - p[KNE_L + _knee]) * DATA.REFLEX * 0.3 * dt


# ————————————————————————— Ce qu'il touche —————————————————————————

func _look_down(all: bool) -> void:
	if not is_nan(level):
		for i in COUNT:
			_floor[i] = level
		return
	if world == null:
		return
	for i in COUNT:
		if all or (i + _tick) % 4 == 0 or v[i].length_squared() > 36.0:
			_floor[i] = world.feet_at(Vector2(p[i].x, p[i].z)) + 0.05
	var c := pelvis()
	if all or _tick % 6 == 0:
		_base = _floor[HIP_L]
		_walls = world.colliders_near(Vector2(c.x, c.z), 2.6)
		_near = cars.filter(func(o: Vehicle) -> bool: return o != null and is_instance_valid(o) and not o is Boat and o.pos2.distance_squared_to(Vector2(c.x, c.z)) < 64.0)


func _things() -> void:
	if world == null or not is_nan(level):
		return
	for c: Dictionary in _walls:
		var top := _base + ZoneWorld.top_of(c)
		for i in COUNT:
			if p[i].y - _r[i] * 0.7 > top:
				continue
			var at := Vector2(p[i].x, p[i].z)
			var out := ZoneWorld.push_out(at, _r[i] * 0.85, c)
			if out == Vector2.ZERO:
				continue
			if was[i].y > top and p[i].y > top - 0.3:
				# Tombé sur un banc, une caisse, un muret : il y reste ou il en glisse.
				p[i].y = top + _r[i]
			else:
				p[i].x += out.x
				p[i].z += out.y
	for o: Vehicle in _near:
		_against(o)
	if _tick % 2 == 0:
		var c := pelvis()
		if world.terrain.is_wet(Vector2(c.x, c.z)):
			# Le bord de l'eau l'arrête, comme le corps du jeu.
			for i in COUNT:
				p[i].x = was[i].x
				p[i].z = was[i].z
				v[i].x *= -0.2
				v[i].z *= -0.2


## Une voiture : il rebondit sur ses flancs, roule sur le capot, passe par-dessus.
func _against(o: Vehicle) -> void:
	var ahead := o.forward
	var side := Vector2(-ahead.y, ahead.x)
	var hl: float = o.spec.length * 0.5
	var hw: float = o.spec.width * 0.5
	var bonnet := DATA.BONNET if not o.two_wheels else 0.6
	var roof := DATA.ROOF if not o.two_wheels else 0.6
	if o.spec.length > 6.0:
		bonnet = 2.7
		roof = 2.7
	for i in COUNT:
		var d := Vector2(p[i].x, p[i].z) - o.pos2
		var x := d.dot(ahead)
		var y := d.dot(side)
		var r := _r[i] * 0.8
		var px := hl + r - absf(x)
		var py := hw + r - absf(y)
		if px <= 0.0 or py <= 0.0:
			continue
		var pz := _base + (roof if absf(x) < hl * 0.45 else bonnet) + r - p[i].y
		if pz <= 0.0:
			continue
		if pz < 0.45 and was[i].y > _base + bonnet * 0.8 or pz < minf(px, py):
			p[i].y += pz
			var ride := ahead * o.speed * 0.016 * 0.5
			p[i].x += ride.x
			p[i].z += ride.y
		elif px < py:
			var go := ahead * px * signf(x)
			p[i].x += go.x
			p[i].z += go.y
		else:
			var go := side * py * signf(y)
			p[i].x += go.x
			p[i].z += go.y
