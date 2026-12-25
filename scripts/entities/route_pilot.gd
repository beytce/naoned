class_name RoutePilot
extends RefCounted
## Un conducteur qui suit un trajet (étape 41) : il regarde devant lui, lève le pied avant les virages, contourne ce qui
## le gêne ou freine derrière, et se dégage tout seul s'il est coincé. Sert aux gens des rencontres qui repartent, aux
## adversaires des courses, aux secours et au fourgon blindé. Il ne donne que des commandes (Vehicle.ai_controls) : la
## physique reste celle du véhicule.

const STEP := 2.0

## Le trajet, un point tous les deux mètres ; boucle ou non.
var path := PackedVector2Array()
var loop := false
## Courbure à chaque point (1 / rayon), lissée.
var _bend := PackedFloat32Array()
var k := 0
## Tours finis (boucle), et arrivé au bout (trajet simple).
var laps := 0
var arrived := false
## Allure : vitesse maximale (m/s), accélération latérale acceptée dans les virages, freinage prévu.
var cruise := 11.0
var nerve := 5.0
var brakes := 5.0
## Écart à droite de l'axe (m) : 0 en course.
var aside := 0.0
## Double ce qui le gêne (course, urgence) au lieu d'attendre derrière.
var bold := false
## Temps (s) bloqué avant de tenter autre chose (la police est moins patiente).
var patience := 1.4
var _dodge := 0.0
var _stuck := 0.0
var _back := 0.0
## Coincé plusieurs fois de suite : il recule plus loin, puis passe largement du côté libre.
var _tries := 0
var _wide := 0.0
var _free_side := 1.0
var _yield := 0.0


func set_path(line: Array, looped := false) -> void:
	path = PackedVector2Array()
	loop = looped
	k = 0
	laps = 0
	arrived = false
	var pts := line.duplicate()
	if looped and (pts[0] as Vector2).distance_to(pts[-1]) > 0.5:
		pts.append(pts[0])
	path.append(pts[0])
	for i in range(1, pts.size()):
		while path[-1].distance_to(pts[i]) > STEP:
			path.append(path[-1].move_toward(pts[i], STEP))
	# Les coudes de rue à rue s'arrondissent : personne ne tourne à angle droit.
	for turn in 3:
		var soft := path.duplicate()
		for i in path.size():
			if not loop and (i < 2 or i > path.size() - 3):
				continue
			soft[i] = (_at(i - 2) + _at(i - 1) * 2.0 + path[i] * 3.0 + _at(i + 1) * 2.0 + _at(i + 2)) / 9.0
		path = soft
	_bend.resize(path.size())
	for i in path.size():
		_bend[i] = absf(angle_difference((_at(i) - _at(i - 3)).angle(), (_at(i + 3) - _at(i)).angle())) / (3.0 * STEP) if loop or (i > 2 and i < path.size() - 3) else 0.0


func _at(i: int) -> Vector2:
	return path[posmod(i, path.size())] if loop else path[clampi(i, 0, path.size() - 1)]


func _way(i: int) -> Vector2:
	var d := _at(i + 1) - _at(i - 1)
	return d.normalized() if d.length() > 0.01 else Vector2.RIGHT


## Mètres parcourus sur le trajet (tours compris) : pour le classement d'une course.
func progress() -> float:
	return (laps * path.size() + k) * STEP


func left() -> float:
	return (path.size() - 1 - k) * STEP


## Reprend le fil du trajet au plus près (au départ, ou remis sur la route).
func find(p: Vector2) -> void:
	var best := INF
	for i in path.size():
		var d := path[i].distance_squared_to(p)
		if d < best:
			best = d
			k = i


func place_at(i: int) -> Array:
	var w := _way(i)
	return [_at(i) + w.orthogonal() * -aside, w.angle()]


## Avance le long du trajet jusqu'au point le plus proche de p (compte les tours, et l'arrivée).
func advance(p: Vector2) -> void:
	var n := path.size()
	for i in 12:
		var next := k + 1
		if not loop and next >= n - 1:
			if p.distance_to(path[n - 1]) < 3.0 or (p - path[n - 1]).dot(_way(n - 1)) > 0.0:
				arrived = true
			break
		if p.distance_squared_to(_at(next)) < p.distance_squared_to(_at(k)) + 0.01:
			k = next
			if k >= n:
				k -= n
				laps += 1
		else:
			break


## Au pas : en dessous de cette allure, on pousse les gens sans les renverser.
const STROLL := 2.2


## others : ce qui peut gêner, [{pos, r, vel}] ; seulement ce qui est proche.
func think(delta: float, v: Vehicle, others: Array) -> Dictionary:
	if path.size() < 4 or arrived:
		return {"throttle": -1.0 if v.speed > 0.3 else 0.0, "steer": 0.0, "handbrake": v.speed < 1.0}
	var n := path.size()
	advance(v.pos2)
	var s := absf(v.speed)
	var reach := 3.5 + s * 0.42
	var look := k + int(ceil(reach / STEP))
	var way := _way(look)
	var right := Vector2(-way.y, way.x)
	# Ce qui gêne devant : sur la bande qu'on va balayer.
	var side := aside
	var brake := INF
	var block: Dictionary = {}
	var fwd := v.forward
	var half: float = float(v.spec.width) / 2.0
	# Quelqu'un à pied tout contre : on ne force plus qu'au pas, personne n'est renversé par les secours.
	var walker := false
	for o: Dictionary in others:
		var rel: Vector2 = o.pos - v.pos2
		var ahead := rel.dot(fwd)
		walker = walker or bool(o.get("soft", false)) and absf(ahead) < float(v.spec.length) / 2.0 + 3.5 and absf(rel.dot(Vector2(-fwd.y, fwd.x))) < half + 1.6
		if ahead < 0.5 or ahead > 6.0 + s * 1.5:
			continue
		var lat := rel.dot(Vector2(-fwd.y, fwd.x))
		var room: float = half + float(o.r) + 0.35
		if absf(lat) > room:
			continue
		var gap := ahead - float(v.spec.length) / 2.0 - float(o.r)
		var his: float = maxf(0.0, (o.vel as Vector2).dot(fwd))
		var here := his + sqrt(maxf(0.0, 2.0 * brakes * maxf(0.0, gap - 1.5)))
		if here < brake:
			brake = here
			block = {"lat": lat, "room": room, "slow": s - his, "gap": gap, "soft": bool(o.get("soft", false))}
	if not block.is_empty() and (bold or _yield > 2.5) and not block.soft:
		# On déboîte du côté où il y a le plus de place.
		var out := -signf(block.lat) if absf(block.lat) > 0.15 else 1.0
		_dodge = move_toward(_dodge, out * (block.room - absf(block.lat) + 0.5), delta * (6.0 if bold else 2.5))
		if absf(_dodge) > 0.8:
			brake = maxf(brake, s * 0.8 if bold else 4.0)
	else:
		_dodge = move_toward(_dodge, 0.0, delta * 1.6)
	if _wide > 0.0:
		_wide -= delta
		_dodge = move_toward(_dodge, _free_side * 2.6, delta * 8.0)
		brake = maxf(brake, STROLL if walker else 3.5)
	elif s > 5.0:
		_tries = 0
	# Personne n'avance plus : le plus hardi force le passage.
	if bold and _yield > patience:
		brake = maxf(brake, STROLL if walker else 4.0)
	_yield = _yield + delta if brake < 1.0 or (bold and _yield > patience and s < 1.5) else maxf(0.0, _yield - delta)
	var goal := _at(look) + right * (side + _dodge)
	var turn := angle_difference(v.heading, (goal - v.pos2).angle())
	var want := cruise
	for j in range(1, 4 + int(s * s / (2.0 * brakes) / STEP) + 6):
		if not loop and k + j >= n:
			want = minf(want, sqrt(2.0 * brakes * 0.6 * maxf(0.0, (j - 1) * STEP)))
			break
		var b := _bend[posmod(k + j, n)]
		if b > 0.004:
			want = minf(want, sqrt(nerve / b + 2.0 * brakes * maxf(0.0, (j - 2) * STEP)))
	want = minf(want, brake)
	# De travers, il lève le pied.
	if absf(turn) > 0.7:
		want = minf(want, 5.0)
	# Coincé : un coup de marche arrière en braquant à l'envers.
	_stuck = _stuck + delta if s < 0.5 and want > 2.0 else maxf(0.0, _stuck - delta * 2.0)
	if _back > 0.0:
		_back -= delta
		return {"throttle": -0.8 if not walker or v.speed > -STROLL else 0.2, "steer": -signf(turn) if absf(turn) > 0.1 else 0.6, "handbrake": false}
	if _stuck > patience:
		_stuck = 0.0
		_tries += 1
		_back = minf(0.7 + 0.4 * _tries, 2.4)
		if _tries >= 2:
			# Ce qui le touche presque : on passera de l'autre côté.
			var near := 7.5
			for o: Dictionary in others:
				var rel: Vector2 = o.pos - v.pos2
				if rel.length() < near and rel.dot(fwd) > 0.0 and not o.get("soft", false):
					near = rel.length()
					_free_side = -signf(rel.dot(Vector2(-fwd.y, fwd.x))) if absf(rel.dot(Vector2(-fwd.y, fwd.x))) > 0.1 else 1.0
			_wide = _back + 3.0
	return {"throttle": clampf((want - v.speed) * 0.7, -1.0, 1.0), "steer": clampf(turn * 2.4, -1.0, 1.0), "handbrake": want < 0.4 and s < 1.0}


## Ce qui peut gêner autour d'une voiture : les autres véhicules, le joueur et les gens sur la chaussée.
static func around(v: Vehicle, vehicles: Array[Vehicle], people: Array[Npc], player: Player) -> Array:
	var out := []
	for o in vehicles:
		if o == v or o is Boat or o.pos2.distance_squared_to(v.pos2) > 1600.0:
			continue
		var h: float = float(o.spec.length) / 2.0
		out.append({"pos": o.pos2, "r": lerpf(float(o.spec.width) / 2.0, h, absf(o.forward.cross(v.forward))), "vel": o.motion})
	for n in people:
		if n.alive and n.visible and n.pos2.distance_squared_to(v.pos2) < 900.0:
			out.append({"pos": n.pos2, "r": 0.5, "vel": n.vel2, "soft": true})
	if player.vehicle == null:
		out.append({"pos": player.pos2, "r": 0.5, "vel": player.vel2, "soft": true})
	return out
