class_name Police
extends Node
## La police : niveau de recherche (étoiles), témoins qui appellent, agents à pied, voitures de police.
## Décision du porteur (A) : un crime n'est connu que si un témoin le voit et appelle (on peut
## encore l'en empêcher), ou si un policier le voit lui-même.
## Pas d'affichage ici : update() renvoie des événements que le jeu montre (tirs, appels, arrestation).

const RULES := preload("res://data/rules.gd")
const LINES := {
	"call": ["J'appelle la police !", "Allô, la police ?!", "Police ! Vite !"],
	"halt": ["Police ! Pas un geste !", "Halte !", "On ne bouge plus !", "Les mains en l'air !"],
	"spot": ["Il est là !", "Je le vois !", "Suspect en vue !"],
	"arrest": ["On te tient !", "C'est fini pour toi !", "Au poste !"],
	"masked": ["Hé, toi ! Enlève ce masque !", "Pourquoi tu es masqué, toi ?", "Contrôle ! Bas le masque !"],
}
## Les voitures de police apparaissent entre ces distances du joueur (hors de sa vue).
const SPAWN_MIN := 45.0
const SPAWN_MAX := 85.0
## Une voiture qui s'en va disparaît au-delà de cette distance.
const GONE_AWAY := 70.0
## Une voiture de police voit le joueur à cette distance.
const CAR_SIGHT := 40.0
const CAR_COLOR := "#f4f1fb"

var world: ZoneWorld
## Portée de la vue (1 le jour, moins la nuit) : témoins et policiers.
var sight := 1.0
var npcs: NpcManager
var roads: RoadGraph
## Lot D : nuages de fumigène (on ne voit pas à travers). Donné par le jeu.
var smoke := Smoke.new()
var spawn_vehicle: Callable
var remove_vehicle: Callable
var rng := RandomNumberGenerator.new()

var points := 0.0
## Un policier voit le joueur en ce moment.
var seen := false
var unseen_time := 0.0
## Dernière position connue du joueur (ou du crime signalé).
var last_known := Vector2.ZERO
## Appels en cours : [{npc, kind, pos, t}].
var pending: Array = []
## Voitures envoyées : [{v, state: "drive"|"parked"|"leave", aboard, crew, route, repath, stuck, reverse}].
var units: Array = []
## Progression de l'arrestation (secondes passées à portée d'un agent).
var arrest := 0.0
## Étape 17. Le joueur porte un masque (mis à jour par le jeu à chaque tour).
var masked := false
## Son visage a été vu pendant un crime : la police met plus longtemps à lâcher.
var identified := false
## La voiture dans laquelle la police l'a vu fuir.
var known_car: Vehicle = null
## Étape 22 : la vedette des douanes voit le joueur d'ici (tenu à jour par Smuggling).
var eyes: Array[Vector2] = []
## Lot D. Herses posées sur la route : [{a: Vector2, b: Vector2, t: secondes restantes}].
var spikes: Array = []
## Hélicoptère : {} s'il n'y en a pas, sinon {pos: Vector2, vel: Vector2, alt, state: "chase"|"leave",
## sees, gun, angle}.
var heli: Dictionary = {}
## Pendant une course : le sens de la piste. Les voitures arrivent par derrière, jamais en face du peloton.
var behind := Vector2.ZERO
var _roadblock_timer := 0.0
var _player_pos := Vector2.ZERO
var _mask_noticed := -99.0
var _cooldown := {}
## Horloge de jeu (s'arrête quand le jeu est en pause).
var _clock := 0.0
var _sight_timer := 0.0
var _spawn_timer := 0.0
var _patrol_timer := 0.0
## Points de chemin de la ville (pas de patrouille à pied à la campagne ni au village).
var _beats: Array = []
var _next_officer := 5000
var _next_car := 1


func _init(w: ZoneWorld, people: NpcManager, spawner: Callable, remover: Callable) -> void:
	name = "Police"
	world = w
	npcs = people
	spawn_vehicle = spawner
	remove_vehicle = remover
	roads = RoadGraph.new(w.zone.get("roads", []))
	roads.add_net(w.net)
	# Les chemins se préparent au chargement, pas au premier appel de la police.
	RoadGraph.prepare(roads.nodes)
	RoadGraph.prepare(world.nodes)
	roads.project(Vector2.ZERO)
	rng.seed = 404
	var ids: Array = world.nodes.keys()
	ids = ids.filter(func(id): return world.in_city(world.nodes[id].pos))
	ids.sort()
	_beats = ids
	for i in int(w.zone.get("police", {}).get("patrols", 0)):
		var node: Dictionary = world.nodes[ids[(i * 7 + 3) % ids.size()]]
		_add_officer(node.pos, false)


var stars: int:
	get:
		var s := 0
		for step: int in RULES.WANTED_STEPS:
			if points >= step:
				s += 1
		return s


func officers() -> Array[Npc]:
	var out: Array[Npc] = []
	for n in npcs.npcs:
		if n.police and n.alive:
			out.append(n)
	return out


## On voit de a jusqu'à b : pas de mur, pas de fumée.
func can_see(a: Vector2, b: Vector2) -> bool:
	return world.halls.together(a, b) and world.clear_sight(a, b) and not smoke.blocks(a, b)


## Où est le joueur dans la ville : dans un grand intérieur (étape 41), c'est devant la porte de l'immeuble.
func town(player: Player) -> Vector2:
	return world.halls.street(player.vehicle.pos2 if player.vehicle else player.pos2)


## Le joueur est dans un grand intérieur, et c'est là qu'on le cherche.
func cornered(player: Player) -> bool:
	return player.alive and world.halls.at(player.pos2) >= 0 and world.halls.together(player.pos2, last_known)


func is_unit(v: Vehicle) -> bool:
	for u in units:
		if u.v == v:
			return true
	return false


# ————————————————————————— Crimes et témoins —————————————————————————

## (kind, pos) : la rue réagit (étape 41 : badauds qui filment, caméras, radio).
var on_crime := Callable()


## Le joueur commet un crime à pos. victim : la personne visée (elle peut aussi témoigner).
## Un endroit où personne n'ira se plaindre (grotte des contrebandiers) : (où) → vrai.
var lawless := Callable()


func crime(kind: String, pos: Vector2, victim: Npc = null) -> void:
	if lawless.is_valid() and lawless.call(pos):
		return
	if on_crime.is_valid():
		on_crime.call(kind, pos)
	var def: Dictionary = RULES.CRIMES[kind]
	var reach: float = def.range * sight
	# Un policier voit la scène : c'est su tout de suite.
	for o in officers():
		if o.state == Npc.State.KNOCKED:
			continue
		# Un douanier en ronde ne voit que devant lui (étape 22) : on peut agir dans son dos.
		if o.has_meta("customs") and o.state == Npc.State.WORK and o.pos2.distance_to(pos) > 3.0 and absf(angle_difference(o.facing, (pos - o.pos2).angle())) > 1.0:
			continue
		if o.pos2.distance_to(pos) <= maxf(reach, RULES.POLICE_SIGHT * sight) and can_see(o.pos2, pos):
			_report(kind, pos, true)
			o.state = Npc.State.CHASE
			o.say(o.pick_line(LINES.halt), 2.0, true)
			return
	# Déjà poursuivi et sous les yeux de la police : ça s'ajoute.
	if stars > 0 and seen:
		_report(kind, pos, true)
		return
	for p in pending:
		if p.kind == kind:
			return
	# Le témoin le plus proche qui voit la scène part appeler.
	var best: Npc = null
	var bd := reach
	for n in npcs.npcs:
		if not n.alive or n.police or n.state == Npc.State.FIXED or n.state == Npc.State.KNOCKED:
			continue
		var d := n.pos2.distance_to(pos)
		if d < bd and (n == victim or can_see(n.pos2, pos)):
			bd = d
			best = n
	if best == null:
		return
	pending.append({"npc": best, "kind": kind, "pos": pos, "t": RULES.CALL_DELAY, "masked": masked})
	best.set_meta("calling", true)
	best.say(best.pick_line(LINES.call), 2.2, true)


## Un agent le voit faire (braquer quelqu'un) : c'est un crime tout de suite, sans témoin à attendre.
func caught(kind: String, pos: Vector2) -> void:
	for o in officers():
		if o.state != Npc.State.KNOCKED and o.pos2.distance_to(pos) <= RULES.POLICE_SIGHT * sight and can_see(o.pos2, pos):
			crime(kind, pos)
			return


func _report(kind: String, pos: Vector2, by_police: bool, was_masked := masked) -> void:
	if by_police and _clock - float(_cooldown.get(kind, -99.0)) < 2.5:
		return
	# Visage découvert au moment du crime : il est reconnu.
	if not was_masked:
		identified = true
	_cooldown[kind] = _clock
	points = minf(RULES.WANTED_MAX_POINTS, points + float(RULES.CRIMES[kind].points))
	last_known = pos
	unseen_time = 0.0
	if stars > 0:
		for o in officers():
			if o.state != Npc.State.KNOCKED and o.state != Npc.State.CHASE:
				o.state = Npc.State.CHASE


## Une alarme (braquage) prévient la police directement, sans témoin.
## face : le visage a été vu (marchand, caméra) ; par défaut, s'il ne porte pas de masque.
func alarm(kind: String, pos: Vector2, face := not masked) -> void:
	_report(kind, pos, false, not face)


## Temps sans être vu au bout duquel la police lâche (plus long si reconnu, ou dans la voiture repérée).
func lose_time(player: Player) -> float:
	var t := RULES.LOSE_BASE + RULES.LOSE_PER_STAR * stars
	if identified:
		t *= RULES.IDENTIFIED_LOSE
	if known_car != null and player.vehicle == known_car:
		t *= RULES.KNOWN_CAR_LOSE
	return t


## Retirer son masque hors de vue : s'il n'a pas été reconnu, la police cherche quelqu'un d'autre.
## Renvoie le nombre d'étoiles perdues.
func unmasked() -> int:
	if stars == 0 or seen or identified:
		return 0
	var before := stars
	for i in RULES.UNMASK_STARS:
		drop_star()
	return before - stars


## Une étoile de moins (le joueur a changé de tenue hors de vue).
func drop_star() -> void:
	var s := stars
	if s <= 1:
		clear()
		return
	points = float(RULES.WANTED_STEPS[s - 2])


## Fin de la poursuite (semé, arrêté ou K.-O.) : tout le monde rentre.
func clear() -> void:
	points = 0.0
	identified = false
	known_car = null
	for w in pending:
		if is_instance_valid(w.npc):
			w.npc.remove_meta("calling")
	pending.clear()
	arrest = 0.0
	seen = false
	for o in officers():
		if o.state == Npc.State.CHASE:
			npcs.back_to_patrol(o)
		if o.has_meta("unit"):
			o.remove_meta("unit")
	spikes.clear()
	if not heli.is_empty():
		heli.state = "leave"
	for u in units.duplicate():
		var v: Vehicle = u.v
		if not is_instance_valid(v):
			units.erase(u)
			continue
		# Les voitures d'un barrage loin du joueur sont reprises tout de suite (pas de bouchon).
		if u.get("roadblock", false) and v.pos2.distance_to(_player_pos) > 40.0:
			for o in u.crew:
				if is_instance_valid(o):
					npcs.npcs.erase(o)
					o.queue_free()
			units.erase(u)
			remove_vehicle.call(v)
			continue
		if u.state == "drive" and u.aboard > 0:
			u.state = "leave"
			u.route = []
			u.repath = 0.0
			v.siren = false
		else:
			_abandon(u)


## La voiture n'appartient plus à la police (garée vide, volée, en panne).
func _abandon(u: Dictionary) -> void:
	units.erase(u)
	var v: Vehicle = u.v
	if is_instance_valid(v):
		v.siren = false
		v.driver = {}
		v.ai_controls = {}
		v.kind = "extra"
	for o in u.crew:
		if is_instance_valid(o):
			if o.has_meta("unit"):
				o.remove_meta("unit")


## Le joueur prend une voiture de police : c'est un crime, et elle ne fait plus partie des renforts.
func vehicle_taken(v: Vehicle) -> void:
	for u in units.duplicate():
		if u.v == v:
			_abandon(u)


# ————————————————————————— Chaque tour —————————————————————————

## Renvoie les événements à montrer : [{kind: "called"|"wanted"|"lost"|"zap"|"shot"|"busted", ...}].
func update(delta: float, player: Player, vehicles: Array[Vehicle]) -> Array:
	var events := []
	_clock += delta
	var before := stars
	# Les témoins appellent… s'ils en ont le temps.
	for p in pending.duplicate():
		var n: Npc = p.npc
		if not is_instance_valid(n) or not n.alive:
			pending.erase(p)
			continue
		if n.state == Npc.State.KNOCKED or npcs.street.held(n):
			# À terre, ou les mains en l'air : il ne peut pas parler au téléphone.
			continue
		p.t -= delta
		if p.t <= 0:
			pending.erase(p)
			if not pending.any(func(o: Dictionary) -> bool: return o.npc == n):
				n.remove_meta("calling")
			_report(p.kind, p.pos, false, bool(p.get("masked", false)))
			events.append({"kind": "called", "npc": n, "crime": p.kind})
	if stars > before:
		events.append({"kind": "wanted", "stars": stars})

	_sight_timer -= delta
	if _sight_timer <= 0:
		_sight_timer = 0.2
		_look(player)
		# Recherché et vu au volant : la police retient la voiture.
		if seen and stars > 0 and player.driven and known_car != player.vehicle and not player.vehicle.two_wheels:
			known_car = player.vehicle
			events.append({"kind": "car_known", "v": player.vehicle})
		# Un agent croise quelqu'un de masqué à pied : il le trouve louche.
		if masked and player.vehicle == null and stars == 0 and _clock - _mask_noticed > RULES.MASK_SUSPICION_GAP:
			for o in officers():
				if o.get_meta("sees", false) and o.pos2.distance_to(player.pos2) < float(RULES.CRIMES.masked.range) * sight:
					_mask_noticed = _clock
					o.say(o.pick_line(LINES.masked), 2.0, true)
					_report("masked", player.pos2, true)
					events.append({"kind": "masked"})
					break
	if stars > 0:
		if seen:
			last_known = player.vehicle.pos2 if player.vehicle else player.pos2
			unseen_time = 0.0
		elif cornered(player):
			# Il est dans la banque, et ils le savent : on ne lâche pas l'immeuble.
			unseen_time = 0.0
		else:
			unseen_time += delta
			if unseen_time > lose_time(player):
				clear()
				events.append({"kind": "lost"})

	_player_pos = town(player)
	# Lot D : barrages, herses, hélicoptère.
	_roadblock_timer -= delta
	if stars >= RULES.ROADBLOCK_FROM and player.vehicle and _roadblock_timer <= 0.0 and absf(player.vehicle.speed) > 4.0:
		_roadblock_timer = 4.0
		if spawn_roadblock(player.vehicle, vehicles):
			_roadblock_timer = RULES.ROADBLOCK_GAP
			events.append({"kind": "roadblock"})
	_spikes(delta, vehicles, events)
	_heli(delta, player, events)
	_spawn_timer -= delta
	var active := units.filter(func(u): return u.state != "leave" and not u.get("roadblock", false)).size()
	if stars > 0 and active < RULES.POLICE_CARS[stars] and _spawn_timer <= 0:
		_spawn_timer = 3.0
		_spawn_unit(player, vehicles)
	for u in units.duplicate():
		_unit(u, delta, player, vehicles)

	for o in officers():
		if o.has_meta("cuffing"):
			# Il passe les menottes : Gestures le mène.
			continue
		if o.state == Npc.State.CHASE:
			if stars == 0:
				npcs.back_to_patrol(o)
			else:
				_officer(o, delta, player, events)
	_arrest(delta, player, events)
	_keep_patrols(delta, player)
	return events


## Qui voit le joueur ? Les agents à portée sans mur entre eux, et les voitures en route.
func _look(player: Player) -> void:
	var target := player.vehicle.pos2 if player.vehicle else player.pos2
	seen = false
	# Sous l'eau, personne ne le voit.
	if not player.alive or player.diving:
		return
	seen = not eyes.is_empty()
	for o in officers():
		if o.state == Npc.State.KNOCKED:
			o.set_meta("sees", false)
			continue
		var sees := o.pos2.distance_to(target) < RULES.POLICE_SIGHT * sight and can_see(o.pos2, target)
		if sees and stars > 0 and not o.get_meta("sees", false):
			o.say(o.pick_line(LINES.spot), 1.6)
		# Il prévient les autres, une fois par poursuite (étape 40, affichage : HandWork).
		if stars <= 0:
			o.remove_meta("told")
		elif sees and not o.has_meta("told"):
			o.set_meta("told", true)
			o.set_meta("radio", true)
		o.set_meta("sees", sees)
		if sees:
			seen = true
			if stars > 0 and o.state != Npc.State.CHASE:
				o.state = Npc.State.CHASE
	for u in units:
		var v: Vehicle = u.v
		if is_instance_valid(v) and u.state == "drive" and v.pos2.distance_to(target) < CAR_SIGHT and can_see(v.pos2, target):
			seen = true
	if not heli.is_empty():
		heli.sees = heli_sees(target)
		if heli.sees:
			seen = true


# ————————————————————————— Agents à pied —————————————————————————

func _add_officer(p: Vector2, extra: bool) -> Npc:
	_next_officer += 1
	return npcs.add_officer(p, _next_officer, extra)


## Garde les patrouilles au complet : un nouvel agent arrive loin du joueur.
func _keep_patrols(delta: float, player: Player) -> void:
	_patrol_timer -= delta
	if _patrol_timer > 0:
		return
	_patrol_timer = 5.0
	var want := int(world.zone.get("police", {}).get("patrols", 0))
	var have := officers().filter(func(o): return not o.extra).size()
	if have >= want or stars > 0:
		return
	var ids := _beats
	for k in 8:
		var node: Dictionary = world.nodes[ids[rng.randi() % ids.size()]]
		if node.pos.distance_to(_player_pos) > NpcManager.SPAWN_AWAY:
			_add_officer(node.pos, false)
			return


func _officer(o: Npc, delta: float, player: Player, events: Array) -> void:
	o.punch_cooldown = maxf(0.0, o.punch_cooldown - delta)
	var car := player.vehicle
	var player_at := car.pos2 if car else player.pos2
	var sees: bool = o.get_meta("sees", false)
	var target := player_at if sees else last_known
	if not sees and world.halls.at(o.pos2) >= 0 and world.halls.together(o.pos2, player_at) and player.alive:
		target = _sweep(o, player_at, delta)
	if not world.halls.together(o.pos2, target):
		_at_the_door(o, target, delta)
		return
	# Le suspect file en voiture : l'équipage remonte dans sa voiture de police.
	var u = o.get_meta("unit") if o.has_meta("unit") else null
	if u != null and car and o.pos2.distance_to(player_at) > 22.0 and is_instance_valid(u.v) and not (u.v as Vehicle).wrecked and units.has(u):
		var veh: Vehicle = u.v
		target = veh.pos2
		if o.pos2.distance_to(veh.pos2) < 2.4:
			_board(o, u)
			return
	# Encerclement : chaque agent vise son côté du joueur (devant, derrière, à gauche, à droite).
	if sees and stars >= RULES.FLANK_FROM and o.pos2.distance_to(player_at) > 6.0:
		var slot := float(o.get_instance_id() % 4) * PI / 2.0
		var spot := player_at + Vector2.from_angle(slot) * 4.5
		if not world.blocked(spot, 0.4):
			target = spot
	var close := 0.9 if not car else 2.0
	if sees and not car and player.stun_time > 0.0:
		# Suspect à terre : il se met à côté de lui, sans lui marcher dessus (toujours à portée d'arrestation).
		var along := Vector2.from_angle(player.facing)
		var flank := along.orthogonal() * (1.0 if (o.pos2 - player_at).dot(along.orthogonal()) >= 0.0 else -1.0)
		var beside := player_at + flank * 1.3 - along * 0.4
		if not world.blocked(beside, 0.35):
			target = beside
			close = 0.25
	var dist := o.pos2.distance_to(target)
	var want := Vector2.ZERO
	if dist > close:
		want = _toward(o, target)
	var speed := RULES.OFFICER_SPEED if dist > 3.0 else 2.6
	o.vel2 = o.vel2.lerp(want * speed, 1.0 - exp(-10.0 * delta))
	if want != Vector2.ZERO:
		o.facing = rotate_toward(o.facing, want.angle(), 10.0 * delta)
	o.step_move(delta)
	# Taser jusqu'à 2 étoiles, pistolet ensuite.
	if not sees or not player.alive or o.punch_cooldown > 0:
		return
	var d := o.pos2.distance_to(player_at)
	if stars < RULES.POLICE_GUN_FROM:
		var tz: Dictionary = RULES.POLICE_TASER
		if car == null and d < tz.range and player.stun_time <= 0:
			o.punch_cooldown = tz.cooldown
			o.facing = (player_at - o.pos2).angle()
			var hit: bool = rng.randf() < tz.chance
			if hit:
				player.stun_time = tz.stun
				player.stunned_by = "taser"
			o.say(o.pick_line(LINES.halt), 1.4)
			events.append({"kind": "zap", "from": o.pos2, "to": player_at if hit else player_at + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 2.0, "hit": hit})
	else:
		var pg: Dictionary = RULES.POLICE_PISTOL
		# Personne ne tire depuis l'extérieur de l'écran : il s'approche d'abord (ViewFrame).
		if d < pg.range and ViewFrame.holds(player_at, o.pos2):
			o.punch_cooldown = pg.cooldown * (0.8 + rng.randf() * 0.4)
			o.facing = (player_at - o.pos2).angle()
			# À couvert ou en pleine roulade, la plupart des balles passent à côté.
			var hit: bool = rng.randf() < pg.chance * (1.0 if car else player.exposure(o.pos2))
			if hit:
				if car:
					car.shot(pg.car_damage)
				else:
					player.hurt(pg.damage)
			var miss := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 3.0
			events.append({"kind": "shot", "from": o.pos2, "to": player_at if hit else player_at + miss, "hit": hit and car == null, "npc": o})


## Le suspect est derrière la porte d'un grand intérieur (étape 41) : quelques agents entrent, les autres tiennent la rue.
## (Le passage de la porte lui-même : HallSide, qui les fait disparaître dans le porche et reparaître dans la salle.)
func _at_the_door(o: Npc, target: Vector2, delta: float) -> void:
	var hall := world.halls.hall(target)
	var goal: Vector2
	if hall.is_empty():
		# Il est ressorti, l'agent est encore dedans : vers la sortie.
		goal = world.halls.hall(o.pos2).landing
	else:
		var crowd := officers().filter(func(q: Npc) -> bool: return q != o and q.state == Npc.State.CHASE)
		var inside := crowd.filter(func(q: Npc) -> bool: return world.halls.together(q.pos2, target)).size()
		var going := crowd.filter(func(q: Npc) -> bool: return bool(q.get_meta("entering", false)) and not world.halls.together(q.pos2, target)).size()
		if o.get_meta("entering", false) or inside + going < RULES.HALL_TEAM[stars]:
			o.set_meta("entering", true)
			goal = hall.porch
			if o.pos2.distance_to(hall.street) > 1.6:
				goal = hall.street
		else:
			# En arc devant la porte, tournés vers elle.
			var k := (o.get_instance_id() / 64) % 5
			goal = (hall.street as Vector2) + Vector2.from_angle(PI * (0.2 + 0.15 * k)) * 6.0
			if world.blocked(goal, 0.4):
				goal = (hall.street as Vector2) + Vector2(k * 1.2 - 2.4, 1.6)
	var far := o.pos2.distance_to(goal)
	var want := _toward(o, goal) if far > 0.35 else Vector2.ZERO
	o.vel2 = o.vel2.lerp(want * (RULES.OFFICER_SPEED if far > 2.0 else 2.6), 1.0 - exp(-10.0 * delta))
	if want != Vector2.ZERO:
		o.facing = rotate_toward(o.facing, want.angle(), 10.0 * delta)
	elif not hall.is_empty():
		o.facing = rotate_toward(o.facing, ((hall.porch as Vector2) - o.pos2).angle(), 6.0 * delta)
	o.step_move(delta)


## Dans la salle sans le voir : l'agent fouille pièce après pièce, de plus en plus près de lui.
func _sweep(o: Npc, near: Vector2, delta: float) -> Vector2:
	var t: float = float(o.get_meta("sweep_t", 0.0)) - delta
	var to: Vector2 = o.get_meta("sweep", Vector2.INF)
	if t <= 0.0 or to == Vector2.INF or o.pos2.distance_to(to) < 0.9 or not world.halls.together(o.pos2, to):
		var tries := int(o.get_meta("sweeps", 0)) + 1
		o.set_meta("sweeps", tries)
		var wide := maxf(2.0, 11.0 - 2.5 * tries)
		to = near + Vector2.from_angle(rng.randf() * TAU) * wide * sqrt(rng.randf())
		var r: Rect2 = (world.halls.hall(near).rect as Rect2).grow(-0.8)
		to = world.halls.clear_of(Vector2(clampf(to.x, r.position.x, r.end.x), clampf(to.y, r.position.y, r.end.y)))
		o.set_meta("sweep", to)
		t = 7.0
	o.set_meta("sweep_t", t)
	return to


const STRAIGHT := 40.0


## Direction à suivre vers target : tout droit si rien ne gêne, sinon par les chemins des passants.
func _toward(o: Npc, target: Vector2) -> Vector2:
	# (De loin, il suit les chemins : regarder s'il peut couper à travers champs sur trois cents mètres coûtait plus que tout le jeu.)
	if o.pos2.distance_squared_to(target) < STRAIGHT * STRAIGHT and world.clear_path(o.pos2, target, 0.3):
		return (target - o.pos2).normalized()
	if world.halls.at(o.pos2) >= 0:
		return (world.halls.toward(o.pos2, target) - o.pos2).normalized()
	var t: float = o.get_meta("wp_t", 0.0) - get_physics_process_delta_time()
	var wp: Vector2 = o.get_meta("wp", target)
	if t <= 0 or o.pos2.distance_to(wp) < 0.6:
		t = 0.6
		var start := world.nearest_node(o.pos2, true)
		var goal := world.nearest_node(target, true)
		var chain := RoadGraph.shortest(world.nodes, start.id, goal.id)
		wp = start.pos
		# Le point de chemin visible le plus avancé.
		for id: String in chain.slice(0, 4):
			if world.clear_path(o.pos2, world.nodes[id].pos, 0.3):
				wp = world.nodes[id].pos
		if o.pos2.distance_to(wp) < 0.6 and chain.size() > 1:
			wp = world.nodes[chain[1]].pos
	o.set_meta("wp", wp)
	o.set_meta("wp_t", t)
	return (wp - o.pos2).normalized()


## Arrestation : le joueur reste à portée d'un agent (à pied, ou dans une voiture arrêtée).
func _arrest(delta: float, player: Player, events: Array) -> void:
	var car := player.vehicle
	var near := false
	if player.alive and stars > 0 and (car == null or absf(car.speed) < 1.0):
		var at := car.pos2 if car else player.pos2
		var reach := RULES.ARREST_RANGE + (1.3 if car else 0.0)
		for o in officers():
			if o.state == Npc.State.CHASE and o.pos2.distance_to(at) < reach:
				near = true
				if arrest == 0.0:
					o.say(o.pick_line(LINES.arrest), 1.5, true)
				break
	arrest = arrest + delta if near else maxf(0.0, arrest - delta * 2.0)
	if arrest >= RULES.ARREST_TIME:
		arrest = 0.0
		events.append({"kind": "busted"})


# ————————————————————————— Voitures de police —————————————————————————

func _spawn_unit(player: Player, vehicles: Array[Vehicle]) -> void:
	# Seulement les bouts de route à bonne distance (la ville est grande : au hasard, on tomberait trop loin).
	var here := town(player)
	var near_edges := []
	for e: Array in roads.edges:
		var da: float = (roads.nodes[e[0]].pos as Vector2).distance_to(here)
		var db: float = (roads.nodes[e[1]].pos as Vector2).distance_to(here)
		if minf(da, db) <= SPAWN_MAX and maxf(da, db) >= SPAWN_MIN:
			near_edges.append(e)
	if near_edges.is_empty():
		return
	for k in 20:
		var e: Array = near_edges[rng.randi() % near_edges.size()]
		var a: Vector2 = roads.nodes[e[0]].pos
		var b: Vector2 = roads.nodes[e[1]].pos
		var p := a.lerp(b, rng.randf())
		var d := p.distance_to(here)
		if d < SPAWN_MIN or d > SPAWN_MAX or world.blocked(p, 1.2):
			continue
		if behind != Vector2.ZERO and (p - here).normalized().dot(behind) > -0.2:
			continue
		var free := true
		for o in vehicles:
			if o.pos2.distance_to(p) < 7.0:
				free = false
		if not free:
			continue
		var route := roads.route(p, here)
		var heading := (route[0] - p).angle() if route[0].distance_to(p) > 1.0 else (b - a).angle()
		var v: Vehicle = spawn_vehicle.call({
			"id": "p%d" % _next_car, "name": "la voiture de police", "kind": "police", "style": "police",
			"color": CAR_COLOR, "x": p.x, "y": p.y, "heading": rad_to_deg(heading),
		})
		_next_car += 1
		v.driver = Npc.LOOKS.officer(hash(v.id) % 5000, NpcManager.POLICE_LOOK)
		v.siren = true
		units.append({"v": v, "state": "drive", "aboard": 2, "crew": [], "route": route, "repath": 1.0, "stuck": 0.0, "reverse": 0.0})
		return


func _unit(u: Dictionary, delta: float, player: Player, vehicles: Array[Vehicle]) -> void:
	var v: Vehicle = u.v
	var here := town(player)
	if not is_instance_valid(v):
		units.erase(u)
		return
	u.crew = u.crew.filter(func(o): return is_instance_valid(o) and o.alive)
	if v.wrecked:
		if u.aboard > 0:
			_deploy(u)
		_abandon(u)
		return
	match u.state:
		"parked":
			v.ai_controls = {}
			v.siren = stars > 0
			if u.crew.is_empty() and u.aboard == 0:
				_abandon(u)
		"leave":
			v.siren = false
			if v.pos2.distance_to(here) > GONE_AWAY:
				units.erase(u)
				remove_vehicle.call(v)
				return
			u.repath -= delta
			if u.route.is_empty() and u.repath <= 0.0:
				u.repath = 2.0
				u.route = roads.route(v.pos2, _far_point(here))
			if u.route.is_empty():
				v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": false}
				return
			_follow(u, delta, vehicles, u.route.back(), 9.0)
		"drive":
			v.siren = true
			var car := player.vehicle
			var target := world.halls.street(last_known)
			if v.pos2.distance_to(player.pos2) < CAR_SIGHT and can_see(v.pos2, player.pos2):
				target = car.pos2 if car else player.pos2
			var d := v.pos2.distance_to(target)
			var slow_target := car == null or absf(car.speed) < 3.0
			if d < 10.0 and slow_target:
				_deploy(u)
				return
			u.repath -= delta
			if u.repath <= 0 or u.route.is_empty() and u.repath < 0.7:
				u.repath = 1.0
				u.route = roads.route(v.pos2, target)
			# Tout près et en vue : droit dessus.
			if d < 30.0 and world.clear_path(v.pos2, target, 1.0):
				u.route = [target]
			# On freine en arrivant (pas question d'emboutir un suspect arrêté).
			var cruise := clampf((d - 9.0) * 0.9, 2.5, 16.0) if slow_target else 16.0
			_follow(u, delta, vehicles, target, cruise)


## Conduite le long de la route calculée (gyrophare : on double par la gauche si quelqu'un gêne).
func _follow(u: Dictionary, delta: float, vehicles: Array[Vehicle], goal: Vector2, cruise: float) -> void:
	var v: Vehicle = u.v
	var route: Array = u.route
	while route.size() > 1 and v.pos2.distance_to(route[0]) < 5.0:
		route.pop_front()
	var aim: Vector2 = route[0] if not route.is_empty() else goal
	var diff := angle_difference(v.heading, (aim - v.pos2).angle())
	var target_v := maxf(cruise * 0.4, cruise - 7.0 * clampf(absf(diff) / 1.2, 0.0, 1.0))
	if route.size() > 1:
		var turn := absf(angle_difference((route[0] - v.pos2).angle(), (route[1] - route[0]).angle()))
		if turn > 0.6 and v.pos2.distance_to(route[0]) < 16.0:
			target_v = minf(target_v, 7.0)
	# Quelqu'un devant : on ralentit et on se décale.
	var bias := 0.0
	for o in vehicles:
		if o == v:
			continue
		var rel := o.pos2 - v.pos2
		var ahead := rel.dot(v.forward)
		var lat := rel.dot(Vector2(-v.forward.y, v.forward.x))
		if ahead > 0 and ahead < 11.0 and absf(lat) < 2.4:
			target_v = minf(target_v, 3.0 if ahead < 6.5 else 7.0)
			bias = -0.6 if lat >= 0 else 0.6
	var steer := clampf(diff * 2.2 + bias, -1.0, 1.0)
	if u.reverse > 0:
		u.reverse -= delta
		v.ai_controls = {"throttle": -0.8, "steer": -steer, "handbrake": false}
		return
	if absf(v.speed) < 0.5 and target_v > 2.0:
		u.stuck += delta
		if u.stuck > 1.5:
			u.stuck = 0.0
			u.reverse = 1.1
	else:
		u.stuck = 0.0
	var err := target_v - v.speed
	var throttle := clampf(err * 0.6, 0.15, 1.0) if err > 0 else clampf(err * 0.4, -1.0, 0.0)
	v.ai_controls = {"throttle": throttle, "steer": steer, "handbrake": false}


## Les agents descendent de la voiture (de chaque côté si possible).
func _deploy(u: Dictionary) -> void:
	var v: Vehicle = u.v
	v.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
	var left := v.left_side()
	var spots := [v.pos2 + left * 1.7, v.pos2 - left * 1.7, v.pos2 - v.forward * 2.6, v.pos2 + v.forward * 2.6]
	var placed := 0
	for s: Vector2 in spots:
		if placed >= u.aboard:
			break
		if world.blocked(s, 0.4):
			continue
		var o := _add_officer(s, true)
		o.state = Npc.State.CHASE
		o.facing = (s - v.pos2).angle()
		o.set_meta("unit", u)
		# Il sort par la portière la plus proche (étape 40, affichage : HandWork).
		o.set_meta("out_of", v)
		v.open_door(0 if (s - v.pos2).dot(left) > 0.0 else 1, true)
		u.crew.append(o)
		placed += 1
	u.aboard = 0
	u.state = "parked"
	v.driver = {}


## Un agent remonte dans sa voiture ; quand tout l'équipage est là, la voiture repart.
func _board(o: Npc, u: Dictionary) -> void:
	u.crew.erase(o)
	u.aboard += 1
	(u.v as Vehicle).open_door(0 if (u.v as Vehicle).to_local2(o.pos2).y < 0.0 else 1, true)
	npcs.npcs.erase(o)
	o.queue_free()
	if u.crew.is_empty():
		var v: Vehicle = u.v
		v.driver = Npc.LOOKS.officer(hash(v.id) % 5000, NpcManager.POLICE_LOOK)
		u.state = "drive"
		u.route = []
		u.repath = 0.0


## Bout de route le plus loin du joueur (pour repartir).
func _far_point(from: Vector2) -> Vector2:
	var best := from
	for id: String in roads.nodes:
		var p: Vector2 = roads.nodes[id].pos
		if p.distance_to(from) > best.distance_to(from):
			best = p
	return best


# ————————————————————————— Barrages, herses, hélicoptère (lot D) —————————————————————————

## Barrage devant la voiture du joueur : deux voitures de police en travers d'une route, entre 70 et
## 110 m devant lui, avec un agent chacune ; à 4 étoiles, une herse quelques mètres avant.
## Renvoie vrai s'il a été posé.
func spawn_roadblock(car: Vehicle, vehicles: Array[Vehicle]) -> bool:
	var fwd := car.forward * signf(car.speed if car.speed != 0.0 else 1.0)
	var near: float = RULES.ROADBLOCK_AHEAD[0]
	var far: float = RULES.ROADBLOCK_AHEAD[1]
	var best := {}
	var best_score := INF
	for e: Array in roads.edges:
		var a: Vector2 = roads.nodes[e[0]].pos
		var b: Vector2 = roads.nodes[e[1]].pos
		if a.distance_to(b) < 2.0:
			continue
		var p := a.lerp(b, 0.5)
		var to := p - car.pos2
		var d := to.length()
		if d < near or d > far:
			continue
		var along := to.normalized().dot(fwd)
		if along < 0.8:
			continue
		var score := (1.0 - along) * 50.0 + absf(d - (near + far) / 2.0)
		if score < best_score:
			best_score = score
			best = {"p": p, "dir": (b - a).normalized()}
	if best.is_empty():
		return false
	var p: Vector2 = best.p
	var dir: Vector2 = best.dir
	var n := Vector2(-dir.y, dir.x)
	for o in vehicles:
		if o.pos2.distance_to(p) < 6.0:
			return false
	var spots := [p + n * 2.4, p - n * 2.4] if not world.blocked(p + n * 2.4, 1.0) and not world.blocked(p - n * 2.4, 1.0) else [p]
	for at: Vector2 in spots:
		if world.blocked(at, 1.0):
			continue
		var v: Vehicle = spawn_vehicle.call({
			"id": "p%d" % _next_car, "name": "la voiture de police", "kind": "police", "style": "police",
			"color": CAR_COLOR, "x": at.x, "y": at.y, "heading": rad_to_deg(n.angle()),
		})
		_next_car += 1
		v.siren = true
		var u := {"v": v, "state": "parked", "aboard": 1, "crew": [], "route": [], "repath": 1.0, "stuck": 0.0, "reverse": 0.0, "roadblock": true}
		units.append(u)
		_deploy(u)
	if stars >= RULES.SPIKES_FROM:
		var side := signf((car.pos2 - p).dot(dir))
		var c := p + dir * side * RULES.SPIKES_BEFORE
		spikes.append({"a": c - n * 3.0, "b": c + n * 3.0, "t": 90.0})
	return true


## Herses : une voiture qui passe dessus a ses quatre pneus crevés (pas la police).
func _spikes(delta: float, vehicles: Array[Vehicle], events: Array) -> void:
	for sp in spikes.duplicate():
		sp.t -= delta
		if sp.t <= 0.0:
			spikes.erase(sp)
			continue
		for v in vehicles:
			if absf(v.speed) < 1.5 or v.kind == "police" or is_unit(v):
				continue
			if Geometry2D.get_closest_point_to_segment(v.pos2, sp.a, sp.b).distance_to(v.pos2) < 1.1 and not v.flat.all(func(f): return f):
				for i in 4:
					v.puncture(i)
				# (Pneus increvables d'une voiture préparée : elle passe sans rien sentir.)
				if v.flat[0]:
					events.append({"kind": "spiked", "v": v})


## L'hélicoptère voit ce point : assez près (au sol), pas dans un intérieur, pas dans la fumée.
func heli_sees(target: Vector2) -> bool:
	if heli.is_empty() or heli.state != "chase" or heli.get("demo", false):
		return false
	if (heli.pos as Vector2).distance_to(target) > RULES.HELI_SIGHT:
		return false
	return world.interior_at(target) == null and not smoke.inside(target)


func _heli(delta: float, player: Player, events: Array) -> void:
	var target := town(player)
	if heli.is_empty():
		if stars < RULES.HELI_FROM:
			return
		var from := target + Vector2.from_angle(rng.randf() * TAU) * 140.0
		heli = {"pos": from, "vel": Vector2.ZERO, "alt": RULES.HELI_ALT, "state": "chase", "sees": false, "gun": 2.0, "angle": 0.0}
		events.append({"kind": "heli"})
		return
	if stars < RULES.HELI_FROM and heli.state == "chase" and not heli.get("demo", false):
		heli.state = "leave"
	var pos: Vector2 = heli.pos
	var goal: Vector2
	var top: float = RULES.HELI_SPEED
	if heli.state == "leave":
		goal = pos + (pos - target).normalized() * 50.0
		top *= 1.4
		if pos.distance_to(target) > 200.0:
			heli = {}
			return
	else:
		# Il tourne autour de l'endroit où il pense trouver le joueur.
		heli.angle = float(heli.angle) + delta * 0.35
		var aim_at := target if heli.sees else world.halls.street(last_known)
		# Petit cercle (5 m) : il reste dans le champ de la caméra.
		goal = aim_at + Vector2.from_angle(heli.angle) * 5.0
		if heli.get("demo", false):
			# Commande d'essai : il reste à côté du joueur (pour la photo).
			goal = target + Vector2(4, -2)
	var want := (goal - pos).limit_length(top)
	if pos.distance_to(goal) < 15.0:
		want *= pos.distance_to(goal) / 15.0
	heli.vel = (heli.vel as Vector2).lerp(want, 1.0 - exp(-1.2 * delta))
	heli.pos = pos + heli.vel * delta
	# À 5 étoiles, un tireur à bord.
	heli.gun = float(heli.gun) - delta
	if heli.state == "chase" and stars >= 5 and heli.sees and heli.gun <= 0.0 and player.alive and ViewFrame.holds(target, heli.pos):
		var hs: Dictionary = RULES.HELI_SNIPER
		heli.gun = float(hs.cooldown) * (0.8 + rng.randf() * 0.4)
		var car := player.vehicle
		var hit: bool = rng.randf() < float(hs.chance) * (1.0 if car else player.exposure(heli.pos))
		if hit:
			if car:
				car.shot(float(hs.car_damage))
			else:
				player.hurt(float(hs.damage))
		var miss := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 3.0
		events.append({"kind": "shot", "from": heli.pos, "to": target if hit else target + miss, "hit": hit and car == null, "height": float(heli.alt)})
