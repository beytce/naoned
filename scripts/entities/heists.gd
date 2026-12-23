class_name Heists
extends RefCounted
## Les casses (étape 17) : bijouteries (vitrines à casser) et banques (guichet, porte du personnel,
## coffre, gardes armés, caméras, boîtier électrique, vigile de nuit).
##
## Deux façons de faire, au choix du joueur :
##   - le jour, à visage découvert pour entrer, masque au dernier moment : menacer le guichetier
##     (il lance son badge), le directeur (il ouvre le coffre), casser les vitrines… l'alarme part
##     vite, les gardes tirent, la police arrive ;
##   - la nuit, en douce : couper le courant au boîtier (caméras et alarme éteintes 2 min 30),
##     forcer la porte au pied-de-biche, éviter la lampe du vigile (ou l'assommer par derrière),
##     percer le coffre, remplir le sac, filer avant le retour du courant.
## Le butin va dans le sac (Player.loot) et se revend au receleur. Pas d'affichage ici (HeistView) :
## update() et les gestes renvoient des événements que le jeu montre.

const RULES := preload("res://data/rules.gd")
const BANKS := preload("res://data/banks.gd")
const LINES := {
	"alert": ["Plus un geste !", "Lâche ton arme !", "Braquage ! Alerte !", "Halte ! Les mains en l'air !"],
	"mask": ["Hé, vous ! Retirez ce masque !", "Pourquoi êtes-vous masqué, vous ?"],
	"hear": ["Qui est là ?", "Il y a quelqu'un ?", "J'ai entendu un bruit…"],
	"spot": ["Un intrus ! J'appelle !", "Halte ! On ne bouge plus !"],
	"calm": ["Bon… plus personne.", "Il a filé."],
	"director": ["D'accord, d'accord ! J'ouvre le coffre !", "Ne tirez pas ! Je fais le code…"],
	"director_done": ["Voilà, il est ouvert ! Partez !"],
	"director_left": ["Il est parti… vite, la police !"],
	"badge": ["Tenez, mon badge ! Mais partez !", "Prenez le badge, il ouvre la porte du fond !"],
}
## Les gardes n'existent que près du joueur.
const NEAR := 110.0
const FAR := 160.0
## Portée des gestes (m).
const REACH := 1.5

var world: ZoneWorld
var npcs: NpcManager
## id de la boutique → état du casse (voir _site).
var sites := {}
var order: Array[String] = []
## Vitrines et coffres vidés : id → secondes avant que tout soit remis (sauvegardé).
var cooldowns := {}
## Geste en cours : {site, what, index, t, total, pos, text} ou vide.
var work := {}
## Change dès que l'aspect d'un casse change (portes, vitrines, butin…) : HeistView redessine.
var version := 0
## Le jeu donne l'heure : is_open(hours) → bool.
var is_open: Callable = func(_h): return true
var rng := RandomNumberGenerator.new()
var _time := 0.0
var _next_id := 7000


## id → ce commerce est-il au joueur ? (posé par le jeu)
var mine := func(_id: String) -> bool: return false


func _init(w: ZoneWorld, people: NpcManager) -> void:
	world = w
	npcs = people
	rng.seed = 1717
	for it: Dictionary in world.interiors:
		var def: Dictionary = it.def
		if def.has("heist"):
			sites[def.id] = _site(it)
			order.append(def.id)
			_restock(sites[def.id])


static func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _site(it: Dictionary) -> Dictionary:
	var def: Dictionary = it.def
	var h: Dictionary = def.heist
	var o := Vector2(def.x, def.y)
	var site := {
		"id": def.id, "it": it, "h": h, "kind": h.kind, "size": h.get("size", "jewelry"), "origin": o,
		"center": (it.inner as Rect2).get_center(), "crime": h.crime, "gang": h.get("gang", ""),
		"showcases": [], "loot": [], "cameras": [], "fuse": o + _v(h.fuse),
		"power_off": 0.0, "alarm": false, "face_t": -999.0, "drill": {}, "director_t": -1.0,
		"guards": [], "director": null, "notice": 0.0, "open": true, "people_open": -1,
		"broken": {}, "noise": {}, "dirty": false, "empty": false,
	}
	for f: Dictionary in def.furniture:
		if f.kind == "showcase":
			site.showcases.append({"rect": Rect2(f.x, f.y, f.w, f.h), "broken": false, "value": 0})
	for l: Array in h.get("loot", []):
		site.loot.append({"kind": l[0], "pos": o + Vector2(l[1], l[2]), "taken": false, "value": 0})
	for c: Array in h.get("cameras", []):
		var p := o + Vector2(c[0], c[1])
		site.cameras.append({"pos": p, "dir": (o + Vector2(c[2], c[3]) - p).angle(), "sees": false})
	return site


func door_key(site: Dictionary, kind: String) -> String:
	return String(site.id) + ":" + kind


func has_door(site: Dictionary, kind: String) -> bool:
	return world.doors.has(door_key(site, kind))


## Rectangle d'une porte (vide si la boutique n'en a pas).
func door_rect(site: Dictionary, kind: String) -> Rect2:
	var c: Dictionary = world.doors.get(door_key(site, kind), {})
	return Rect2(c.x, c.y, c.w, c.h) if not c.is_empty() else Rect2()


func door_open(site: Dictionary, kind: String) -> bool:
	return world.door_open(door_key(site, kind))


func _set_door(site: Dictionary, kind: String, open: bool) -> void:
	if has_door(site, kind) and door_open(site, kind) != open:
		world.set_door(door_key(site, kind), open)
		version += 1


static func _rect_dist(r: Rect2, p: Vector2) -> float:
	return p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))


## Vitrines pleines, coffre fermé et rempli.
func _restock(site: Dictionary) -> void:
	var h: Dictionary = site.h
	for sc: Dictionary in site.showcases:
		sc.broken = false
		sc.value = rng.randi_range(int(h.jewels[0]), int(h.jewels[1])) if h.has("jewels") else 0
	for l: Dictionary in site.loot:
		l.taken = false
		var range_v: Array = h.get(l.kind, [1000, 1000])
		l.value = rng.randi_range(int(range_v[0]), int(range_v[1]))
	_set_door(site, "vault_door", false)
	_set_door(site, "staff_door", false)
	site.empty = false
	site.dirty = false
	version += 1


## Après un casse (ou au chargement d'une partie) : vitrines cassées et vides, coffre ouvert et vide.
func _empty(site: Dictionary) -> void:
	for sc: Dictionary in site.showcases:
		sc.broken = true
		sc.value = 0
	for l: Dictionary in site.loot:
		l.taken = true
	_set_door(site, "vault_door", true)
	site.empty = true
	version += 1


## Quelque chose a été pris : le casse est « fait » (rien ne revient avant HEIST_COOLDOWN).
func _taken(site: Dictionary) -> void:
	site.dirty = true
	if not cooldowns.has(site.id):
		cooldowns[site.id] = RULES.HEIST_COOLDOWN


func snapshot() -> Dictionary:
	return cooldowns.duplicate()


func apply_save(waits: Dictionary) -> void:
	for id: String in waits:
		if sites.has(id) and float(waits[id]) > 0.0:
			cooldowns[id] = float(waits[id])
			_empty(sites[id])
			sites[id].dirty = true


func site_of(inside) -> Dictionary:
	if inside == null:
		return {}
	return sites.get(String(inside.def.id), {})


# ————————————————————————— Chaque tour —————————————————————————

## inside : la boutique où est le joueur (ou null). Renvoie des événements :
## {kind: "toast", text, time} | {kind: "alarm", site, crime, pos, face, gang} | {kind: "crime", crime, pos}
## | {kind: "sound", name, db} | {kind: "shards", pos} | {kind: "shot", from, to, hit, npc} | {kind: "face"}
## | {kind: "loot", value}.
func update(delta: float, player: Player, inside) -> Array:
	_time += delta
	var events := []
	for id: String in cooldowns.keys():
		cooldowns[id] = float(cooldowns[id]) - delta
		if cooldowns[id] <= 0.0:
			cooldowns.erase(id)
	var at := player.vehicle.pos2 if player.vehicle else player.pos2
	for id: String in order:
		var site: Dictionary = sites[id]
		var d := at.distance_to(site.center)
		site.open = is_open.call(site.it.def.get("hours", []))
		var here: bool = inside == site.it
		# Le courant revient : si l'on est encore dans la boutique fermée, l'alarme sonne.
		if site.power_off > 0.0:
			site.power_off -= delta
			if site.power_off <= 0.0:
				version += 1
				if d < 40.0:
					events.append({"kind": "toast", "text": "Le courant est revenu.", "time": 2.0})
				if here and not site.open and not site.alarm:
					_alarm(site, player, events, "Le courant revient : l'alarme sonne !")
		# L'entrée : ouverte aux heures d'ouverture, forcée, ou tant qu'on est dedans.
		_set_door(site, "gate", site.open or site.broken.has("gate") or here)
		if d > FAR:
			_leave(site)
			continue
		if site.noise.has("t"):
			site.noise.t = float(site.noise.t) - delta
			if site.noise.t <= 0.0:
				site.noise = {}
		if d < NEAR:
			_staff(site)
		_guards(site, delta, player, here, events)
		_cameras(site, player, here, events)
		_drill(site, delta, events)
		_director(site, delta, player, here, events)
	_work(delta, player, events)
	return events


## Le joueur est loin : les gardes rentrent, les portes forcées sont réparées, l'alarme s'arrête,
## et si le casse a eu lieu il y a assez longtemps, tout est remis.
func _leave(site: Dictionary) -> void:
	_dismiss(site)
	site.face_t = -999.0
	if site.alarm or not site.broken.is_empty() or not site.drill.is_empty() or site.power_off > 0.0:
		site.alarm = false
		site.broken.clear()
		site.drill = {}
		site.power_off = 0.0
		site.director_t = -1.0
		_set_door(site, "staff_door", false)
		if not cooldowns.has(site.id):
			_set_door(site, "vault_door", false)
		version += 1
	if site.dirty and not cooldowns.has(site.id):
		_restock(site)
	elif cooldowns.has(site.id) and not site.empty:
		_empty(site)


func _dismiss(site: Dictionary) -> void:
	for n: Npc in site.guards:
		if is_instance_valid(n):
			npcs.npcs.erase(n)
			n.queue_free()
	site.guards = []
	if site.director and is_instance_valid(site.director):
		npcs.npcs.erase(site.director)
		(site.director as Npc).queue_free()
	site.director = null
	site.people_open = -1


## Gardes de jour et directeur aux heures d'ouverture ; vigile de nuit sinon.
func _staff(site: Dictionary) -> void:
	if int(site.people_open) == int(site.open) or site.alarm:
		return
	for g: Npc in site.guards:
		if is_instance_valid(g) and g.state in [Npc.State.CHASE, Npc.State.KNOCKED]:
			return
	_dismiss(site)
	site.people_open = int(site.open)
	var h: Dictionary = site.h
	var o: Vector2 = site.origin
	if site.open:
		for g: Array in h.get("guards", []):
			site.guards.append(_guard(site, o + Vector2(g[0], g[1]), float(g[2]), false))
		if h.has("director"):
			_next_id += 1
			var dp := o + _v(h.director)
			var dir := Npc.new(_next_id, dp, "", "Le directeur", BANKS.DIRECTOR_LOOK)
			dir.state = Npc.State.FIXED
			dir.set_meta("director", site.id)
			dir.facing = deg_to_rad(float(h.get("director_facing", 90.0)))
			dir.collision_layer = 0
			dir.collision_mask = 0
			npcs.npcs.append(dir)
			npcs.add_child(dir)
			site.director = dir
	elif not h.get("patrol", []).is_empty():
		var p: Array = h.patrol[0]
		var n := _guard(site, o + Vector2(p[0], p[1]), 0.0, true)
		n.set_meta("night", true)
		n.set_meta("leg", 1)
		site.guards.append(n)


func _guard(site: Dictionary, p: Vector2, facing_deg: float, night: bool) -> Npc:
	_next_id += 1
	var n := Npc.new(_next_id, p, "", "Vigile de nuit" if night else "Garde", BANKS.GUARD_LOOK)
	n.set_meta("heist_guard", site.id)
	n.set_meta("post", p)
	n.set_meta("post_facing", deg_to_rad(facing_deg))
	n.facing = deg_to_rad(facing_deg)
	n.brave = true
	n.health = 90.0
	n.walk_speed = 1.2
	n.state = Npc.State.WALK
	npcs.npcs.append(n)
	npcs.add_child(n)
	n.model.set_weapon("pistol")
	return n


# ————————————————————————— Alarme —————————————————————————

func _alarm(site: Dictionary, player: Player, events: Array, text := "") -> void:
	if site.alarm:
		return
	site.alarm = true
	var face: bool = not player.mask_on or _time - float(site.face_t) < RULES.FACE_MEMORY
	events.append({"kind": "alarm", "site": site.id, "crime": site.crime, "pos": site.center, "face": face,
		"gang": site.gang, "text": text})
	for g: Npc in site.guards:
		if is_instance_valid(g) and g.alive and g.state != Npc.State.KNOCKED:
			g.state = Npc.State.CHASE
			g.provoked = true
			g.set_meta("last_seen", _time)
	version += 1


## Le braquage du guichet a déclenché l'alarme silencieuse (Robbery) : les gardes s'en mêlent.
func robbery_alarm(interior: Dictionary, player: Player) -> Array:
	var events := []
	var site := site_of(interior)
	if not site.is_empty():
		_alarm(site, player, events)
		events = events.filter(func(e): return e.kind != "alarm")
	return events


## Le guichetier a vidé sa caisse : il lance son badge, la porte du personnel s'ouvre.
func robbery_done(interior: Dictionary, keeper: Npc) -> bool:
	var site := site_of(interior)
	if site.is_empty() or not has_door(site, "staff_door") or door_open(site, "staff_door"):
		return false
	_set_door(site, "staff_door", true)
	if keeper:
		keeper.say(keeper.pick_line(LINES.badge), 2.5, true)
	return true


func _noise(site: Dictionary, p: Vector2) -> void:
	site.noise = {"pos": p, "t": 6.0}


# ————————————————————————— Gardes —————————————————————————

func _guards(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	for g: Npc in site.guards:
		if not is_instance_valid(g) or not g.alive or g.state == Npc.State.KNOCKED:
			continue
		if g.state != Npc.State.WALK and g.state != Npc.State.CHASE:
			g.state = Npc.State.CHASE if site.alarm or g.provoked else Npc.State.WALK
		g.punch_cooldown = maxf(0.0, g.punch_cooldown - delta)
		if g.state == Npc.State.CHASE:
			_fight(site, g, delta, player, events)
		elif g.has_meta("night"):
			_patrol(site, g, delta, player, events)
		else:
			_watch(site, g, delta, player, here, events)


func _walk(g: Npc, to: Vector2, speed: float, delta: float) -> void:
	var dir := to - g.pos2
	var want := dir.normalized() * speed if dir.length() > 0.25 else Vector2.ZERO
	g.vel2 = g.vel2.lerp(want, 1.0 - exp(-10.0 * delta))
	if want != Vector2.ZERO:
		g.facing = rotate_toward(g.facing, want.angle(), 8.0 * delta)
	g.step_move(delta)


func _sees(g: Npc, target: Vector2, reach: float, half_angle := PI) -> bool:
	var rel := target - g.pos2
	if rel.length() > reach:
		return false
	if half_angle < PI and absf(angle_difference(g.facing, rel.angle())) > half_angle:
		return false
	return world.clear_path(g.pos2, target, 0.05)


## Garde de jour à son poste : il remarque une arme sortie ou un masque dans la banque.
func _watch(site: Dictionary, g: Npc, delta: float, player: Player, here: bool, events: Array) -> void:
	var post: Vector2 = g.get_meta("post")
	if g.pos2.distance_to(post) > 0.4:
		_walk(g, post, 1.6, delta)
	else:
		g.vel2 = Vector2.ZERO
		g.facing = rotate_toward(g.facing, float(g.get_meta("post_facing")), 3.0 * delta)
	if not here or player.vehicle or not player.alive or not _sees(g, player.pos2, RULES.MASK_NOTICE):
		site.notice = maxf(0.0, float(site.notice) - delta)
		return
	if player.weapon != "fists":
		g.say(g.pick_line(LINES.alert), 2.0, true)
		_alarm(site, player, events)
		return
	if player.mask_on:
		site.notice = float(site.notice) + delta
		if site.notice >= RULES.MASK_NOTICE_TIME:
			g.say(g.pick_line(LINES.mask), 2.0, true)
			_alarm(site, player, events)
	else:
		site.notice = maxf(0.0, float(site.notice) - delta)


## Vigile de nuit : il fait sa ronde avec sa lampe, va voir s'il entend du bruit.
func _patrol(site: Dictionary, g: Npc, delta: float, player: Player, events: Array) -> void:
	var o: Vector2 = site.origin
	var pts: Array = site.h.patrol
	var to: Vector2
	if site.noise.has("pos") and g.pos2.distance_to(site.noise.pos) < RULES.GUARD_HEARING:
		if not g.has_meta("heard"):
			g.set_meta("heard", true)
			g.say(g.pick_line(LINES.hear), 2.0, true)
		to = site.noise.pos
	else:
		if g.has_meta("heard"):
			g.remove_meta("heard")
		var leg: int = g.get_meta("leg", 0)
		to = o + _v(pts[leg % pts.size()])
		if g.pos2.distance_to(to) < 0.5:
			g.set_meta("leg", (leg + 1) % pts.size())
	_walk(g, to, 1.2 if not g.has_meta("heard") else 2.2, delta)
	if player.alive and player.vehicle == null and _sees(g, player.pos2, RULES.GUARD_SIGHT, RULES.GUARD_HALF_ANGLE):
		g.say(g.pick_line(LINES.spot), 2.0, true)
		_alarm(site, player, events)


## Alerte : le garde poursuit (sans s'éloigner de sa banque) et tire.
func _fight(site: Dictionary, g: Npc, delta: float, player: Player, events: Array) -> void:
	var car := player.vehicle
	var target := car.pos2 if car else player.pos2
	var d := g.pos2.distance_to(target)
	var sees := player.alive and d < 30.0 and world.clear_path(g.pos2, target, 0.05)
	if sees:
		g.set_meta("last_seen", _time)
	var post: Vector2 = g.get_meta("post")
	if _time - float(g.get_meta("last_seen", _time)) > 12.0 or not player.alive:
		g.state = Npc.State.WALK
		g.provoked = false
		g.say(g.pick_line(LINES.calm), 2.0)
		return
	var goal := target if sees and d > 6.0 and target.distance_to(post) < 35.0 else (g.pos2 if sees else post)
	_walk(g, goal, 4.2, delta)
	if sees:
		g.facing = rotate_toward(g.facing, (target - g.pos2).angle(), 10.0 * delta)
	var pg: Dictionary = RULES.GUARD_PISTOL
	if sees and d < float(pg.range) and g.punch_cooldown <= 0.0:
		g.punch_cooldown = float(pg.cooldown) * (0.8 + rng.randf() * 0.4)
		g.facing = (target - g.pos2).angle()
		var hit: bool = rng.randf() < float(pg.chance) * (1.0 if car else player.exposure(g.pos2))
		if hit:
			if car:
				car.shot(5.0)
			else:
				player.hurt(float(pg.damage))
		var miss := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 3.0
		events.append({"kind": "shot", "from": g.pos2, "to": target if hit else target + miss, "hit": hit and car == null, "npc": g})


## Coup par derrière sur un garde qui ne se doute de rien : il est assommé, sans donner l'alerte.
func takedown(n: Npc, from: Vector2) -> bool:
	if not n.has_meta("heist_guard") or n.state != Npc.State.WALK:
		return false
	if absf(angle_difference(n.facing, (from - n.pos2).angle())) < 1.9:
		return false
	n.state = Npc.State.KNOCKED
	n.timer = 90.0
	n.vel2 = (n.pos2 - from).normalized() * 1.5
	n.say("Ugh…", 1.2, true)
	return true


# ————————————————————————— Caméras —————————————————————————

func _cameras(site: Dictionary, player: Player, here: bool, events: Array) -> void:
	var powered: bool = site.power_off <= 0.0
	for cam: Dictionary in site.cameras:
		var sees := false
		if powered and here and player.alive:
			var rel: Vector2 = player.pos2 - cam.pos
			sees = rel.length() < RULES.CAMERA_RANGE and absf(angle_difference(float(cam.dir), rel.angle())) < RULES.CAMERA_HALF_ANGLE \
				and world.clear_path(cam.pos, player.pos2, 0.05)
		if sees != cam.sees:
			cam.sees = sees
			version += 1
		if not sees:
			continue
		if not player.mask_on:
			site.face_t = _time
			if site.alarm:
				events.append({"kind": "face"})
		if not site.open and not site.alarm:
			_alarm(site, player, events, "Une caméra t'a filmé : l'alarme sonne !")


# ————————————————————————— Coffre —————————————————————————

func _drill(site: Dictionary, delta: float, events: Array) -> void:
	var dr: Dictionary = site.drill
	if dr.is_empty():
		return
	_noise(site, door_rect(site, "vault_door").get_center())
	if dr.jammed:
		return
	dr.t = float(dr.t) + delta
	if not (dr.jams as Array).is_empty() and dr.t >= float(dr.jams[0]):
		dr.jams.pop_front()
		dr.jammed = true
		version += 1
		events.append({"kind": "toast", "text": "La perceuse s'est coincée ! Débloque-la.", "time": 2.5})
		events.append({"kind": "sound", "name": "crash", "db": -12.0})
		return
	if dr.t >= float(dr.total):
		site.drill = {}
		_set_door(site, "vault_door", true)
		events.append({"kind": "toast", "text": "Le coffre est ouvert ! Prends le butin.", "time": 3.0})
		events.append({"kind": "sound", "name": "buy", "db": -6.0})


func drill_progress(site: Dictionary) -> float:
	var dr: Dictionary = site.drill
	return 0.0 if dr.is_empty() else clampf(float(dr.t) / float(dr.total), 0.0, 1.0)


func _director(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	var dir: Npc = site.director
	if dir == null or not is_instance_valid(dir):
		return
	npcs.set_present(dir, site.open)
	if site.director_t < 0.0:
		return
	if not here or player.weapon == "fists" or player.pos2.distance_to(dir.pos2) > 5.0 or not player.alive:
		dir.say(dir.pick_line(LINES.director_left), 2.5, true)
		dir.remove_meta("hands_up")
		site.director_t = -1.0
		return
	site.director_t = float(site.director_t) + delta
	if site.director_t >= RULES.DIRECTOR_TIME:
		site.director_t = -1.0
		dir.remove_meta("hands_up")
		dir.say(dir.pick_line(LINES.director_done), 2.5, true)
		_set_door(site, "vault_door", true)
		events.append({"kind": "toast", "text": "Le coffre est ouvert ! Prends le butin.", "time": 3.0})


# ————————————————————————— Ce que fait le bouton d'action —————————————————————————

## [libellé court, phrase, possible] pour le bouton d'action, ou [] s'il n'y a rien à faire ici.
func context(player: Player, inside) -> Array:
	var c := _choice(player, inside)
	return [] if c.is_empty() else [c.label, c.text, c.can]


## Lance le geste proposé. Renvoie des événements (toast…).
func act(player: Player, inside) -> Array:
	var c := _choice(player, inside)
	var events := []
	if c.is_empty():
		return events
	if not c.can:
		events.append({"kind": "toast", "text": c.why, "time": 2.5})
		return events
	var site: Dictionary = sites[c.site]
	match String(c.what):
		"unjam":
			site.drill.jammed = false
			version += 1
			events.append({"kind": "sound", "name": "punch", "db": -10.0})
		"drill":
			var total: float = RULES.DRILL_TIME.get(site.size, 25.0)
			var jams := []
			for k in RULES.DRILL_JAMS:
				jams.append(total * (0.25 + 0.5 * k / maxf(1.0, RULES.DRILL_JAMS - 1)) + rng.randf_range(-2.0, 2.0))
			site.drill = {"t": 0.0, "total": total, "jams": jams, "jammed": false}
			version += 1
			events.append({"kind": "toast", "text": "La perceuse attaque la porte du coffre… Reste dans les parages.", "time": 3.0})
			_noisy(site, player, events)
		"director":
			var dir: Npc = site.director
			dir.set_meta("hands_up", true)
			dir.facing = (player.pos2 - dir.pos2).angle()
			dir.say(dir.pick_line(LINES.director), 2.5, true)
			site.director_t = 0.0
			# L'alarme silencieuse part tout de suite.
			_alarm(site, player, events)
		_:
			work = {"site": c.site, "what": c.what, "index": c.get("index", -1), "t": 0.0, "total": c.time,
				"pos": player.pos2, "text": c.doing}
	return events


## Ce qu'il y a à faire ici (le plus proche d'abord) : {site, what, label, text, can, why, time, doing, index}.
func _choice(player: Player, inside) -> Dictionary:
	if player.vehicle or not work.is_empty() or not player.alive:
		return {}
	var p := player.pos2
	var crowbar: bool = player.tools.has("crowbar")
	for id: String in order:
		var site: Dictionary = sites[id]
		if p.distance_to(site.center) > 30.0:
			continue
		var here: bool = inside == site.it
		# Perceuse coincée.
		if not site.drill.is_empty() and site.drill.jammed and _rect_dist(door_rect(site, "vault_door"), p) < 2.2:
			return {"site": id, "what": "unjam", "label": "Débloquer", "text": "Débloquer la perceuse", "can": true}
		# Boîtier électrique, dehors.
		if p.distance_to(site.fuse) < REACH and site.power_off <= 0.0:
			return {"site": id, "what": "fuse", "label": "Couper", "text": "Couper le courant (caméras et alarme)", "can": true,
				"time": RULES.FUSE_WORK, "doing": "Tu coupes les fils…"}
		# L'entrée fermée à clé.
		if has_door(site, "gate") and not door_open(site, "gate") and _rect_dist(door_rect(site, "gate"), p) < 1.6:
			return {"site": id, "what": "gate", "label": "Forcer" if crowbar else "Fermé",
				"text": "Forcer la porte au pied-de-biche" if crowbar else "Fermé à clé (il faut un pied-de-biche)",
				"can": crowbar, "why": "Fermé à clé. Le receleur des docks vend des pieds-de-biche.",
				"time": RULES.CROWBAR_TIME, "doing": "Tu forces la porte…"}
		if not here:
			continue
		# Porte du personnel.
		if has_door(site, "staff_door") and not door_open(site, "staff_door") and _rect_dist(door_rect(site, "staff_door"), p) < 1.4:
			return {"site": id, "what": "staff", "label": "Forcer" if crowbar else "Fermé",
				"text": "Forcer la porte du personnel" if crowbar else "Porte du personnel (fermée à clé)",
				"can": crowbar, "why": "Fermée à clé : un pied-de-biche, ou le badge du guichetier (braque-le).",
				"time": RULES.CROWBAR_TIME, "doing": "Tu forces la porte…"}
		# Porte du coffre.
		if has_door(site, "vault_door") and not door_open(site, "vault_door") and site.drill.is_empty() \
				and _rect_dist(door_rect(site, "vault_door"), p) < 1.8:
			var drill: bool = player.tools.has("drill")
			return {"site": id, "what": "drill", "label": "Percer" if drill else "Coffre",
				"text": "Poser la perceuse sur le coffre" if drill else "Coffre fermé",
				"can": drill, "why": "Il faut une perceuse (receleur), ou faire ouvrir le coffre par le directeur."}
		# Le directeur, arme en main.
		var dir = site.director
		if dir != null and is_instance_valid(dir) and (dir as Npc).visible and site.director_t < 0.0 and player.weapon != "fists" \
				and has_door(site, "vault_door") and not door_open(site, "vault_door") and p.distance_to((dir as Npc).pos2) < 2.6:
			return {"site": id, "what": "director", "label": "Menacer", "text": "Menacer le directeur (il ouvre le coffre)", "can": true}
		# Le butin du coffre.
		for i in site.loot.size():
			var l: Dictionary = site.loot[i]
			if not l.taken and p.distance_to(l.pos) < 1.3:
				var name := "les lingots" if l.kind == "gold" else "les billets"
				var room := player.bag_room()
				return {"site": id, "what": "grab", "index": i, "label": "Prendre",
					"text": "Prendre %s (%d €)" % [name, int(l.value)], "can": room > 0,
					"why": "Ton sac est plein. Va revendre au receleur.",
					"time": RULES.GRAB_TIME, "doing": "Tu remplis le sac…"}
	return {}


## Geste en cours : il faut rester sur place.
func _work(delta: float, player: Player, events: Array) -> void:
	if work.is_empty():
		return
	if player.vehicle or not player.alive or player.stun_time > 0.0 or player.pos2.distance_to(work.pos) > 1.2:
		work = {}
		events.append({"kind": "toast", "text": "Interrompu.", "time": 1.2})
		return
	work.t = float(work.t) + delta
	if work.t < float(work.total):
		return
	var site: Dictionary = sites[work.site]
	var what: String = work.what
	var index: int = work.index
	work = {}
	match what:
		"fuse":
			site.power_off = RULES.POWER_CUT
			version += 1
			events.append({"kind": "crime", "crime": "burglary", "pos": site.fuse})
			events.append({"kind": "toast", "text": "Courant coupé : caméras et alarme éteintes pendant %d min %02d." % [
				int(RULES.POWER_CUT) / 60, int(RULES.POWER_CUT) % 60], "time": 3.0})
			events.append({"kind": "sound", "name": "taser", "db": -8.0})
		"gate":
			site.broken["gate"] = true
			_set_door(site, "gate", true)
			events.append({"kind": "crime", "crime": "burglary", "pos": door_rect(site, "gate").get_center()})
			events.append({"kind": "sound", "name": "crash", "db": -8.0})
			_noisy(site, player, events)
		"staff":
			site.broken["staff_door"] = true
			_set_door(site, "staff_door", true)
			events.append({"kind": "sound", "name": "crash", "db": -8.0})
			_noisy(site, player, events)
		"grab":
			var l: Dictionary = site.loot[index]
			var got := player.add_loot(String(l.kind), int(l.value))
			l.value = int(l.value) - got
			if int(l.value) <= 0:
				l.taken = true
			version += 1
			_taken(site)
			events.append({"kind": "loot", "value": got})
			events.append({"kind": "sound", "name": "buy", "db": -8.0})
			if int(l.value) > 0:
				events.append({"kind": "toast", "text": "Sac plein ! Il reste %d € ici." % int(l.value), "time": 2.5})


## Un bruit fort (porte forcée, vitre, perceuse) : le jour, le personnel donne l'alarme ; la nuit,
## l'alarme sonne si le courant n'est pas coupé, sinon le vigile vient voir.
func _noisy(site: Dictionary, player: Player, events: Array) -> void:
	_noise(site, player.pos2)
	if site.open or site.power_off <= 0.0:
		_alarm(site, player, events, "" if site.open else "L'alarme sonne !")


## Progression du geste en cours, pour l'écran : [phrase, 0..1] ou [].
func progress() -> Array:
	if work.is_empty():
		return []
	return [work.text, clampf(float(work.t) / float(work.total), 0.0, 1.0)]


# ————————————————————————— Vitrines —————————————————————————

## Le joueur frappe ou tire : une vitrine touchée vole en éclats, les bijoux vont dans le sac.
## traces : segments des balles ([from, to]) ; vide pour un coup au corps à corps.
func strike(player: Player, inside, traces: Array) -> Array:
	var events := []
	var site := site_of(inside)
	# (On ne casse pas les vitrines d'une bijouterie à soi, étape 37.)
	if site.is_empty() or mine.call(String(inside.def.id)):
		return events
	var reach_pt := player.pos2 + Vector2.from_angle(player.facing) * 0.8
	for sc: Dictionary in site.showcases:
		if sc.broken:
			continue
		var r: Rect2 = sc.rect
		var hit := _rect_dist(r, reach_pt) < 0.7 and traces.is_empty()
		for t: Array in traces:
			for k in 12:
				if r.grow(0.1).has_point((t[0] as Vector2).lerp(t[1], k / 11.0)):
					hit = true
		if not hit:
			continue
		sc.broken = true
		version += 1
		var got := player.add_loot("jewels", int(sc.value))
		sc.value = int(sc.value) - got
		_taken(site)
		events.append({"kind": "shards", "pos": r.get_center()})
		events.append({"kind": "sound", "name": "crash", "db": -4.0})
		if got > 0:
			events.append({"kind": "loot", "value": got})
		elif int(sc.value) > 0:
			events.append({"kind": "toast", "text": "Ton sac est plein !", "time": 2.0})
		_noisy(site, player, events)
		break
	return events
