class_name TrafficSignals
extends RefCounted
## Feux tricolores des grands carrefours (données générées : zone.signals). Chaque carrefour a deux
## groupes d'arrivées (un par axe) qui passent au vert chacun leur tour : vert, orange, puis tout
## rouge un instant pour vider le carrefour. Chaque carrefour a son propre décalage dans le cycle.
## Ne dépend pas de l'affichage.

const GREEN := 14.0
const AMBER := 3.0
const ALL_RED := 2.0
const CYCLE := (GREEN + AMBER + ALL_RED) * 2.0

enum Light { GREEN, AMBER, RED }

## [{id, x, y, arms: [{stop: [x, y], dir: [x, y] (vers le carrefour), group}]}]
var signals: Array = []
## Secondes écoulées (le jeu avance le temps).
var time := 0.0
var _offsets: Array[float] = []
## Passages à niveau (RailLine.gates) : ils arrêtent la circulation comme un feu, mais n'en sont pas un (numéros à partir de GATES).
var gates: Array = []
const GATES := 10000


func _init(defs: Array) -> void:
	signals = defs
	for s: Dictionary in signals:
		_offsets.append(float(absi(hash(String(s.id))) % int(CYCLE)))


func advance(delta: float) -> void:
	time += delta


## Couleur du feu d'un groupe (0 ou 1) d'un carrefour.
func light(index: int, group: int) -> Light:
	if index >= GATES:
		return Light.RED if gates[index - GATES].closed else Light.GREEN
	var t := fposmod(time + _offsets[index], CYCLE)
	# Le groupe 1 a le même programme, décalé d'un demi-cycle.
	if group == 1:
		t = fposmod(t + CYCLE / 2.0, CYCLE)
	if t < GREEN:
		return Light.GREEN
	if t < GREEN + AMBER:
		return Light.AMBER
	return Light.RED


## Lignes d'arrêt sur chaque voie de circulation : lane → [{s, signal, group}], par s croissant.
## Une arrivée compte pour une voie si la voie y passe dans le même sens, près de l'axe de la rue.
func stops_on(lanes: TrafficLanes) -> Array:
	var out := []
	for li in lanes.lanes.size():
		var list := []
		for k in signals.size() + gates.size():
			var gate := k >= signals.size()
			var si := GATES + k - signals.size() if gate else k
			for arm: Dictionary in (gates[k - signals.size()] if gate else signals[k]).arms:
				var p := Vector2(arm.stop[0], arm.stop[1])
				var q := lanes.project(li, p)
				# (L'écart en travers ne suffit pas : au-delà d'un coin, un feu d'un autre carrefour peut être dans l'axe.)
				if q.is_empty() or absf(q.lat) > 4.0 or lanes.point_at(li, q.s).distance_to(p) > 4.5:
					continue
				if lanes.dir_at(li, q.s).dot(Vector2(arm.dir[0], arm.dir[1])) < 0.75:
					continue
				list.append({"s": q.s, "signal": si, "group": int(arm.group)})
		list.sort_custom(func(a, b): return a.s < b.s)
		out.append(list)
	return out
