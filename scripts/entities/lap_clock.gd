class_name LapClock
extends RefCounted
## Le chronomètre du circuit (étape 41, lot E) : il part quand une voiture passe la ligne dans le bon sens, compte le tour
## si l'on est passé partout sans couper, garde le meilleur et l'écart, et se souvient du trajet pour la voiture fantôme.
## Logique seule : ni affichage ni argent.

const SECTORS := 8
## Un point du trajet tous les dixièmes de seconde : x, y, cap.
const BEAT := 0.1

var path: RacePath
var running := false
var time := 0.0
## Le tour en cours compte encore ?
var valid := true
var last := 0.0
var best := INF
## Le meilleur tour : ce qu'il fallait de temps pour chaque point de la piste, et le trajet.
var best_at := PackedFloat32Array()
var ghost := PackedFloat32Array()
var k := -1
var out := 2.6
var out_time := 0.9
var _at := PackedFloat32Array()
var _trail := PackedFloat32Array()
var _next := 0
var _off := 0.0
var _search := 0.0
var _side := 0.0


func _init(p: RacePath) -> void:
	path = p


## Sur la piste (ou tout près) ? À appeler à chaque tour ; rend « start », « lap », « record », « void », « stop » ou "".
func step(delta: float, at: Vector2, heading: float) -> String:
	if not _find(delta, at):
		if running:
			stop()
			return "stop"
		return ""
	var n := path.size()
	var gap := at.distance_to(path.at(k))
	var way := path.way(0)
	var along := (at - path.at(0)).dot(way)
	var event := ""
	var was := _side
	_side = along if absf(along) < 12.0 and gap < path.half_at(k) + 6.0 else 0.0
	if running:
		time += delta
		while _trail.size() / 3 * BEAT <= time:
			_trail.append_array([at.x, at.y, heading])
		if _at[k] == 0.0:
			_at[k] = time
		if k * SECTORS / n == _next % SECTORS and _next < SECTORS:
			_next += 1
		_off = _off + delta if gap > path.half_at(k) + out else 0.0
		if valid and _off > out_time:
			valid = false
			event = "void"
	if was < 0.0 and _side >= 0.0 and Vector2.from_angle(heading).dot(way) > 0.2:
		if running and valid and _next >= SECTORS:
			last = time
			event = "record" if time < best else "lap"
			if time < best:
				best = time
				_fill()
				best_at = _at
				ghost = _trail
		else:
			event = "start"
		_begin(at, heading)
	return event


func _begin(at: Vector2, heading: float) -> void:
	running = true
	valid = true
	time = 0.0
	_next = 1
	_off = 0.0
	_at = PackedFloat32Array()
	_at.resize(path.size())
	_trail = PackedFloat32Array([at.x, at.y, heading])


func stop() -> void:
	running = false
	time = 0.0
	k = -1
	_side = 0.0


## Les points sautés entre deux tours de jeu prennent le temps du précédent.
func _fill() -> void:
	var t := 0.0
	for i in _at.size():
		if _at[i] == 0.0:
			_at[i] = t
		t = maxf(t, _at[i])


## Où en est-on sur la piste ? Faux : on n'y est pas.
func _find(delta: float, at: Vector2) -> bool:
	if k >= 0:
		var best_d := INF
		var to := k
		for j in range(-6, 16):
			var d := path.at(k + j).distance_squared_to(at)
			if d < best_d:
				best_d = d
				to = posmod(k + j, path.size())
		k = to
		if sqrt(best_d) < path.half_at(k) + 24.0:
			return true
		k = -1
		return false
	_search -= delta
	if _search > 0.0:
		return false
	_search = 0.25
	var i := path.index_near(at)
	if path.at(i).distance_to(at) < path.half_at(i) + 3.0:
		k = i
		return true
	return false


## Avance (négatif) ou retard sur le meilleur tour, au même endroit ; NAN s'il n'y en a pas.
func delta_now() -> float:
	if not running or best_at.is_empty() or k < 3 or best_at[k] <= 0.0:
		return NAN
	return time - best_at[k]


## La voiture fantôme à l'instant t : [où, cap], ou [] (finie).
func ghost_at(when: float) -> Array:
	var n := ghost.size() / 3
	var i := int(when / BEAT)
	if n < 2 or i >= n - 1:
		return []
	var f := when / BEAT - i
	var a := Vector2(ghost[i * 3], ghost[i * 3 + 1])
	var b := Vector2(ghost[i * 3 + 3], ghost[i * 3 + 4])
	return [a.lerp(b, f), lerp_angle(ghost[i * 3 + 2], ghost[i * 3 + 5], f)]


func to_save() -> Dictionary:
	if best == INF:
		return {}
	var trail := []
	for i in ghost.size():
		trail.append(roundi(ghost[i] * (100.0 if i % 3 == 2 else 10.0)))
	var marks := []
	for t in best_at:
		marks.append(roundi(t * 100.0))
	return {"best": best, "trail": trail, "at": marks}


func from_save(d: Dictionary) -> void:
	best = float(d.get("best", INF))
	ghost = PackedFloat32Array()
	best_at = PackedFloat32Array()
	var trail: Array = d.get("trail", [])
	for i in trail.size():
		ghost.append(float(trail[i]) / (100.0 if i % 3 == 2 else 10.0))
	for t in d.get("at", []):
		best_at.append(float(t) / 100.0)
	if best_at.size() != path.size():
		best_at = PackedFloat32Array()
