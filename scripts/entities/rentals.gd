class_name Rentals
extends RefCounted
## Vélos et trottinettes en libre-service. Une station (données : rentals) a des places côte à côte ;
## une place vide se remplit de nouveau quand le joueur est loin. Louer coûte quelques euros ;
## un deux-roues loué devient un véhicule ordinaire qu'on laisse où on veut.

const VEHICLES := preload("res://data/vehicles.gd")
const SPACING := 0.9

var stations: Array = []
var _spawn: Callable
var _next := 0


## spawn(def) -> Vehicle : crée le véhicule dans le jeu.
func _init(defs: Array, spawn: Callable) -> void:
	stations = defs
	_spawn = spawn


## Places d'une station : [{id, x, y, heading (degrés)}]. La rangée suit l'angle rot ; les deux-roues
## regardent à gauche de la rangée (rot 0 : la rangée va vers l'est, les vélos regardent au nord).
static func slots(st: Dictionary) -> Array:
	var out := []
	var a := deg_to_rad(float(st.get("rot", 0.0)))
	var axis := Vector2(cos(a), sin(a))
	var n := int(st.get("count", 4))
	for i in n:
		var p := Vector2(st.x, st.y) + axis * (i - (n - 1) / 2.0) * SPACING
		out.append({"id": "r_%s_%d" % [st.id, i], "x": p.x, "y": p.y, "heading": float(st.get("rot", 0.0)) - 90.0})
	return out


## Remet un vélo ou une trottinette aux places vides (loin du joueur, sauf au chargement).
func refill(vehicles: Array, player_pos: Vector2, initial := false) -> void:
	var taken := {}
	for v in vehicles:
		taken[v.id] = true
	for st in stations:
		var center := Vector2(st.x, st.y)
		if not initial and (center.distance_to(player_pos) < VEHICLES.REFILL_AWAY or ViewFrame.shows(center)):
			continue
		var style: String = st.kind
		for s in slots(st):
			if taken.has(s.id):
				continue
			_spawn.call({"id": s.id, "kind": "rental", "style": style, "color": VEHICLES.RENTAL[style].color,
				"x": s.x, "y": s.y, "heading": s.heading})


## Rendre un deux-roues : posé à moins de DOCK_RANGE d'une place libre d'une station de sa sorte,
## il s'y range (debout, sur l'arceau) et redevient un véhicule de la station. Renvoie la place, ou {}.
const DOCK_RANGE := 1.6


func dock(v: Vehicle, vehicles: Array) -> Dictionary:
	var best := {}
	var best_d := DOCK_RANGE
	for st in stations:
		if st.kind != v.style:
			continue
		for s in slots(st):
			var p := Vector2(s.x, s.y)
			var d := p.distance_to(v.pos2)
			if d >= best_d:
				continue
			var free := true
			for o in vehicles:
				if o != v and (o.id == s.id or o.pos2.distance_to(p) < 0.5):
					free = false
					break
			if free:
				best = s
				best_d = d
	if best.is_empty():
		return {}
	v.place(Vector2(best.x, best.y), deg_to_rad(best.heading))
	v.id = best.id
	v.kind = "rental"
	v.fallen = false
	return best


## Prix de la location (0 si ce n'est pas un véhicule de station).
func price(v: Vehicle) -> int:
	if v.kind != "rental":
		return 0
	return int(VEHICLES.RENTAL.get(v.style, {"price": 1}).price)


## Location payée : le deux-roues quitte sa station (la place se remplira plus tard).
func rent(v: Vehicle) -> void:
	_next += 1
	v.id = "%s_u%d_%d" % [v.id, Time.get_ticks_msec() % 100000, _next]
	v.kind = "extra"
