class_name Infiltration
extends RefCounted
## L'INFILTRATION des banques (étape 41, lot D). Heists garde les règles d'un casse (serrures, coffre, alarme, butin) ;
## ici, tout ce qui permet d'entrer sans bruit dans les grandes salles (data/banks.gd) :
##   - des employés qui vont et viennent avec leur badge : on se glisse derrière eux avant que la porte se referme, ou on
##     leur prend le badge par derrière ; surpris là où l'on n'a rien à faire, on est d'abord prié de ressortir ;
##   - une tenue d'employé au vestiaire : on passe inaperçu tant qu'on ne fait rien de louche ;
##   - le poste de sécurité : sans personne devant les écrans, les caméras ne donnent plus l'alarme ;
##   - l'ordinateur du directeur, quand il va boire son café : le code du coffre ;
##   - le local technique : l'alarme et les faisceaux se débranchent ; une échelle descend aux égouts, vers la rue ;
##   - la charge explosive, pour les pressés.
## Pas d'affichage ici (HeistView, HallSide).

const DATA := preload("res://data/heists.gd")
const BANKS := preload("res://data/banks.gd")
const DOORS := ["staff_door", "guard_door", "tech_door", "sas_door"]
const LINES := {
	"out": ["Vous n'avez rien à faire ici ! Sortez !", "C'est réservé au personnel. Dehors !", "Hé ! Le public, c'est de l'autre côté !"],
	"cower": ["Ne tirez pas !", "Je ne dirai rien, promis !", "Prenez tout, mais laissez-moi !"],
	"tell": ["À l'aide ! On nous braque !", "Appelez la police, vite !"],
	"body": ["Oh ! Il est par terre ! À l'aide !", "Mais… qu'est-ce qu'il lui est arrivé ?"],
	"theft": ["Hé ! Mon badge !", "On vient de me fouiller !"],
	"colleague": ["Vous êtes nouveau, vous ?", "Je ne vous ai jamais vu ici…"],
	"vault": ["Le coffre… il est ouvert !"],
}

var h: Heists


func _init(heists: Heists) -> void:
	h = heists


## Ce lieu a-t-il une grande salle avec du personnel ?
static func grand(site: Dictionary) -> bool:
	return site.h.has("lockers")


## Ce qu'un casse a de plus dans une grande salle.
static func fresh() -> Dictionary:
	return {"staff": [], "public": [], "watcher": null, "unlocked": {}, "held": {}, "cams_off": false, "mute": false, "code": false, "hatch": false,
		"asked": -1.0, "siege": 0.0, "warned": false, "charge": -1.0, "beeps": 0}


func point(site: Dictionary, key: String) -> Vector2:
	return site.origin + Heists._v(site.h[key]) if site.h.has(key) else Vector2.INF


## Le joueur porte la tenue de la maison et ne fait rien de travers.
func passes(player: Player) -> bool:
	return player.disguise == "bank" and player.weapon == "fists" and not player.mask_on and player.carrying == ""


# ————————————————————————— Le personnel —————————————————————————

func hire(site: Dictionary) -> void:
	if not grand(site):
		return
	if site.open:
		for i in (site.h.staff as Array).size():
			var d: Dictionary = site.h.staff[i]
			h._next_id += 1
			var r := RandomNumberGenerator.new()
			r.seed = absi(String(site.id).hash()) + i * 131
			var n := Npc.new(h._next_id, site.origin + Heists._v(d.at), "", "Employé de banque", Npc.LOOKS.member(r, BANKS.uniform(String(site.id))))
			n.set_meta("heist_guard", site.id)
			n.set_meta("clerk", d)
			n.set_meta("leg", 0)
			if d.get("badge", false):
				n.set_meta("badge", true)
			n.facing = deg_to_rad(float(d.face))
			n.state = Npc.State.WALK
			n.walk_speed = 1.4
			h.npcs.npcs.append(n)
			h.npcs.add_child(n)
			site.staff.append(n)
		for d: Dictionary in site.h.public:
			h._next_id += 1
			var n := Npc.new(h._next_id, site.origin + Heists._v(d.at), "", "Client")
			n.set_meta("heist_guard", site.id)
			n.set_meta("visitor", d)
			n.set_meta("leg", 0)
			n.look.phone = d.act == "phone"
			n.facing = deg_to_rad(float(d.face))
			n.state = Npc.State.WALK
			h.npcs.npcs.append(n)
			h.npcs.add_child(n)
			site.public.append(n)
	if int(site.level) >= 2:
		var w := h._guard(site, point(site, "monitors"), 270.0, false)
		w.set_meta("watcher", true)
		w.set_meta("badge", true)
		site.watcher = w
		site.guards.append(w)


func dismiss(site: Dictionary) -> void:
	for n in site.staff + site.public:
		if is_instance_valid(n):
			h.npcs.npcs.erase(n)
			(n as Npc).queue_free()
	site.staff = []
	site.public = []
	site.watcher = null


func reset(site: Dictionary) -> void:
	var clean := fresh()
	clean.staff = site.staff
	clean.public = site.public
	clean.watcher = site.watcher
	site.merge(clean, true)


static func _up(n) -> bool:
	return n != null and is_instance_valid(n) and (n as Npc).alive and (n as Npc).visible and not (n as Npc).state in [Npc.State.KNOCKED, Npc.State.DEAD]


## Quelqu'un regarde-t-il les écrans ? Sinon les caméras tournent pour rien.
func watched(site: Dictionary) -> bool:
	if site.cams_off:
		return false
	return not grand(site) or int(site.level) < 2 or _up(site.watcher)


func update(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	if not grand(site):
		return
	_doors(site, delta, player, here)
	_charge(site, delta, player, here, events)
	for n in site.staff:
		if is_instance_valid(n) and n.alive:
			_clerk(site, n, delta, player, here, events)
	for n in site.public:
		if _up(n):
			_visitor(site, n, delta, player, here)
	if _up(site.director) and site.open and site.director_t < 0.0 and not site.alarm and not (site.director as Npc).has_meta("fright"):
		_boss(site, delta, player)
	# Tenus en respect trop longtemps : l'un d'eux trouve le bouton sous le comptoir.
	if site.open and not site.alarm and not site.mute and here and player.weapon != "fists" and site.staff.any(func(n) -> bool: return _up(n) and (n as Npc).has_meta("cowed")):
		site.siege = float(site.siege) + delta
		if site.siege > DATA.SIEGE:
			h._alarm(site, player, events, "Un guichetier a réussi à appuyer sur l'alarme silencieuse !")
	# Prié de sortir : le compte tourne tant qu'il traîne derrière.
	if site.asked > 0.0 and not site.alarm:
		if here and h.off_limits(site, player.pos2):
			site.asked = float(site.asked) - delta
			if site.asked <= 0.0:
				h._alarm(site, player, events, "Tu n'es pas ressorti : ils ont prévenu les gardes !")
		else:
			site.asked = -1.0


## La jauge est pleine parce qu'un employé, le directeur ou un garde nous a vus là où l'on n'a rien à faire. La première
## fois, sans arme, sans masque et les mains vides, on est seulement prié de ressortir. Vrai : pas d'alarme pour l'instant.
func ask_out(site: Dictionary, by: String, player: Player, events: Array) -> bool:
	if not grand(site) or not site.open or not by in ["staff", "desk", "guard"] or site.warned or player.mask_on or player.weapon != "fists" or not h.work.is_empty():
		return false
	site.warned = true
	site.asked = DATA.ASK_TIME
	site.heat = 0.35
	var best: Npc = null
	for n in site.staff + site.guards + [site.director]:
		if _up(n) and (best == null or (n as Npc).pos2.distance_to(player.pos2) < best.pos2.distance_to(player.pos2)):
			best = n
	if best:
		best.facing = (player.pos2 - best.pos2).angle()
		best.set_meta("scold", 1.4)
		best.say(best.pick_line(LINES.out), 2.4, true)
	events.append({"kind": "toast", "text": "Repéré ! Retourne dans le hall avant qu'ils appellent les gardes (%d s)." % int(DATA.ASK_TIME), "time": 3.0})
	return true


## Une alarme ou une explosion : tout le monde sursaute. Le public se rue dehors, les employés courent se cacher, le
## guichetier plonge derrière son comptoir, le directeur sous son bureau, les gardes accourent. (NpcManager.fright)
func panic(site: Dictionary, why: String, at: Vector2) -> void:
	if not site.open or not h.world.halls.together(at, site.origin + Vector2(1, 1)):
		return
	var fright := h.npcs.fright
	var door: Vector2 = h.world.halls.hall(at).get("landing", Vector2.INF)
	if why == "blast":
		fright.thrown(site.staff + site.public + site.guards + [site.director], at)
	for n in site.public:
		fright.start(n, why, at, door)
	for n in site.staff:
		fright.start(n, why, at)
	if _up(site.director) and site.director_t < 0.0:
		fright.start(site.director, why, at, Vector2.INF, true)
	h.npcs.shop_life.scare(site.it, why, at)


## Un client de la banque : il attend, retire de l'argent, regarde son téléphone. Sous la menace, il ne bouge plus.
func _visitor(site: Dictionary, n: Npc, delta: float, player: Player, here: bool) -> void:
	if n.has_meta("fright"):
		return
	var hands := n.model.hands()
	n.state = Npc.State.WALK
	if n.provoked or here and player.alive and player.weapon != "fists" and n.pos2.distance_to(player.pos2) < DATA.AWE and h._sees(n, player.pos2, DATA.AWE):
		if not n.has_meta("cowed"):
			n.say(n.pick_line(LINES.cower), 2.0, true)
		n.set_meta("cowed", h._time)
		n.provoked = false
	if n.has_meta("cowed"):
		n.vel2 = Vector2.ZERO
		n.set_meta("mood", "fear")
		hands.work = "cower"
		if h._time - float(n.get_meta("cowed")) > DATA.COWED:
			n.remove_meta("cowed")
			n.remove_meta("mood")
			hands.work = ""
		return
	var d: Dictionary = n.get_meta("visitor")
	if d.has("path"):
		_route(site, n, d.path, delta, 1.3)
	else:
		hands.work = "type" if _settle(n, site.origin + Heists._v(d.at), deg_to_rad(float(d.face)), delta) and d.act == "type" else ""


func _clerk(site: Dictionary, n: Npc, delta: float, player: Player, here: bool, events: Array) -> void:
	if n.has_meta("fright"):
		return
	var hands := n.model.hands()
	if n.state == Npc.State.KNOCKED:
		hands.work = ""
		n.remove_meta("seated")
		n.remove_meta("hands_up")
		return
	if n.state != Npc.State.WORK:
		n.state = Npc.State.WALK
	var armed: bool = here and player.alive and player.weapon != "fists" and n.pos2.distance_to(player.pos2) < DATA.AWE and h._sees(n, player.pos2, DATA.AWE)
	if armed or site.alarm or n.provoked:
		# Sous la menace : accroupi, mains sur la tête. Laissé seul trop longtemps, il donne l'alarme.
		if not n.has_meta("cowed"):
			n.say(n.pick_line(LINES.cower), 2.0, true)
		if armed or not n.has_meta("cowed"):
			n.set_meta("cowed", h._time)
		n.provoked = false
		n.set_meta("mood", "fear")
		n.state = Npc.State.WORK
		n.vel2 = Vector2.ZERO
		n.remove_meta("seated")
		hands.work = "cower"
		return
	if n.has_meta("cowed"):
		if h._time - float(n.get_meta("cowed")) > DATA.COWED:
			n.remove_meta("cowed")
			n.remove_meta("mood")
			n.state = Npc.State.WALK
			n.say(n.pick_line(LINES.tell), 2.4, true)
			h._alarm(site, player, events, "Tu l'as laissé sans surveillance : il a donné l'alarme !")
		return
	n.state = Npc.State.WALK
	_eyes(site, n, delta, player, here, events)
	if n.has_meta("scold"):
		_hold(n, delta)
		return
	var d: Dictionary = n.get_meta("clerk")
	if not d.has("path"):
		var there := _settle(n, site.origin + Heists._v(d.at), deg_to_rad(float(d.face)), delta)
		_at_desk(n, there, String(d.act) == "desk")
		return
	_route(site, n, d.path, delta, 1.4)


## À sa place : au clavier, debout au guichet ou assis à son bureau.
static func _at_desk(n: Npc, there: bool, seated: bool) -> void:
	n.model.hands().work = "type" if there else ""
	if there and seated:
		n.set_meta("seated", true)
	elif n.has_meta("seated"):
		n.remove_meta("seated")


## Il s'arrête et gronde, puis reprend.
func _hold(n: Npc, delta: float) -> void:
	n.vel2 = Vector2.ZERO
	var left := float(n.get_meta("scold")) - delta
	if left <= 0.0:
		n.remove_meta("scold")
	else:
		n.set_meta("scold", left)


func _settle(n: Npc, at: Vector2, cap: float, delta: float) -> bool:
	if n.pos2.distance_to(at) > 0.3:
		h._walk(n, h.world.halls.toward(n.pos2, at), n.walk_speed, delta)
		return false
	n.vel2 = n.vel2.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))
	n.facing = rotate_toward(n.facing, cap, 5.0 * delta)
	return true


## Un trajet [[u, v, attente, cap]…] parcouru en boucle.
func _route(site: Dictionary, n: Npc, path: Array, delta: float, speed: float) -> void:
	var leg: int = int(n.get_meta("leg", 0)) % path.size()
	var stop: Array = path[leg]
	n.walk_speed = speed
	if _settle(n, site.origin + Vector2(stop[0], stop[1]), deg_to_rad(float(stop[3])), delta):
		var t := float(n.get_meta("stay", 0.0)) + delta
		if t >= float(stop[2]):
			t = 0.0
			n.set_meta("leg", (leg + 1) % path.size())
		n.set_meta("stay", t)


## Le directeur : à son bureau, puis au café du personnel, et ainsi de suite.
func _boss(site: Dictionary, delta: float, _player: Player) -> void:
	var dir: Npc = site.director
	if dir.has_meta("scold"):
		_hold(dir, delta)
		return
	if site.h.has("boss"):
		_route(site, dir, site.h.boss, delta, 1.25)
	var at_desk: bool = dir.pos2.distance_to(point(site, "director")) < 0.5
	_at_desk(dir, at_desk, true)


## Ce que voient les employés : un inconnu derrière les guichets, quelqu'un à terre, le coffre ouvert.
func _eyes(site: Dictionary, n: Npc, delta: float, player: Player, here: bool, events: Array) -> void:
	if site.alarm or not site.open:
		return
	for o in site.guards + site.staff + site.public:
		if o != n and is_instance_valid(o) and (o as Npc).state == Npc.State.KNOCKED and h._sees(n, (o as Npc).pos2, 6.0, 1.2):
			n.set_meta("found", float(n.get_meta("found", 0.0)) + delta)
			if float(n.get_meta("found")) > 1.2:
				n.say(n.pick_line(LINES.body), 2.2, true)
				h._alarm(site, player, events, "Un employé a trouvé quelqu'un à terre : il donne l'alarme !")
			return
	n.set_meta("found", 0.0)
	var vault := h.door_rect(site, "vault_door").get_center()
	if h.door_open(site, "vault_door") and not site.empty and h._sees(n, vault, 5.0, 1.0):
		h._spotted(site, "vault", 0.0, 2.0, delta, player, events)
		return
	if not here or not player.alive or not h.off_limits(site, player.pos2) or not h._sees(n, player.pos2, DATA.STAFF_SIGHT, 1.15):
		return
	var d := n.pos2.distance_to(player.pos2)
	if passes(player) and h.work.is_empty():
		return
	var shady: bool = not h.work.is_empty() and not h.work.get("calm", false)
	h._spotted(site, "staff", 1.0 - d / DATA.STAFF_SIGHT, float(site.lv.spot) * (1.0 if shady else 1.5), delta, player, events)


## Le garde de jour (Heists._watch) et celui des écrans : ce qu'ils pensent de quelqu'un derrière les guichets.
func guard_eyes(site: Dictionary, g: Npc, delta: float, player: Player, here: bool, events: Array) -> void:
	if not grand(site) or not here or not player.alive or site.alarm or not h.off_limits(site, player.pos2) or not h._sees(g, player.pos2, DATA.STAFF_SIGHT, 1.0):
		return
	var d := g.pos2.distance_to(player.pos2)
	if site.open and passes(player) and h.work.is_empty():
		# En tenue, il faut qu'il le dévisage de près, et longtemps.
		if d < DATA.CLOSE_LOOK:
			if site.heat < 0.05:
				g.say(g.pick_line(LINES.colleague), 1.8, true)
			h._spotted(site, "guard", 0.0, DATA.CLOSE_TIME, delta, player, events)
		return
	h._spotted(site, "guard", 1.0 - d / DATA.STAFF_SIGHT, float(site.lv.spot), delta, player, events)


## Le garde des écrans : tourné vers eux, de jour comme de nuit ; un bruit tout proche le fait sortir voir.
func watcher(site: Dictionary, g: Npc, delta: float, player: Player, here: bool, events: Array) -> void:
	var post := point(site, "monitors")
	var to := post
	if site.noise.has("pos") and g.pos2.distance_to(site.noise.pos) < DATA.WATCHER_HEARS:
		if not g.has_meta("heard"):
			g.set_meta("heard", true)
			g.say(g.pick_line(Heists.LINES.hear), 2.0, true)
		to = site.noise.pos
	elif g.has_meta("heard"):
		g.remove_meta("heard")
	if to == post:
		g.walk_speed = 1.4
		_settle(g, post, -PI / 2.0, delta)
	elif g.pos2.distance_to(to) > 1.2:
		h._walk(g, h.world.halls.toward(g.pos2, to), 2.0, delta)
	else:
		g.vel2 = Vector2.ZERO
		g.facing += sin(h._time * 1.6) * delta * 1.2
	guard_eyes(site, g, delta, player, here, events)


# ————————————————————————— Portes —————————————————————————

## Un badge les ouvre au passage de quelqu'un de la maison ; elles se referment DOOR_HOLD secondes plus tard : le temps
## de se glisser derrière lui.
func _doors(site: Dictionary, delta: float, player: Player, here: bool) -> void:
	for kind: String in DOORS:
		if not h.has_door(site, kind):
			continue
		var r := h.door_rect(site, kind)
		var pass_by := false
		for n in site.guards + site.staff + [site.director]:
			if _up(n) and (n as Npc).vel2.length() > 0.3 and Heists._rect_dist(r, (n as Npc).pos2) < 1.0:
				pass_by = true
				break
		if pass_by:
			site.held[kind] = DATA.DOOR_HOLD
		elif site.held.has(kind):
			site.held[kind] = float(site.held[kind]) - delta
			if site.held[kind] <= 0.0:
				site.held.erase(kind)
		var open: bool = site.unlocked.has(kind) or site.broken.has(kind) or site.held.has(kind)
		if not open and h.door_open(site, kind):
			# Jamais sur les pieds de quelqu'un.
			open = here and Heists._rect_dist(r, player.pos2) < 0.55
			for n in site.guards + site.staff:
				open = open or is_instance_valid(n) and Heists._rect_dist(r, (n as Npc).pos2) < 0.5
		if h.door_open(site, kind) != open:
			h.world.set_door(h.door_key(site, kind), open)
			if here:
				site.creaks = true


## De quel côté est-on ? Vrai : du côté de la pièce gardée, où la porte a une simple poignée.
func _within(site: Dictionary, kind: String, p: Vector2) -> bool:
	var key: String = {"staff_door": "director", "guard_door": "monitors", "tech_door": "hatch", "sas_door": "loot"}[kind]
	var room: Vector2 = (site.loot[0].pos as Vector2) if key == "loot" else point(site, key)
	var c := h.door_rect(site, kind)
	var axis := Vector2(0, 1) if c.size.x > c.size.y else Vector2(1, 0)
	return (p - c.get_center()).dot(axis) * (room - c.get_center()).dot(axis) > 0.0


# ————————————————————————— Ce que l'on peut faire —————————————————————————

## Comme Heists._choice : {site, what, label, text, can, why, time, doing, calm} ou {}.
func choice(site: Dictionary, player: Player, here: bool) -> Dictionary:
	if not grand(site):
		return {}
	var p := player.pos2
	var id: String = site.id
	var crowbar: bool = player.tools.has("crowbar")
	if not here:
		if p.distance_to(site.hatch_out) < 1.5:
			if site.hatch:
				return {"site": id, "what": "down", "label": "Descendre", "text": "Descendre dans les égouts", "can": true}
			return {"site": id, "what": "hatch", "label": "Soulever", "text": "Soulever la plaque d'égout au pied-de-biche" if crowbar else "Plaque d'égout", "can": crowbar,
				"why": "Trop lourde à la main : il faut un pied-de-biche (La Fouine).", "time": DATA.HATCH, "doing": "Tu soulèves la plaque…"}
		return {}
	# Le badge de quelqu'un, par derrière.
	if not site.badge and player.weapon == "fists":
		for n in site.staff + site.guards:
			if _up(n) and (n as Npc).has_meta("badge") and not (n as Npc).has_meta("cowed") and (n as Npc).pos2.distance_to(p) < 1.3 \
					and absf(angle_difference((n as Npc).facing, (p - (n as Npc).pos2).angle())) > 1.9:
				return {"site": id, "what": "badge", "label": "Badge", "text": "Prendre son badge", "can": true, "time": DATA.PICKPOCKET, "doing": "Tu lui prends son badge…", "calm": true, "npc": n}
	for kind: String in DOORS:
		if not h.has_door(site, kind) or h.door_open(site, kind) or Heists._rect_dist(h.door_rect(site, kind), p) > 1.3:
			continue
		if _within(site, kind, p):
			return {"site": id, "what": "handle", "door": kind, "label": "Ouvrir", "text": "Ouvrir la porte", "can": true, "time": 0.25, "doing": "", "calm": true}
		if site.badge and kind != "sas_door":
			return {"site": id, "what": "handle", "door": kind, "label": "Badge", "text": "Ouvrir avec le badge", "can": true, "time": 0.6, "doing": "Tu passes le badge…", "calm": true}
		if (h.has_tip(site, "code") and kind == "staff_door") or (site.code and kind == "sas_door"):
			return {"site": id, "what": "handle", "door": kind, "label": "Code", "text": "Taper le code", "can": true, "time": 0.9, "doing": "Tu tapes le code…", "calm": true}
		var c := h._lock(id, "staff", player.tools.has("picks"), crowbar, {"staff_door": "la porte du personnel", "guard_door": "le poste de sécurité",
			"tech_door": "le local technique", "sas_door": "le sas du coffre"}[kind],
			"Fermé : un badge (par derrière, sur un employé ou un garde), des crochets ou un pied-de-biche." if kind != "sas_door" else
			"Le sas s'ouvre avec le code du directeur (sur son ordinateur), des crochets ou un pied-de-biche.")
		c.door = kind
		return c
	if site.open and player.disguise != "bank" and p.distance_to(point(site, "lockers")) < 1.6:
		return {"site": id, "what": "guise", "label": "Se changer", "text": "Enfiler une tenue d'employé", "can": true, "time": DATA.CHANGE, "doing": "Tu te changes…", "calm": true}
	if not site.cams_off and int(site.level) >= 2 and p.distance_to(point(site, "monitors")) < 1.6 and not (_up(site.watcher) and (site.watcher as Npc).pos2.distance_to(p) < 4.0):
		return {"site": id, "what": "screens", "label": "Couper", "text": "Éteindre les caméras", "can": true, "time": 1.8, "doing": "Tu éteins les écrans…"}
	if not site.code and p.distance_to(point(site, "computer")) < 1.5 and not (_up(site.director) and (site.director as Npc).pos2.distance_to(p) < 3.0):
		return {"site": id, "what": "copy", "label": "Fouiller", "text": "Copier le code du coffre sur l'ordinateur", "can": true, "time": DATA.COPY, "doing": "Tu copies le code…"}
	if not site.mute and p.distance_to(point(site, "panel")) < 1.5:
		return {"site": id, "what": "mute", "label": "Débrancher", "text": "Débrancher l'alarme et les faisceaux", "can": true, "time": DATA.MUTE, "doing": "Tu débranches l'alarme…"}
	if p.distance_to(point(site, "hatch")) < 1.5:
		return {"site": id, "what": "sewer", "label": "Descendre", "text": "Filer par les égouts", "can": true}
	return {}


## Devant la porte du coffre : le code du directeur s'il est copié, sinon {} (Heists propose ses outils).
func vault(site: Dictionary, player: Player) -> Dictionary:
	if site.charge >= 0.0:
		return {"site": site.id, "what": "wait", "label": "Recule", "text": "La charge va sauter : recule !", "can": false, "why": "Recule !"}
	var next := String(site.safe_left[0]) if not (site.safe_left as Array).is_empty() else ""
	if site.code and next == "dial":
		return {"site": site.id, "what": "combo", "label": "Code", "text": "Composer le code du coffre", "can": true, "time": 1.4, "doing": "Tu composes le code…", "calm": true}
	if player.tools.has("charge") and not player.tools.has("drill") and not (next == "dial" and player.tools.has("scope")):
		return plant(site)
	return {}


func plant(site: Dictionary) -> Dictionary:
	return {"site": site.id, "what": "plant", "label": "Charge", "text": "Poser la charge explosive (très bruyant)", "can": true, "time": DATA.PLANT, "doing": "Tu poses la charge…"}


## Un geste est fini. Vrai s'il était d'ici.
func finish(site: Dictionary, c: Dictionary, player: Player, events: Array) -> bool:
	match String(c.what):
		"handle":
			site.unlocked[c.door] = true
			h.world.set_door(h.door_key(site, c.door), true)
			events.append({"kind": "sound", "name": "door_swing", "db": -8.0})
		"badge":
			var n = c.get("npc")
			site.badge = true
			if is_instance_valid(n):
				n.remove_meta("badge")
			events.append({"kind": "toast", "text": "Tu as son badge : les portes du personnel s'ouvrent.", "time": 2.6})
			events.append({"kind": "sound", "name": "buy", "db": -14.0})
		"guise":
			events.append({"kind": "guise", "what": "bank", "site": site.id})
			events.append({"kind": "toast", "text": "Tenue d'employé : on te laisse passer, tant que tu ne fais rien de louche.", "time": 3.4})
		"screens":
			site.cams_off = true
			h.version += 1
			events.append({"kind": "toast", "text": "Écrans éteints : plus aucune caméra.", "time": 2.6})
			events.append({"kind": "sound", "name": "taser", "db": -12.0})
		"copy":
			site.code = true
			events.append({"kind": "toast", "text": "Code du coffre copié dans ton téléphone.", "time": 2.8})
			events.append({"kind": "sound", "name": "phone_click", "db": -6.0})
		"mute":
			site.mute = true
			h.version += 1
			events.append({"kind": "toast", "text": "Alarme débranchée : ni sonnerie, ni faisceaux, ni rideau de fer. Reste à ne pas être vu.", "time": 3.6})
			events.append({"kind": "sound", "name": "taser", "db": -8.0})
		"hatch":
			site.hatch = true
			h.version += 1
			events.append({"kind": "crime", "crime": "burglary", "pos": site.hatch_out})
			events.append({"kind": "sound", "name": "port_clank", "db": -8.0})
		"combo":
			h._unlocked(site, events)
		"plant":
			player.tools.erase("charge")
			site.charge = DATA.CHARGE
			site.beeps = 0
			h.version += 1
			events.append({"kind": "toast", "text": "Charge posée. Recule !", "time": 2.0})
		_:
			return false
	return true


func _charge(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	if site.charge < 0.0:
		return
	site.charge = float(site.charge) - delta
	# Des bips de plus en plus serrés.
	var due := int(pow(1.0 - clampf(float(site.charge) / DATA.CHARGE, 0.0, 1.0), 1.7) * 14.0)
	if due > int(site.beeps):
		site.beeps = due
		events.append({"kind": "beep", "pos": h.door_rect(site, "vault_door").get_center()})
	if site.charge >= 0.0:
		return
	site.charge = -1.0
	var at := h.door_rect(site, "vault_door").get_center()
	site.safe_left = []
	site.drill = {}
	site.blown = true
	h._set_door(site, "vault_door", true)
	h.version += 1
	events.append({"kind": "blast", "pos": at + Vector2(0, 0.8), "open": site.open})
	if here and player.pos2.distance_to(at) < DATA.BLAST:
		player.hurt(lerpf(70.0, 15.0, player.pos2.distance_to(at) / DATA.BLAST))
		player.stun_time = maxf(player.stun_time, 1.1)
		player.vel2 = (player.pos2 - at).normalized() * 6.0
	h._noise(site, at)
	panic(site, "blast", at + Vector2(0, 0.8))
	for g in site.guards:
		h.jolt(g, "blast", at)
	h._alarm(site, player, events, "La charge a tout réveillé !")
