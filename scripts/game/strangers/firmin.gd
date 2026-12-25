extends StrangerTale
## Firmin, berger. 1. Ramener cinq brebis égarées. 2. Chasser des voleurs la nuit. 3. La transhumance, la houlette à la main.

const FOLD := Vector2(771.0, -783.0)
const HOME := 7.5
const LOST := [Vector2(735, -752), Vector2(812, -748), Vector2(822, -806), Vector2(738, -812), Vector2(786, -728)]
## Le chemin du pré d'en haut.
const TRAIL := [Vector2(771, -770), Vector2(744, -786), Vector2(722, -806), Vector2(728, -834), Vector2(708, -868), Vector2(676, -892), Vector2(640, -902)]
const NEED := 10
const FLOCK := 12

var _flock: Array[Dictionary] = []
var _van: Vehicle
var _pilot: RoutePilot
var _thieves: Array[Npc] = []
var _loaded := 0
var _whistle := 0.0
## Les pas du joueur : le chemin que suit le troupeau.
var _steps: Array[Vector2] = []


func begin() -> bool:
	match chapter:
		0:
			for q: Vector2 in LOST:
				var a: Dictionary = g.farm_side.country.stray(solid(q + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))))
				a.home = false
				a.roam = a.pos
				_flock.append(a)
			go("herd")
		1:
			for i in 6:
				var a: Dictionary = g.farm_side.country.stray(solid(FOLD + Vector2.from_angle(i * TAU / 6.0) * 3.4))
				a.roam = a.pos
				_flock.append(a)
			go("wait")
		2:
			for i in FLOCK:
				var a: Dictionary = g.farm_side.country.stray(solid(FOLD + Vector2(-3.5 + (i % 4) * 1.9, 1.0 + (i / 4) * 1.7)))
				a.stop = rng.randf_range(9.0, 24.0)
				a.idle = 0.0
				_flock.append(a)
			if host:
				host.model.hands().begin("give")
				p.model.hands().begin("receive")
			go("lead")
	return true


func update(delta: float) -> void:
	_whistle = maxf(0.0, _whistle - delta)
	match chapter:
		0: _herd(delta)
		1: _thieves_night(delta)
		2: _walk(delta)


# ————————————————————————— 1. Les égarées —————————————————————————

func _herd(delta: float) -> void:
	var home := 0
	var nearest := INF
	goal = StrangersSide.spot(who)
	for a in _flock:
		var q: Vector2 = a.pos
		if a.home:
			home += 1
			g.farm_side.country.drive_beast(a, a.roam, 0.7 if q.distance_to(a.roam) > 0.8 else 0.0, delta)
			continue
		var d := q.distance_to(p.pos2)
		if d < nearest:
			nearest = d
			goal = q
		if d < 6.0:
			# Elle s'éloigne de lui, en gardant un œil sur le bercail.
			var away := (q - p.pos2).normalized()
			var toward := (FOLD - q).normalized()
			var way := (away + toward * 0.35 * maxf(0.0, away.dot(toward))).normalized()
			var run := 4.6 if p.vel2.length() > 7.4 or d < 2.6 else 2.4
			g.farm_side.country.drive_beast(a, q + way * 4.0, run, delta)
			a.roam = q
			if rng.randf() < delta * 0.35:
				g.city_audio.play_at("bleat", q, -8.0, p.pos2, 40.0)
		else:
			if rng.randf() < delta * 0.12:
				a.roam = q + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 3.0)
			g.farm_side.country.drive_beast(a, a.roam, 0.5, delta)
		if q.distance_to(FOLD) < HOME:
			a.home = true
			a.roam = FOLD + Vector2.from_angle(home * 1.9) * 2.6
			g.city_audio.play_at("bleat", q, -4.0, p.pos2, 60.0)
			g.effects.twinkle(q, g._ground_at(q))
			g.hud.toast("Au bercail : %d sur %d" % [home + 1, _flock.size()], 1.8)
	# Un peu d'aide : la plus proche du joueur est montrée, sauf quand il est déjà derrière elle.
	if nearest < 5.0:
		goal = FOLD
	if home == _flock.size():
		goal = host.pos2 if host else FOLD
		if p.vehicle == null and p.pos2.distance_to(goal) < 5.0:
			win()


# ————————————————————————— 2. Les voleurs —————————————————————————

func _thieves_night(delta: float) -> void:
	for a in _flock:
		if not a.get("held", false):
			g.farm_side.country.drive_beast(a, a.roam, 0.6 if (a.pos as Vector2).distance_to(a.roam) > 1.0 else 0.0, delta)
	match phase:
		"wait":
			goal = FOLD if p.pos2.distance_to(FOLD) > 26.0 else Vector2.INF
			if pt > 6.0 and p.pos2.distance_to(FOLD) < 34.0 and _bring_van():
				if host:
					say(host, "Tu entends ? Un moteur, phares éteints. C'est eux.", 3.6)
				go("coming")
		"coming":
			if not is_instance_valid(_van) or _van.wrecked:
				lose("La camionnette est en feu, et les brebis ont fui.") if _loaded == 0 and not is_instance_valid(_van) else go("raid")
				return
			_van.ai_controls = _pilot.think(delta, _van, RoutePilot.around(_van, g.vehicles, [], p))
			if _pilot.arrived or pt > 26.0:
				_van.ai_controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true}
				if absf(_van.speed) < 0.4:
					for i in 2:
						var q: Vector2 = solid(_van.pos2 + _van.left_side() * (1.5 if i == 0 else -1.5) + _van.forward * 0.6)
						var n := actor(q, look("m", "young", ["hoodie", "jacket", "tee", "tank"]), "Voleur de moutons")
						n.set_meta("outlaw", true)
						n.brave = true
						_thieves.append(n)
					_van.driver = {}
					g.city_audio.play_at("car_door_open", _van.pos2, -4.0, p.pos2, 50.0)
					go("raid")
		"raid":
			_raid(delta)


func _bring_van() -> bool:
	# Par le chemin de terre, au sud, hors de vue.
	var from := Vector2(772, -716)
	if ViewFrame.shows(from):
		return false
	_van = g._add_vehicle({"id": "thieves", "style": "camionnette", "x": from.x, "y": from.y, "heading": -90, "color": "#5b5f58", "kind": "scene"})
	cars.append(_van)
	_van.driver = look("m", "young")
	_pilot = RoutePilot.new()
	_pilot.cruise = 8.0
	_pilot.set_path([from, Vector2(772, -740), Vector2(771, -762), Vector2(768, -768)])
	return true


func _raid(delta: float) -> void:
	var up := 0
	for n in _thieves:
		if not is_instance_valid(n) or not n.alive or n.state in [Npc.State.FIGHT, Npc.State.KNOCKED, Npc.State.FLEE]:
			_let_go(n)
			if is_instance_valid(n) and n.alive and n.state == Npc.State.FIGHT:
				up += 1
				if n.health < 70.0:
					g.npcs._flee(n, p.pos2, ["Laisse tomber, on se tire !", "C'est un fou, ce berger !"], 9.0)
			continue
		up += 1
		var held: Variant = n.get_meta("sheep") if n.has_meta("sheep") else null
		if held == null:
			var best: Variant = null
			for a in _flock:
				if not a.get("held", false) and not a.get("in", false) and (best == null or (a.pos as Vector2).distance_to(n.pos2) < (best.pos as Vector2).distance_to(n.pos2)):
					best = a
			if best == null:
				continue
			goal = n.pos2
			if step(n, best.pos, 3.6, delta, 1.1):
				best.held = true
				n.set_meta("sheep", best)
				n.set_meta("lift", 0.0)
				n.model.hands().begin("stoop", here(best.pos, 0.4))
				g.city_audio.play_at("bleat", best.pos, -2.0, p.pos2, 60.0)
		else:
			n.set_meta("lift", float(n.get_meta("lift", 0.0)) + delta)
			if float(n.get_meta("lift")) < 0.8:
				still(n, delta)
				continue
			goal = n.pos2
			var boot := _van.pos2 - _van.forward * (float(_van.spec.length) / 2.0 + 0.9)
			if step(n, boot, 2.5, delta, 0.9):
				held.held = true
				held["in"] = true
				(g.farm_side.country.animals as Array).erase(held)
				n.set_meta("sheep", null)
				n.remove_meta("sheep")
				_loaded += 1
				_van.model.pop_boot()
				g.hud.toast("Ils en ont chargé %d !" % _loaded, 2.0)
				if _loaded >= 3:
					lose("Ils sont repartis avec trois brebis.")
					return
	if up == 0 and pt > 1.0:
		# Les bêtes chargées redescendent.
		goal = host.pos2 if host else FOLD
		if not has_meta("free"):
			set_meta("free", true)
			g.hud.toast("Ils ont détalé, et la camionnette est restée. Va voir Firmin.", 3.0)
			for a in _flock:
				if a.get("in", false):
					a["in"] = false
					a.held = false
					a.pos = solid(_van.pos2 - _van.forward * 4.0)
					(g.farm_side.country.animals as Array).append(a)
		if p.vehicle == null and p.pos2.distance_to(goal) < 5.0:
			win()


func _let_go(n: Variant) -> void:
	if not is_instance_valid(n) or not (n as Npc).has_meta("sheep"):
		return
	var a: Dictionary = n.get_meta("sheep")
	a.held = false
	a.pos = solid((n as Npc).pos2 + Vector2(0.8, 0.4))
	a.roam = FOLD + Vector2.from_angle(rng.randf() * TAU) * 3.0
	n.remove_meta("sheep")
	g.city_audio.play_at("bleat", a.pos, -2.0, p.pos2, 60.0)


func strike(from: Vector2, _facing: float) -> void:
	if phase == "raid":
		for n in _thieves:
			if calm(n) and n.pos2.distance_to(from) < 6.0:
				_let_go(n)
				n.provoked = true
				n.threat = p.pos2
				n.state = Npc.State.FIGHT
				n.timer = 16.0


# ————————————————————————— 3. La transhumance —————————————————————————

func _walk(delta: float) -> void:
	if p.vehicle == null and p.weapon == "fists" and not p.model.keep_prop:
		hold_in(p.model, "m_crook_0")
	p.model.hands().work = ""
	var end: Vector2 = TRAIL[-1]
	goal = end
	for q: Vector2 in TRAIL:
		if int(get_meta("leg", 0)) < TRAIL.size() - 1 and q == TRAIL[int(get_meta("leg", 0))] and p.pos2.distance_to(q) < 9.0:
			set_meta("leg", int(get_meta("leg", 0)) + 1)
	goal = TRAIL[int(get_meta("leg", 0))]
	if _steps.is_empty() or p.pos2.distance_to(_steps[-1]) > 1.6:
		_steps.append(p.pos2)
	var close := 0
	var heart := Vector2.ZERO
	for a in _flock:
		heart += a.pos
	heart /= _flock.size()
	for i in _flock.size():
		var a := _flock[i]
		var q: Vector2 = a.pos
		var d := q.distance_to(p.pos2)
		if d < 22.0:
			close += 1
		a.stop -= delta
		if a.idle > 0.0:
			# Elle broute : elle n'écoute plus que le sifflet.
			a.idle -= delta
			g.farm_side.country.drive_beast(a, a.roam, 0.4 if q.distance_to(a.roam) > 0.6 else 0.0, delta)
			continue
		if a.stop <= 0.0 and q.distance_to(end) > 14.0:
			a.idle = rng.randf_range(16.0, 26.0)
			a.stop = a.idle + rng.randf_range(14.0, 34.0)
			a.roam = q + Vector2.from_angle(rng.randf() * TAU) * 1.5
			continue
		# Derrière lui, en grappe, sans le bousculer.
		var back := p.pos2 - Vector2.from_angle(p.facing) * (2.6 + (i / 3) * 1.25) + Vector2.from_angle(p.facing).orthogonal() * ((i % 3) - 1) * 1.35
		var gap := q.distance_to(back)
		var pace := clampf(gap * 0.75, 0.0, 6.9) if d < 34.0 else 0.0
		# Un muret entre eux : elle repasse par où il est passé.
		a.look = float(a.get("look", 0.1 * i)) - delta
		if a.look <= 0.0:
			a.look = 0.45
			a.by = Vector2.INF
			if gap > 3.0 and not g.world.clear_path(q, back, 0.35):
				for k in range(_steps.size() - 1, maxi(-1, _steps.size() - 40), -1):
					if g.world.clear_path(q, _steps[k], 0.35):
						a.by = _steps[k]
						break
		if a.get("by", Vector2.INF) != Vector2.INF:
			back = a.by
		g.farm_side.country.drive_beast(a, back, pace if gap > 0.9 else 0.0, delta)
		if rng.randf() < delta * 0.03:
			g.city_audio.play_at("bleat", q, -12.0, p.pos2, 40.0)
	set_meta("close", close)
	if p.pos2.distance_to(end) < 10.0 and p.vehicle == null:
		var there := _flock.filter(func(a: Dictionary) -> bool: return (a.pos as Vector2).distance_to(end) < 26.0).size()
		if there >= NEED:
			for a in _flock:
				a.erase("led")
				a.goal = a.pos
				a.herd = 1
			g.hud.toast("%d brebis au pré d'en haut !" % there, 3.0)
			go("home")
		elif fmod(pt, 5.0) < delta:
			g.hud.toast("Il en manque %d. Retourne les siffler." % (NEED - there), 2.4)
	elif phase == "lead" and close == 0 and pt > 20.0 and heart.distance_to(p.pos2) > 70.0:
		lose("Le troupeau est resté derrière.")


func _blow() -> void:
	_whistle = 1.2
	p.model.hands().begin("salute")
	g.city_audio.play_at("whistle", p.pos2, -6.0, p.pos2, 60.0)
	for a in _flock:
		if (a.pos as Vector2).distance_to(p.pos2) < 38.0 and a.get("idle", 0.0) > 0.0:
			a.idle = 0.0
			a.stop = rng.randf_range(12.0, 30.0)


# ————————————————————————— Commun —————————————————————————

func context() -> Array:
	if chapter == 2 and phase == "lead" and free_hands() and _whistle <= 0.0:
		for a in _flock:
			if a.idle > 0.0 and (a.pos as Vector2).distance_to(p.pos2) < 38.0 and (a.pos as Vector2).distance_to(p.pos2) > 5.0:
				return ["Siffler", "Siffler les brebis"]
	return []


func action() -> void:
	_blow()


func draw(delta: float) -> void:
	super.draw(delta)
	if chapter == 2 and phase == "home":
		hold_in(p.model, "")
		win()
	# Une bête sur les épaules du voleur : elle quitte le sol avec lui.
	for n in _thieves:
		if not is_instance_valid(n):
			continue
		if n.has_meta("sheep"):
			var a: Dictionary = n.get_meta("sheep")
			var u := smoothstep(0.25, 0.8, float(n.get_meta("lift", 0.0)))
			a.pos = n.pos2 + Vector2.from_angle(n.facing) * lerpf(1.0, 0.42, u)
			a.facing = n.facing + PI / 2.0
			a.speed = 0.0
			a.up = 0.75 * u
			n.model.pose = "carry" if u > 0.3 else ""
		elif n.model.pose == "carry":
			n.model.pose = ""


func status() -> String:
	match chapter:
		0:
			var home := _flock.filter(func(a: Dictionary) -> bool: return a.home).size()
			return "Pousse les brebis vers le bercail : %d sur %d" % [home, _flock.size()] if home < _flock.size() else "Retourne voir Firmin"
		1:
			return {"wait": "Monte la garde près du bercail", "coming": "Ils arrivent…", "raid": "Chasse les voleurs !" if not has_meta("free") else "Va voir Firmin"}.get(phase, "")
	return "Marche vers le pré d'en haut : %d brebis te suivent (il en faut %d)" % [int(get_meta("close", 0)), NEED] if phase == "lead" else ""


func gone() -> void:
	super.gone()
	for a in _flock:
		if a.has("led"):
			# Elles rejoignent le troupeau du coin.
			a.erase("led")
			a.erase("up")
			a.herd = 0
			a.t = 2.0
