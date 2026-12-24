class_name TowLink
extends RefCounted
## Un véhicule remorqué par une dépanneuse (étape 41) : le bout accroché suit la potence, l'autre roule au sol et suit comme
## une remorque. Sert à la dépanneuse des secours et à celle du joueur.

var truck: Vehicle
var load: Vehicle
## 1 : accroché par le nez, -1 : par l'arrière.
var end := 1.0
## Combien il est levé (0 … 1).
var up := 0.0


func _init(t: Vehicle, l: Vehicle) -> void:
	truck = t
	load = l
	end = 1.0 if (l.pos2 + l.forward - t.pos2).length() < (l.pos2 - l.forward - t.pos2).length() else -1.0
	t.add_collision_exception_with(l)
	l.add_collision_exception_with(t)
	l.towed = true


## Le crochet, derrière la dépanneuse.
func hitch() -> Vector2:
	return truck.pos2 - truck.forward * (float(truck.spec.length) / 2.0 + 0.42)


## Le bout du véhicule où s'accroche le câble.
func eye() -> Vector2:
	return load.pos2 + load.forward * end * (float(load.spec.length) / 2.0 - 0.1)


func fine() -> bool:
	return is_instance_valid(truck) and is_instance_valid(load)


## slack : longueur de câble encore dehors (m) ; 0 : levé contre la potence.
func pull(delta: float, slack := 0.0) -> void:
	var half: float = float(load.spec.length) / 2.0
	var h := hitch() - truck.forward * slack
	var axis := load.forward * end
	var rear := load.pos2 - axis * half * 0.62
	var way := h - rear
	way = way.normalized() if way.length() > 0.2 else axis
	# (La position d'un véhicule se pose avec place : pos2 ne fait que la lire.)
	load.place(h - way * (half - 0.1), way.angle() if end > 0.0 else (-way).angle())
	load.velocity = Vector3.ZERO
	up = move_toward(up, 1.0 if slack <= 0.05 else 0.0, delta * 0.9)
	load.hoist = up * end


func let_go() -> void:
	if is_instance_valid(load):
		load.towed = false
		load.hoist = 0.0
	if fine():
		truck.remove_collision_exception_with(load)
		load.remove_collision_exception_with(truck)
