class_name HouseSink
extends RefCounted
## Les maisons s'abaissent quand elles cachent la rue du joueur à la caméra, comme une maquette dont on
## replie les étages : le toit descend sur le rez-de-chaussée, puis remonte quand on est passé. Une
## maison qui cache encore le joueur collé à son mur descend jusqu'au soubassement.
## Ici on choisit qui s'abaisse et de combien ; le dessin est fait par decor.gdshader (texture `houses`,
## deux cases par maison). Rien ne change pour le jeu : murs, témoins et balles ignorent tout ça.

## Largeur de la texture, en maisons.
const ROW := 64
## Hauteur gardée au-dessus du sol : rez-de-chaussée, puis soubassement (mêmes valeurs dans le shader).
const LOW := 3.5
const FLAT := 0.5
## Vitesse de descente et de remontée (niveaux par seconde), et temps d'attente avant de remonter (s).
const SPEED := 2.8
const SPEED_CAR := 5.0
const HOLD := 0.7
## Autour du joueur, le bout de rue que l'on veut voir : rayon et écart entre les points (m).
## (Étape 35 : vue fixe, et les maisons qui donneraient dos à leur rue sont de plain-pied ; ce qui reste à
## écarter est tout près du joueur.)
const VIEW := {"foot": [6.0, 3.0], "swim": [0.0, 4.0], "car": [14.0, 7.0], "inside": [10.0, 2.5], "hall": [0.0, 4.0], "crane": [0.0, 4.0], "boat": [0.0, 4.0]}
## Temps de calcul par image (µs) : le choix est refait en continu, un peu à chaque image.
const BUDGET := 700
const CELL := 32.0

## {c, cos, sin, hw, hh, base, top, roof (hauteur du toit), shop (indice de boutique, -1 : maison), id}
var houses: Array[Dictionary] = []
## Niveau affiché de chaque maison : 0 debout, 1 rez-de-chaussée, 2 soubassement.
var level := PackedFloat32Array()
var texture: ImageTexture
## Noms des commerces (Label3D) de chaque maison : cachés quand elle descend au soubassement.
var labels := {}
## Le joueur est assis dedans (tribune) : celle-là reste debout. −1 : aucune.
var pinned := -1
var _index := {}
var _cells := {}
var _want := PackedInt32Array()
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


## Numéro d'une maison pour MeshKit.house (0 : aucune).
func number(id: String) -> int:
	return int(_index.get(id, -1)) + 1


## ridge : sens du faîtage d'un toit à deux pentes (vu par le pignon, il est haut dès le bord) ;
## Vector2.INF : haut sur tout le tour (terrasse et son muret, combles) ; zéro : pente de tous les côtés.
## thing : un objet (conteneur, silo, abribus…), pas une maison : on n'y accroche pas de linge, et il ne bouge
## pas quand le joueur est dedans (grange ouverte).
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
	level.resize(houses.size())
	_want.resize(houses.size())
	_hold.resize(houses.size())
	_image = Image.create_empty(ROW * 2, maxi(1, ceili(float(houses.size() + 1) / ROW)), false, Image.FORMAT_RGBAF)
	for i in houses.size():
		_store(i)
	texture = ImageTexture.create_from_image(_image)


func _store(i: int) -> void:
	var h: Dictionary = houses[i]
	var n := i + 1
	var a := level[i]
	var eased := smoothstep(0.0, 1.0, a) if a <= 1.0 else 1.0 + smoothstep(1.0, 2.0, a)
	_image.set_pixel(n % ROW * 2, n / ROW, Color(h.base, h.top, eased, 0.0))
	_image.set_pixel(n % ROW * 2 + 1, n / ROW, Color(h.c.x, h.c.y, 0.0, 0.0))


## p : le joueur, y : hauteur du sol, vel : sa vitesse, street : dit si un point est sur une rue.
func update(p: Vector2, y: float, vel: Vector2, cam: Vector3, mode: String, street: Callable, height: Callable, delta: float) -> void:
	# Vue de plus loin (zoom) : on voit plus de rue, on en dégage plus.
	_wide = clampf(cam.distance_to(Vector3(p.x, y, p.y)) / (41.0 if mode == "car" else 32.0), 1.0, 1.8) if mode in ["foot", "car"] else 1.0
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


## Toutes les maisons debout tout de suite (vues de la ville derrière les menus).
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
	# Celles que l'on a laissées loin derrière remontent.
	for i: int in _moving:
		if not seen.has(i):
			_found[i] = 0
	# Le joueur d'abord (z : hauteur visée), puis les points de sa rue qu'il a en vue.
	_samples = [Vector3(p.x, y + 0.35, p.y)]
	# Et là où il sera dans une demi-seconde : la maison finit de descendre avant qu'il passe derrière.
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


## Hauteur du mur et du faîtage d'une maison à un niveau donné.
static func _tops(h: Dictionary, lv: int) -> Vector2:
	if lv == 0:
		return Vector2(h.top, float(h.top) + float(h.roof))
	if lv == 1:
		var e := minf(h.top, float(h.base) + LOW + 0.4)
		return Vector2(e, e + float(h.roof))
	return Vector2(float(h.base) + FLAT + 0.1, float(h.base) + FLAT + 0.1 + float(h.roof) * 0.25)


## La maison cache-t-elle ce point (y : hauteur) à la caméra, à ce niveau ?
static func hides(h: Dictionary, s: Vector3, cam: Vector3, lv := 0) -> bool:
	var span := _span(h, Vector2(s.x, s.z), Vector2(cam.x, cam.z))
	if span.x > 1.0:
		return false
	# Collé au mur : la maison ne cache rien si l'on est de son côté éclairé par la caméra.
	if span.x <= 0.0 and span.y * Vector2(cam.x - s.x, cam.z - s.z).length() < 0.9:
		return false
	var tops := _tops(h, lv)
	var ridge: Vector2 = h.ridge
	var steep := ridge == Vector2.INF or (ridge != Vector2.ZERO and absf(ridge.dot(Vector2(cam.x - s.x, cam.z - s.z).normalized())) > 0.6)
	return lerpf(s.y, cam.y, span.x) < (tops.y if steep else tops.x) or lerpf(s.y, cam.y, (span.x + span.y) / 2.0) < tops.y


func _judge(i: int, cam: Vector3) -> void:
	var h: Dictionary = houses[i]
	var out := 0
	if h.has("front") and _samples[0].z > float(h.front) and absf(_samples[0].x - (h.c as Vector2).x) < float(h.hw):
		# La façade d'une grande salle : il en passe la porte, elle reste debout (il n'y a rien derrière, la salle est ailleurs).
		_found[i] = 0
		return
	if h.thing and _span(h, Vector2(_samples[0].x, _samples[0].z), Vector2(cam.x, cam.z)).x <= 0.0:
		_found[i] = 0
		return
	for k in _samples.size():
		# Une boutique ne s'ouvre que si elle cache le joueur lui-même.
		if k > 0 and int(h.shop) >= 0 and not _indoor:
			break
		if hides(h, _samples[k], cam):
			out = 1
			break
	var next := Vector3(_ahead.x, _ahead_y, _ahead.y)
	var shift := Vector3(_ahead.x - _samples[0].x, 0.0, _ahead.y - _samples[0].z)
	if _indoor and out == 1:
		for s in _samples:
			if hides(h, s, cam, 1):
				out = 2
				break
	elif hides(h, _samples[0], cam, 1) or hides(h, next, cam + shift, 1):
		out = 2
	_found[i] = out


func _conclude() -> void:
	if pinned >= 0:
		_found[pinned] = 0
	for i: int in _found:
		if _found[i] != _want[i] or _found[i] > 0:
			_moving[i] = true
		# Descendre tout de suite ; remonter seulement après un moment (voir _animate).
		if _found[i] >= _want[i]:
			_want[i] = _found[i]
			_hold[i] = HOLD


func _animate(delta: float, speed: float) -> void:
	var changed := false
	for i: int in _moving.keys():
		var goal: int = _want[i]
		if int(_found.get(i, goal)) < goal:
			_hold[i] -= delta
			if _hold[i] <= 0.0:
				_want[i] = _found[i]
				_hold[i] = HOLD
		var was := level[i]
		level[i] = move_toward(was, float(_want[i]), delta * speed * (1.7 if _want[i] == 2 else 1.0))
		if level[i] != was:
			changed = true
			_store(i)
			if labels.has(i):
				labels[i] = labels[i].filter(func(l): return is_instance_valid(l))
				for l: Label3D in labels[i]:
					l.visible = level[i] < 1.02
		elif level[i] == 0.0 and _want[i] == 0:
			_moving.erase(i)
	if changed:
		texture.update(_image)


func add_label(n: int, label: Label3D) -> void:
	if n <= 0:
		return
	(labels.get_or_add(n - 1, []) as Array).append(label)
	label.visible = level[n - 1] < 1.02


## Une boutique (où l'on entre) cache la rue : elle s'ouvre comme quand on est dedans.
func shop_hides(shop: int) -> bool:
	var i: int = _index.get("shop:%d" % shop, -1)
	return i >= 0 and level[i] > 0.2


## La maison la plus proche d'un point (linge tendu au-dessus d'une ruelle), 0 si aucune à moins de d.
func nearest(p: Vector2, d: float) -> int:
	var best := d
	var out := 0
	for i: int in _cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
		var h: Dictionary = houses[i]
		var r := p - (h.c as Vector2)
		var q := Vector2(absf(r.x * h.cos + r.y * h.sin) - h.hw, absf(r.y * h.cos - r.x * h.sin) - h.hh).max(Vector2.ZERO)
		if q.length() < best and h.shop < 0 and not h.thing:
			best = q.length()
			out = i + 1
	return out
