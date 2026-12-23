class_name Combat
extends RefCounted
## Résolution des coups : qui est visé, qui est touché, où s'arrête une balle.
## Pure géométrie (cercles et murs de la zone) : pas d'affichage, testable sans écran.

const WEAPONS := preload("res://data/weapons.gd").WEAPONS
const CAR_RADIUS := 0.85

var world: ZoneWorld
var rng := RandomNumberGenerator.new()


func _init(w: ZoneWorld) -> void:
	world = w
	rng.seed = 77


static func def(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS.fists)


## L'arme se recharge (balles, charges, grenades) : elle a des munitions.
static func uses_ammo(w: Dictionary) -> bool:
	return w.has("ammo_pack")


## Nom des munitions à l'écran (« balles » par défaut).
static func ammo_unit(w: Dictionary) -> String:
	return String(w.get("unit", "balles"))


## Coups enchaînés (lot D) : le combo monte si le coup précédent a porté il y a moins de COMBO_GAP s.
## Le troisième coup est un coup fort : dégâts ×1,8 et la cible tombe.
const COMBO_GAP := 0.9
const COMBO_HITS := 3


## Visée automatique : le passant le mieux placé devant soi (angle et distance), visible.
## Renvoie le Npc ou null.
func auto_target(from: Vector2, facing: float, weapon: Dictionary, npcs: Array) -> Npc:
	var best: Npc = null
	var best_score := INF
	var reach: float = weapon.range + Npc.RADIUS
	var arc := deg_to_rad(weapon.arc)
	for n: Npc in npcs:
		if not n.alive or n.state == Npc.State.FIXED:
			continue
		var to := n.pos2 - from
		var d := to.length()
		if d > reach or d < 0.01:
			continue
		var ang := absf(angle_difference(facing, to.angle()))
		if ang > arc:
			continue
		# On ne vise pas quelqu'un qu'on ne voit pas à l'écran (étape 38).
		if d > 8.0 and not ViewFrame.holds(from, n.pos2):
			continue
		# Assise sur un banc, la cible est « dans » l'obstacle du banc : on ne regarde le chemin que jusqu'au banc.
		var skip := 1.5 if n.state == Npc.State.SIT else 0.0
		if not world.clear_path(from, n.pos2 - to / d * minf(skip, d), 0.05) and d > maxf(0.9, skip):
			continue
		var score := d + ang * 4.0
		if score < best_score:
			best_score = score
			best = n
	return best


## Distance jusqu'au premier mur dans une direction (au plus max_d).
func wall_distance(from: Vector2, dir: Vector2, max_d: float) -> float:
	var step := 0.25
	var d := step
	while d <= max_d:
		if world.blocked(from + dir * d, 0.02):
			return d
		d += step
	return max_d


## Une balle (ou un plomb) tirée de from dans la direction dir : le premier touché.
## Renvoie {end: Vector2, npc: Npc|null, vehicle: Vehicle|null}.
func trace(from: Vector2, dir: Vector2, max_d: float, npcs: Array, vehicles: Array, skip_vehicle: Vehicle = null) -> Dictionary:
	var hit_d := wall_distance(from, dir, max_d)
	var out := {"end": from + dir * hit_d, "npc": null, "vehicle": null}
	for n: Npc in npcs:
		if not n.alive or n.state == Npc.State.FIXED:
			continue
		var t := _ray_circle(from, dir, n.pos2, Npc.RADIUS + 0.1)
		if t >= 0 and t < hit_d:
			hit_d = t
			out = {"end": from + dir * t, "npc": n, "vehicle": null}
	for v: Vehicle in vehicles:
		if v == skip_vehicle:
			continue
		for c in v.contact_circles():
			var t := _ray_circle(from, dir, c, CAR_RADIUS)
			if t >= 0 and t < hit_d:
				hit_d = t
				out = {"end": from + dir * t, "npc": null, "vehicle": v}
	return out


## Distance le long du rayon jusqu'au cercle, ou -1 s'il le manque.
static func _ray_circle(o: Vector2, dir: Vector2, c: Vector2, r: float) -> float:
	var oc := o - c
	var b := oc.dot(dir)
	var cc := oc.length_squared() - r * r
	if cc <= 0:
		return 0.0
	var disc := b * b - cc
	if disc < 0:
		return -1.0
	var t := -b - sqrt(disc)
	return t if t >= 0 else -1.0


## Un coup porté par le joueur. Renvoie {facing (direction finale), hits: [{npc|vehicle, damage, point}],
## traces: [[from, to]] (pour l'affichage des balles)}.
func strike(from: Vector2, facing: float, weapon_id: String, npcs: Array, vehicles: Array, own_vehicle: Vehicle = null, locked: Npc = null) -> Dictionary:
	var w := def(weapon_id)
	# Visée verrouillée : la cible choisie passe avant les autres si elle est à portée.
	var target: Npc = null
	if locked and locked.alive and locked.pos2.distance_to(from) <= float(w.range) + Npc.RADIUS + 0.2:
		target = locked
	else:
		target = auto_target(from, facing, w, npcs)
	var aim := facing
	if target:
		aim = (target.pos2 - from).angle()
	var result := {"facing": aim, "hits": [], "traces": []}
	match w.kind:
		"spray":
			# Tout le monde dans le cône, sans mur entre les deux.
			var reach: float = float(w.range) + Npc.RADIUS
			var arc := deg_to_rad(float(w.arc))
			result.traces.append([from, from + Vector2.from_angle(aim) * minf(float(w.range), wall_distance(from, Vector2.from_angle(aim), float(w.range)))])
			for n: Npc in npcs:
				if not n.alive or n.state == Npc.State.FIXED:
					continue
				var to := n.pos2 - from
				if to.length() > reach or absf(angle_difference(aim, to.angle())) > arc:
					continue
				if not world.clear_path(from, n.pos2, 0.05) and to.length() > 0.9:
					continue
				result.hits.append({"npc": n, "vehicle": null, "damage": 0.0, "point": n.pos2})
		"throw":
			# Le fumigène tombe sur la cible, ou au bout de sa portée (avant le premier mur).
			var dir := Vector2.from_angle(aim)
			var d := minf(float(w.range), wall_distance(from, dir, float(w.range)) - 0.5)
			if target:
				d = minf(d, from.distance_to(target.pos2))
			result.land = from + dir * maxf(1.5, d)
			result.traces.append([from, result.land])
		"melee", "stun":
			if target == null:
				return result
			if w.kind == "stun":
				result.traces.append([from, target.pos2])
			result.hits.append({"npc": target, "vehicle": null, "damage": float(w.damage), "point": target.pos2})
		"gun":
			var pellets: int = w.get("pellets", 1)
			var spread := deg_to_rad(w.get("spread", 0))
			for i in pellets:
				var a := aim
				# Rafale : chaque balle part un peu de travers.
				if w.has("jitter"):
					a += deg_to_rad(rng.randf_range(-1.0, 1.0) * float(w.jitter))
				if pellets > 1:
					a += lerpf(-spread / 2.0, spread / 2.0, float(i) / (pellets - 1))
				var dir := Vector2.from_angle(a)
				var start := from + dir * 0.4
				var hit := trace(start, dir, w.range, npcs, vehicles, own_vehicle)
				result.traces.append([start, hit.end])
				if hit.npc or hit.vehicle:
					var dmg := float(w.damage)
					# Le fusil perd de sa force avec la distance.
					if pellets > 1:
						dmg *= clampf(1.2 - start.distance_to(hit.end) / w.range, 0.3, 1.0)
					result.hits.append({"npc": hit.npc, "vehicle": hit.vehicle, "damage": dmg, "point": hit.end})
	return result
