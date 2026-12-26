class_name HouseVeil
extends RefCounted
## Ce qui cache le joueur ou sa rue à la caméra devient peu à peu transparent, puis reprend son aspect quand on est
## passé (demande du porteur : plus aucun bâtiment ne se replie ni ne rentre dans le sol). Une maison s'efface d'un
## bloc, avec tout ce qu'elle porte : tuiles, volets, enseigne, linge tendu.
## Ici on choisit qui s'efface et de combien ; le dessin est fait par decor.gdshader (texture `houses`, une case par
## maison) et par Veil pour les pièces à part. Rien ne change pour le jeu : murs, témoins et balles n'en savent rien.

## Largeur de la texture, en maisons.
const ROW := 64
## Ce qui reste d'une maison qui cache la rue, le joueur lui-même, ou la salle où il est (1 : pleine).
const FAINT := 0.42
const GHOST := 0.16
const INSIDE := 0.1
## Au-delà, une pile de voiles ne s'allège plus (à trois l'une devant l'autre, chacune ne garde que le tiers).
const PILE := 4
## Vitesse du fondu, à pied et en voiture ; retour ; temps d'attente avant de revenir (s).
const SPEED := 9.5
const SPEED_CAR := 15.0
const BACK := 6.0
const HOLD := 0.7
## Autour du joueur, le bout de rue que l'on veut voir : rayon et écart entre les points (m).
## (Étape 35 : vue fixe, et les maisons qui donneraient dos à leur rue sont de plain-pied ; ce qui reste à
## écarter est tout près du joueur.)
const VIEW := {"foot": [7.5, 2.4], "swim": [0.0, 4.0], "car": [14.0, 7.0], "inside": [10.0, 2.5], "hall": [0.0, 4.0], "crane": [0.0, 4.0], "boat": [0.0, 4.0]}
## Temps de calcul par image (µs) : le choix est refait en continu, un peu à chaque image.
const BUDGET := 700
const CELL := 32.0

## {c, cos, sin, hw, hh, base, top, roof (hauteur du toit), shop (indice de boutique, -1 : maison), id,
## tied (carreaux où elle a du linge, une guirlande ou un bout de muret), fixed (elle porte le rideau du garage)}
var houses: Array[Dictionary] = []
## Part effacée de chaque maison : 0 pleine … 1 invisible.
var fade := PackedFloat32Array()
var texture: ImageTexture
## Noms des commerces (Label3D) de chaque maison : ils s'effacent avec elle.
var labels := {}
## Le joueur est assis dedans (tribune) : celle-là reste pleine. −1 : aucune.
var pinned := -1
## La boutique ou le hangar où est le joueur (indice de boutique) : sa façade s'efface à part (WorldBuilder.dress_shops).
var home := -1
## Celle dont il passe le seuil, sous le store ou le linteau : même chose, sa façade seule s'efface.
var door := -1
## Les boutiques où l'on entre par une porte au sud (gate : son abscisse).
var _gates: Array[int] = []
var _index := {}
var _cells := {}
var _want := PackedFloat32Array()
## Le fondu part et arrive en douceur : la part affichée suit celle-ci, qui suit _want.
var _lead := PackedFloat32Array()
var _hold := PackedFloat32Array()
var _moving := {}
var _image: Image
# Le choix en cours.
var _near: Array[int] = []
var _samples: Array[Vector3] = []
var _ahead := Vector2.ZERO
var _ahead_y := 0.0
var _todo := 0
var _found := {}
## Ce que cache chaque maison qui s'efface : indices des points (_samples ; 0 : le joueur).
var _hides := {}


## Numéro d'une maison pour MeshKit.house (0 : aucune).
func number(id: String) -> int:
	return int(_index.get(id, -1)) + 1


## ridge : sens du faîtage d'un toit à deux pentes (vu par le pignon, il est haut dès le bord) ;
## Vector2.INF : haut sur tout le tour (terrasse et son muret, combles) ; zéro : pente de tous les côtés.
## thing : un objet (conteneur, silo, abribus, grange…), pas une maison : on n'y accroche pas de linge.
func add(id: String, c: Vector2, rot: float, size: Vector2, base: float, top: float, roof: float, shop := -1, ridge := Vector2.ZERO, thing := false) -> void:
	var i := houses.size()
	houses.append({"c": c, "cos": cos(rot), "sin": sin(rot), "hw": size.x / 2.0 + 0.35, "hh": size.y / 2.0 + 0.35,
		"base": base, "top": top, "roof": roof, "shop": shop, "id": id, "ridge": ridge, "thing": thing})
	_index[id] = i
	var r := size.length() / 2.0
	for x in range(floori((c.x - r) / CELL), floori((c.x + r) / CELL) + 1):
		for y in range(floori((c.y - r) / CELL), floori((c.y + r) / CELL) + 1):
			(_cells.get_or_add(Vector2i(x, y), []) as Array).append(i)


## Une fois toutes les maisons ajoutées.
func ready() -> void:
	fade.resize(houses.size())
	_lead.resize(houses.size())
	_want.resize(houses.size())
	_hold.resize(houses.size())
	_image = Image.create_empty(ROW, maxi(1, ceili(float(houses.size() + 1) / ROW)), false, Image.FORMAT_R8)
	texture = ImageTexture.create_from_image(_image)


func _store(i: int) -> void:
	var n := i + 1
	_image.set_pixel(n % ROW, n / ROW, Color(fade[i], 0.0, 0.0))


## La maison qu'on vient d'ajouter a sa porte au sud, à l'abscisse x ; dedans : au nord de front.
func gate(x: float, front: float) -> void:
	houses.back().gate = x
	houses.back().front = front
	_gates.append(houses.size() - 1)


## La boutique dont il passe le seuil, ou y arrive droit devant ; −1 : aucune.
func _doorway(p: Vector2, vel: Vector2) -> int:
	for i in _gates:
		var h: Dictionary = houses[i]
		if absf(p.x - float(h.gate)) > 1.4 or p.y < float(h.front) - 0.8:
			continue
		var out: float = p.y - (h.c as Vector2).y - float(h.hh)
		# (En ressortant, jusqu'à ce que sa tête ne soit plus sous le store.)
		if out < 0.0 or (out < 1.0 and (door == int(h.shop) or p.y + vel.y * 0.4 < float(h.front))):
			return int(h.shop)
	return -1


## p : le joueur, y : hauteur du sol, vel : sa vitesse, street : dit si un point est sur une rue.
func update(p: Vector2, y: float, vel: Vector2, cam: Vector3, mode: String, street: Callable, height: Callable, delta: float) -> void:
	# Vue de plus loin (zoom) : on voit plus de rue, on en dégage plus.
	_wide = clampf(cam.distance_to(Vector3(p.x, y, p.y)) / (41.0 if mode == "car" else 32.0), 1.0, 1.8) if mode in ["foot", "car"] else 1.0
	door = _doorway(p, vel) if mode in ["foot", "inside"] else -1
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < BUDGET:
		if _todo >= _near.size():
			_conclude()
			_begin(p, y, vel, mode, street, height)
			if _near.is_empty():
				break
		_judge(_near[_todo], cam)
		_todo += 1
		if _todo >= _near.size():
			break
	_animate(delta, SPEED_CAR if mode == "car" else SPEED)


## Tout le choix d'un coup (chargement, essais).
func settle(p: Vector2, y: float, cam: Vector3, mode: String, street: Callable, height: Callable) -> void:
	_begin(p, y, Vector2.ZERO, mode, street, height)
	for i in _near:
		_judge(i, cam)
	_todo = _near.size()
	_conclude()
	_animate(10.0, SPEED)


## Toutes les maisons pleines tout de suite (vues de la ville derrière les menus).
func raise_all() -> void:
	_found.clear()
	for i in _hold.size():
		_want[i] = 0
		_hold[i] = 0.0
	_animate(10.0, SPEED)


var _indoor := false
var _wide := 1.0


func _begin(p: Vector2, y: float, vel: Vector2, mode: String, street: Callable, height: Callable) -> void:
	_todo = 0
	_indoor = mode == "inside"
	_found.clear()
	_hides.clear()
	_near.clear()
	var view: Array = (VIEW.get(mode, VIEW.foot) as Array).duplicate()
	view[0] *= _wide
	view[1] *= _wide
	var reach: float = view[0] + 26.0
	var seen := {}
	for x in range(floori((p.x - reach) / CELL), floori((p.x + reach) / CELL) + 1):
		for yy in range(floori((p.y - reach) / CELL), floori((p.y + reach) / CELL) + 1):
			for i: int in _cells.get(Vector2i(x, yy), []):
				if not seen.has(i) and (houses[i].c as Vector2).distance_to(p) < reach:
					seen[i] = true
					_near.append(i)
	# Celles que l'on a laissées loin derrière reviennent.
	for i: int in _moving:
		if not seen.has(i):
			_found[i] = 0.0
	# Le joueur d'abord (z : hauteur visée), puis les points de sa rue qu'il a en vue.
	_samples = [Vector3(p.x, y + 0.35, p.y)]
	# Et là où il sera dans une demi-seconde : la maison finit de s'effacer avant qu'il passe derrière.
	_ahead = p + vel * 0.55
	_ahead_y = float(height.call(_ahead)) + 0.35
	if view[0] <= 0.0:
		return
	var middle := p + (vel * 0.7).limit_length(view[0] * 0.7)
	var n := ceili(view[0] / view[1])
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var q := middle + Vector2(i, j) * float(view[1])
			if not street.call(q) or (not _indoor and q.distance_to(middle) > view[0]):
				continue
			var open := true
			if _indoor:
				# Dans une boutique, les points sont ceux de la salle : ses voisines s'écartent toutes.
				_samples.append(Vector3(q.x, y + 0.3, q.y))
				continue
			for k in _near:
				if not houses[k].thing and _span(houses[k], p, q).x < 1.0:
					open = false
					break
			if open:
				_samples.append(Vector3(q.x, float(height.call(q)) + 0.3, q.y))


## Entrée et sortie (0 à 1) du segment a → b dans l'emprise d'une maison ; (2, 2) s'il n'y passe pas.
static func _span(h: Dictionary, a: Vector2, b: Vector2) -> Vector2:
	var ca: float = h.cos
	var sa: float = h.sin
	var ra := a - (h.c as Vector2)
	var d := b - a
	var ax := ra.x * ca + ra.y * sa
	var ay := ra.y * ca - ra.x * sa
	var dx := d.x * ca + d.y * sa
	var dy := d.y * ca - d.x * sa
	var hw: float = h.hw
	var hh: float = h.hh
	var t0 := 0.0
	var t1 := 1.0
	if absf(dx) < 1e-6:
		if absf(ax) > hw:
			return Vector2(2, 2)
	else:
		var u := (-hw - ax) / dx
		var v := (hw - ax) / dx
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	if absf(dy) < 1e-6:
		if absf(ay) > hh:
			return Vector2(2, 2)
	else:
		var u := (-hh - ay) / dy
		var v := (hh - ay) / dy
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	return Vector2(t0, t1) if t0 < t1 else Vector2(2, 2)


## La maison cache-t-elle ce point (y : hauteur) à la caméra ?
static func hides(h: Dictionary, s: Vector3, cam: Vector3) -> bool:
	var span := _span(h, Vector2(s.x, s.z), Vector2(cam.x, cam.z))
	if span.x > 1.0:
		return false
	# Collé au mur : la maison ne cache rien si l'on est de son côté éclairé par la caméra.
	if span.x <= 0.0 and span.y * Vector2(cam.x - s.x, cam.z - s.z).length() < 0.9:
		return false
	var top: float = h.top
	var peak := top + float(h.roof)
	var ridge: Vector2 = h.ridge
	var steep := ridge == Vector2.INF or (ridge != Vector2.ZERO and absf(ridge.dot(Vector2(cam.x - s.x, cam.z - s.z).normalized())) > 0.6)
	return lerpf(s.y, cam.y, span.x) < (peak if steep else top) or lerpf(s.y, cam.y, (span.x + span.y) / 2.0) < peak


## Le coin d'un toit ou d'un auvent qui ne couvre que la moitié de sa tête.
func _covers_half(h: Dictionary, cam: Vector3) -> bool:
	for side: float in [-0.32, 0.32]:
		var off := Vector3(side, 0.0, 0.0)
		var s := _samples[0] + off
		if _span(h, Vector2(s.x, s.z), Vector2(cam.x + side, cam.z)).x > 0.0 and hides(h, s, cam + off):
			return true
	return false


func _judge(i: int, cam: Vector3) -> void:
	var h: Dictionary = houses[i]
	_found[i] = 0.0
	if h.has("front") and _samples[0].z > float(h.front) and absf(_samples[0].x - (h.c as Vector2).x) < float(h.hw):
		# Il en passe la porte : la salle reste pleine, seule sa façade s'efface (derrière celle d'une grande salle, il n'y
		# a rien : elle reste).
		return
	if int(h.shop) >= 0 and int(h.shop) == home:
		return
	# Le joueur lui-même, ici ou dans une demi-seconde (_ahead).
	var next := Vector3(_ahead.x, _ahead_y, _ahead.y)
	var shift := Vector3(_ahead.x - _samples[0].x, 0.0, _ahead.y - _samples[0].z)
	if hides(h, _samples[0], cam) or hides(h, next, cam + shift) or _covers_half(h, cam):
		_found[i] = 1.0 - (INSIDE if _indoor else GHOST)
		_hides[i] = [0]
		return
	# Une boutique ne s'efface que si elle cache le joueur.
	if int(h.shop) >= 0 and not _indoor:
		return
	var hidden := []
	for k in range(1, _samples.size()):
		if hides(h, _samples[k], cam):
			hidden.append(k)
	if not hidden.is_empty():
		_found[i] = 1.0 - (INSIDE if _indoor else FAINT)
		_hides[i] = hidden


## Des maisons effacées l'une devant l'autre se partagent le voile (étape 42) : ensemble, elles ne cachent pas plus
## qu'une seule ; empilées telles quelles, trois toits à 42 % redevenaient un mur illisible.
func _share() -> void:
	var piles := {}
	for i: int in _hides:
		for k: int in _hides[i]:
			piles[k] = int(piles.get(k, 0)) + 1
	for i: int in _hides:
		var n := 1
		for k: int in _hides[i]:
			n = maxi(n, piles[k])
		if n > 1 and _found[i] > 0.0:
			_found[i] = pow(float(_found[i]), 1.0 / mini(n, PILE))


func _conclude() -> void:
	_share()
	_hides.clear()
	if pinned >= 0:
		_found[pinned] = 0.0
	for i: int in _found:
		if _found[i] != _want[i] or _found[i] > 0.0:
			_moving[i] = true
		# S'effacer tout de suite ; revenir seulement après un moment (voir _animate).
		if _found[i] >= _want[i]:
			_want[i] = _found[i]
			_hold[i] = HOLD


func _animate(delta: float, speed: float) -> void:
	var changed := false
	for i: int in _moving.keys():
		var goal := _want[i]
		if float(_found.get(i, goal)) < goal:
			_hold[i] -= delta
			if _hold[i] <= 0.0:
				_want[i] = _found[i]
				_hold[i] = HOLD
		var was := fade[i]
		var k := 1.0 - exp(-delta * (speed if _want[i] >= was else BACK))
		_lead[i] = lerpf(_lead[i], _want[i], k)
		fade[i] = lerpf(was, _lead[i], k)
		if absf(fade[i] - _want[i]) < 0.004:
			_lead[i] = _want[i]
			fade[i] = _want[i]
		if fade[i] != was:
			changed = true
			_store(i)
			if labels.has(i):
				labels[i] = labels[i].filter(func(l): return is_instance_valid(l))
				for l: Label3D in labels[i]:
					Veil.fade_label(l, 1.0 - fade[i])
		elif fade[i] == 0.0 and _want[i] == 0.0:
			_moving.erase(i)
	if changed:
		texture.update(_image)


## Les maisons qui ne sont pas tout à fait pleines (indices).
func faded() -> Array:
	return _moving.keys().filter(func(i: int) -> bool: return fade[i] > 0.0)


func add_label(n: int, label: Label3D) -> void:
	if n <= 0:
		return
	(labels.get_or_add(n - 1, []) as Array).append(label)
	Veil.fade_label(label, 1.0 - fade[n - 1])


## Ce qui se voit d'une maison ou d'un objet (indice : number() − 1), de 0 à 1 : 1, il ne cache rien.
func opacity_of(i: int) -> float:
	return 1.0 - fade[i] if i >= 0 else 1.0


## La maison la plus proche d'un point (linge tendu au-dessus d'une ruelle), 0 si aucune à moins de d.
func nearest(p: Vector2, d: float, shops := false) -> int:
	var best := d
	var out := 0
	for i: int in _cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
		var h: Dictionary = houses[i]
		var r := p - (h.c as Vector2)
		var q := Vector2(absf(r.x * h.cos + r.y * h.sin) - h.hw, absf(r.y * h.cos - r.x * h.sin) - h.hh).max(Vector2.ZERO)
		if q.length() < best and (shops or h.shop < 0) and not h.thing:
			best = q.length()
			out = i + 1
	return out
