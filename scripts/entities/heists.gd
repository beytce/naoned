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
## Étape 38 : cinq niveaux (data/heists.gd), chacun avec une protection de plus — caméras qui balaient, vigiles et
## leurs rondes, faisceaux laser, rideau de fer, vitrines blindées, groupe de secours. Étape 41 : les banques sont de
## grandes salles (data/banks.gd) où l'on peut s'infiltrer ; tout ce qui s'y ajoute est dans Infiltration. Être vu remplit une jauge
## (heat) avant de donner l'alarme ; les serrures, la molette et la perceuse se font à la main (HeistTouch).
## Le butin va dans le sac (Player.loot) et se revend au receleur. Pas d'affichage ici (HeistView) :
## update() et les gestes renvoient des événements que le jeu montre.

const RULES := preload("res://data/rules.gd")
const BANKS := preload("res://data/banks.gd")
const FRIGHT := preload("res://data/fright.gd")
const DATA := preload("res://data/heists.gd")
const LINES := {
	"alert": ["Plus un geste !", "Lâche ton arme !", "Braquage ! Alerte !", "Halte ! Les mains en l'air !"],
	"mask": ["Hé, vous ! Retirez ce masque !", "Pourquoi êtes-vous masqué, vous ?"],
	"hear": ["Qui est là ?", "Il y a quelqu'un ?", "J'ai entendu un bruit…"],
	"spot": ["Un intrus ! J'appelle !", "Halte ! On ne bouge plus !"],
	"found": ["Hé ! Réveille-toi !", "Quoi… qui t'a fait ça ?"],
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

## Une journée de jeu, en secondes.
const DAY := 1080.0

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
## Ce que font les mains du joueur, donné par le jeu : stick de gauche à droite, bouton pressé, bouton tenu.
var hands := {"turn": 0.0, "press": false, "held": false}
## Repérages (id → faits appris), coups de pouce achetés (id → [plan, rounds, code]), coups réussis (id → nombre).
var known := {}
var tips := {}
var done := {}


## Les grandes salles : employés, badges, tenue, égouts (étape 41).
var spy: Infiltration
## id → ce commerce est-il au joueur ? (posé par le jeu)
var mine := func(_id: String) -> bool: return false


func _init(w: ZoneWorld, people: NpcManager) -> void:
	world = w
	npcs = people
	rng.seed = 1717
	spy = Infiltration.new(self)
	for it: Dictionary in world.interiors:
		var def: Dictionary = it.def
		if def.has("heist"):
			sites[def.id] = _site(it)
			order.append(def.id)
			_restock(sites[def.id])


## Un point de data/heists.gd dans la salle (plan retourné : la gauche passe à droite).
static func spot(o: Vector2, mirror: float, a: Array) -> Vector2:
	return o + Vector2(mirror - float(a[0]) if mirror > 0.0 else float(a[0]), float(a[1]))


static func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _site(it: Dictionary) -> Dictionary:
	var def: Dictionary = it.def
	var h: Dictionary = def.heist
	var o := Vector2(def.x, def.y)
	var cfg: Dictionary = DATA.SITES[def.id]
	var turn := float(h.get("mirror", 0.0))
	var site := {
		"id": def.id, "it": it, "h": h, "cfg": cfg, "level": int(cfg.level), "lv": DATA.LEVELS[int(cfg.level)],
		"kind": h.kind, "size": h.get("size", "jewelry"), "origin": o,
		"center": (it.inner as Rect2).get_center(), "crime": cfg.crime, "gang": h.get("gang", ""), "mirror": turn,
		"showcases": [], "loot": [], "cameras": [], "fuse": _v(h.fuse_at) if h.has("fuse_at") else o + _v(h.fuse),
		# Dans la rue : là où l'on arrive, où la police vient, et la plaque d'égout.
		"street": world.halls.street((it.inner as Rect2).get_center()) if def.has("hall") else (it.door_outside as Vector2),
		"hatch_out": _v(h.hatch_at) if h.has("hatch_at") else Vector2.INF, "blown": false,
		"power_off": 0.0, "alarm": false, "face_t": -999.0, "drill": {}, "director_t": -1.0,
		"guards": [], "director": null, "notice": 0.0, "open": true, "people_open": -1,
		"broken": {}, "noise": {}, "dirty": false, "empty": false,
		"begun": {}, "heat": 0.0, "seen_by": "", "safe_left": [], "shutter_t": -1.0, "shutter": false, "badge": false, "backup_off": false, "look": 0.0, "lasers": [],
	}
	site.merge(Infiltration.fresh())
	for f: Dictionary in def.furniture:
		if f.kind == "showcase":
			site.showcases.append({"rect": Rect2(f.x, f.y, f.w, f.h), "broken": false, "value": 0, "hits": 0})
	for l: Array in cfg.get("loot", h.get("loot", [])):
		site.loot.append({"kind": l[0], "pos": o + Vector2(l[1], l[2]), "taken": false, "value": 0})
	for c: Array in cfg.cameras:
		var p := spot(o, turn, c)
		var dir := (spot(o, turn, [c[2], c[3]]) - p).angle()
		site.cameras.append({"pos": p, "base": dir, "dir": dir, "sees": false, "phase": site.cameras.size() * 1.7})
	for l: Dictionary in cfg.lasers:
		var one := l.duplicate()
		one.a = spot(o, turn, l.a)
		one.b = spot(o, turn, l.b)
		if turn > 0.0 and one.has("slide"):
			one.slide = [-float(l.slide[0]), l.slide[1]]
		site.lasers.append(one)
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
	var h: Dictionary = site.cfg
	site.safe_left = (h.safe as Array).duplicate()
	for sc: Dictionary in site.showcases:
		sc.broken = false
		sc.hits = 0
		sc.value = rng.randi_range(int(h.jewels[0]), int(h.jewels[1])) if h.has("jewels") else 0
	for l: Dictionary in site.loot:
		l.taken = false
		var range_v: Array = h.get(l.kind, [1000, 1000])
		l.value = rng.randi_range(int(range_v[0]), int(range_v[1]))
	_set_door(site, "vault_door", false)
	site.blown = false
	if not Infiltration.grand(site):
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
		cooldowns[site.id] = float(site.lv.days) * DAY
		done[site.id] = int(done.get(site.id, 0)) + 1
		# Le plan, les rondes et le code changent après un coup.
		tips.erase(site.id)


func snapshot() -> Dictionary:
	return cooldowns.duplicate()


## Repérages, coups de pouce et coups réussis (sauvegardés à part, version 17).
func memory() -> Dictionary:
	return {"known": known.duplicate(true), "tips": tips.duplicate(true), "done": done.duplicate()}


func recall(m: Dictionary) -> void:
	known = (m.get("known", {}) as Dictionary).duplicate(true)
	tips = (m.get("tips", {}) as Dictionary).duplicate(true)
	done = (m.get("done", {}) as Dictionary).duplicate()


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
	var at := world.halls.street(player.vehicle.pos2 if player.vehicle else player.pos2)
	for id: String in order:
		var site: Dictionary = sites[id]
		var d := at.distance_to(site.street)
		site.open = is_open.call(site.it.def.get("hours", []))
		var here: bool = inside == site.it
		# Le courant revient : si l'on est encore dans la boutique fermée, l'alarme sonne.
		if site.power_off > 0.0:
			site.power_off = float(site.power_off) - delta
			if site.power_off <= 0.0:
				version += 1
				var spare: bool = site.cfg.has("backup") and not site.backup_off
				if d < 40.0:
					events.append({"kind": "toast", "text": "Le groupe de secours a pris le relais : caméras et faisceaux sont rallumés !" if spare else "Le courant est revenu.", "time": 3.0})
				if here and not site.open and not site.alarm and not spare and not site.mute:
					_alarm(site, player, events, "Le courant revient : l'alarme sonne !")
		# L'entrée : ouverte aux heures d'ouverture, forcée, ou tant qu'on est dedans.
		_shutter(site, delta, player, here, events)
		_set_door(site, "gate", (site.open or site.broken.has("gate") or here) and not site.shutter)
		_set_door(site, "exit", not site.shutter)
		if d > FAR:
			_leave(site)
			continue
		if site.noise.has("t"):
			site.noise.t = float(site.noise.t) - delta
			if site.noise.t <= 0.0:
				site.noise = {}
		if d < NEAR:
			_staff(site)
		site.seen_by = ""
		_guards(site, delta, player, here, events)
		spy.update(site, delta, player, here, events)
		_cameras(site, delta, player, here, events)
		_witness(site, delta, player, here, events)
		_lasers(site, player, here, events)
		_scout(site, delta, player, here, events)
		_drill(site, delta, events)
		_director(site, delta, player, here, events)
		if site.seen_by == "" and not site.alarm and site.asked <= 0.0:
			site.heat = maxf(0.0, float(site.heat) - DATA.CALM * delta)
	_work(delta, player, events)
	return events


## Le joueur est loin : les gardes rentrent, les portes forcées sont réparées, l'alarme s'arrête,
## et si le casse a eu lieu il y a assez longtemps, tout est remis.
func _leave(site: Dictionary) -> void:
	_dismiss(site)
	site.face_t = -999.0
	site.heat = 0.0
	site.badge = false
	site.begun = {}
	spy.reset(site)
	if site.alarm or not site.broken.is_empty() or not site.drill.is_empty() or site.power_off > 0.0 or site.shutter:
		site.alarm = false
		site.shutter = false
		site.shutter_t = -1.0
		site.backup_off = false
		site.broken.clear()
		site.drill = {}
		site.power_off = 0.0
		site.director_t = -1.0
		if not Infiltration.grand(site):
			_set_door(site, "staff_door", false)
		version += 1
	# Un coffre ouvert et pas vidé : il est refermé, serrures remises.
	if not cooldowns.has(site.id) and not site.dirty and ((site.safe_left as Array).size() < (site.cfg.safe as Array).size() or has_door(site, "vault_door") and door_open(site, "vault_door")):
		_set_door(site, "vault_door", false)
		site.safe_left = (site.cfg.safe as Array).duplicate()
		site.blown = false
		version += 1
	if site.dirty and not cooldowns.has(site.id):
		_restock(site)
	elif cooldowns.has(site.id) and not site.empty:
		_empty(site)


func _dismiss(site: Dictionary) -> void:
	for n in site.guards:
		if is_instance_valid(n):
			npcs.npcs.erase(n)
			n.queue_free()
	site.guards = []
	spy.dismiss(site)
	if site.director and is_instance_valid(site.director):
		npcs.npcs.erase(site.director)
		(site.director as Npc).queue_free()
	site.director = null
	site.people_open = -1


## Gardes de jour et directeur aux heures d'ouverture ; vigile de nuit sinon.
func _staff(site: Dictionary) -> void:
	if int(site.people_open) == int(site.open) or site.alarm:
		return
	for g in site.guards:
		if is_instance_valid(g) and g.state in [Npc.State.CHASE, Npc.State.KNOCKED]:
			return
	_dismiss(site)
	site.people_open = int(site.open)
	var h: Dictionary = site.h
	var o: Vector2 = site.origin
	if site.open:
		for g: Array in site.cfg.guards:
			site.guards.append(_guard(site, spot(o, site.mirror, g), fposmod(180.0 - float(g[2]), 360.0) if site.mirror > 0.0 else float(g[2]), false))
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
	else:
		for k in (site.cfg.rounds as Array).size():
			var p: Array = site.cfg.rounds[k][0]
			var n := _guard(site, spot(o, site.mirror, p), 0.0, true)
			n.set_meta("badge", true)
			n.set_meta("night", true)
			n.set_meta("round", k)
			n.set_meta("leg", 1)
			site.guards.append(n)
	spy.hire(site)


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
	site.heat = 1.0
	site.asked = -1.0
	if float(site.lv.shutter) > 0.0 and not site.broken.has("shutter") and not site.mute:
		site.shutter_t = float(site.lv.shutter)
	var face: bool = not player.mask_on or _time - float(site.face_t) < RULES.FACE_MEMORY
	events.append({"kind": "alarm", "site": site.id, "crime": site.crime, "pos": site.street, "face": face,
		"gang": site.gang, "text": text})
	for g in site.guards:
		if is_instance_valid(g) and g.alive and g.state != Npc.State.KNOCKED:
			g.state = Npc.State.CHASE
			g.provoked = true
			g.set_meta("last_seen", _time)
			# On leur crie où il est : ils y courent, même s'ils ne l'ont pas vu eux-mêmes.
			if world.halls.together(g.pos2, player.pos2):
				g.set_meta("last_at", player.pos2)
			jolt(g, "alarm", player.pos2)
	spy.panic(site, "alarm", player.pos2)
	version += 1


## Il sursaute, crie, puis y va (_fight). why : « blast » (il se couvre d'abord) ou « alarm » (il vient de nous voir).
func jolt(g: Variant, why: String, at: Vector2) -> void:
	if not Fright.able(g) or g.has_meta("jolt"):
		return
	var n: Npc = g
	n.set_meta("jolt", FRIGHT.GUARD[why])
	n.set_meta("jolt_why", why)
	n.vel2 = Vector2.ZERO
	n.facing = (at - n.pos2).angle() if at.distance_to(n.pos2) > 0.3 else n.facing
	n.model.hands().work = "duck" if why == "blast" else ""
	if why == "alarm":
		n.model.hands().begin("startle")
		if world.halls.together(n.pos2, at) and world.clear_sight(n.pos2, at):
			npcs.fright.spot(n)
			if n.bubble_text == "":
				n.say(n.pick_line(FRIGHT.LINES.guard_alarm), 2.0, true)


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
	_open_staff(site)
	if keeper:
		keeper.say(keeper.pick_line(LINES.badge), 2.5, true)
	return true


func _open_staff(site: Dictionary) -> void:
	site.unlocked["staff_door"] = true
	_set_door(site, "staff_door", true)


## La porte par où l'on sort : celle de la salle quand on est dedans, celle de la rue sinon.
func way_out(site: Dictionary, here: bool) -> Rect2:
	return door_rect(site, "exit" if here and has_door(site, "exit") else "gate")


func _noise(site: Dictionary, p: Vector2) -> void:
	site.noise = {"pos": p, "t": 6.0}


## Le rideau de fer (niveaux 3 et plus) : il tombe quelque temps après l'alarme. Dessous, on attend que ce soit libre.
func _shutter(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	if float(site.shutter_t) < 0.0:
		return
	site.shutter_t = float(site.shutter_t) - delta
	if site.shutter_t >= 0.0:
		return
	if _rect_dist(way_out(site, here), player.pos2) < 0.7:
		site.shutter_t = 0.0
		return
	site.shutter_t = -1.0
	site.shutter = true
	version += 1
	# (Le fracas arrive quand il touche le sol : HeistView, étape 40.)
	if here:
		events.append({"kind": "toast", "text": "Le rideau de fer est tombé ! Il faut le relever pour sortir.", "time": 3.0})


# ————————————————————————— Être vu —————————————————————————

## Ce qui arrête le regard dans la boutique : cloisons et portes fermées (les comptoirs et les vitrines sont bas).
func _blinds(site: Dictionary) -> Array:
	var out := []
	for f: Dictionary in site.it.def.furniture:
		if f.kind == "wall":
			out.append(Rect2(f.x, f.y, f.w, f.h))
		elif f.kind == "prop" and String(f.model) in ["hl_column_0", "hl_statue_0", "hl_cabinet_0"]:
			out.append(Rect2(f.x, f.y, f.w, f.h))
	for kind in ["staff_door", "guard_door", "tech_door", "sas_door", "vault_door"]:
		if has_door(site, kind) and not door_open(site, kind):
			out.append(door_rect(site, kind))
	return out


## Jusqu'où porte un regard depuis p dans la direction a (au plus far), arrêté par les murs. L'écran dessine
## exactement cette zone : hors de la lumière, on n'est pas vu.
func sight(site: Dictionary, blinds: Array, p: Vector2, a: float, far: float) -> float:
	var d := Vector2.from_angle(a)
	var inner: Rect2 = site.it.inner
	var t := far
	if inner.grow(0.05).has_point(p):
		for k in 2:
			if absf(d[k]) > 1e-4:
				var lim: float = ((inner.end[k] if d[k] > 0.0 else inner.position[k]) - p[k]) / d[k]
				if lim > 0.0:
					t = minf(t, lim)
	for r: Rect2 in blinds:
		var lo := 0.0
		var hi := t
		for k in 2:
			if absf(d[k]) < 1e-4:
				if p[k] < r.position[k] or p[k] > r.end[k]:
					hi = -1.0
				continue
			var t1 := (r.position[k] - p[k]) / d[k]
			var t2 := (r.end[k] - p[k]) / d[k]
			lo = maxf(lo, minf(t1, t2))
			hi = minf(hi, maxf(t1, t2))
		if lo < hi:
			t = lo
	return t


func _lit(site: Dictionary, p: Vector2, dir: float, half: float, far: float, target: Vector2) -> bool:
	var rel := target - p
	var d := rel.length()
	if d > far or absf(angle_difference(dir, rel.angle())) > half:
		return false
	return d <= sight(site, _blinds(site), p, rel.angle(), far) + 0.05


## Quelqu'un ou une caméra nous a dans son champ : la jauge monte, plus vite de près. Pleine : l'alarme.
func _spotted(site: Dictionary, by: String, near: float, time: float, delta: float, player: Player, events: Array) -> void:
	if site.alarm:
		return
	site.seen_by = by
	site.heat = float(site.heat) + delta / time * lerpf(0.75, 1.5, near)
	if site.heat >= 1.0:
		if spy.ask_out(site, by, player, events):
			return
		_alarm(site, player, events, {"cam": "Une caméra t'a filmé : l'alarme sonne !", "desk": "Le directeur a appuyé sur l'alarme !", "keeper": "On t'a vu faire : l'alarme sonne !", "staff": "Un employé t'a vu : il donne l'alarme !", "public": "Un client t'a vu forcer la porte : il crie !", "vault": "On a vu le coffre ouvert : l'alarme sonne !"}.get(by, "Le vigile t'a vu : il donne l'alarme !"))


## De jour, celui qui tient le comptoir voit qu'on trafique ses serrures ou ses vitrines.
func _witness(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	if not here or not site.open or site.alarm or work.is_empty() or work.what == "code" or work.get("calm", false):
		return
	var k := npcs.keeper_of(site.it)
	# (Au guichet d'une grande banque, il regarde le hall : il n'a pas d'yeux dans le dos.)
	if k and k.alive and k.visible and not k.has_meta("hands_up") and _sees(k, player.pos2, 9.0, 1.5 if Infiltration.grand(site) else PI):
		_spotted(site, "keeper", 0.0, 1.1, delta, player, events)
		return
	# Un client ou un employé tourné vers la porte qu'il force : il n'en croit pas ses yeux, puis il crie.
	for n in site.staff + site.public:
		if Fright.able(n) and not n.has_meta("cowed") and not (n.has_meta("visitor") and n.get_meta("visitor").act == "phone") and _sees(n, player.pos2, 7.0, 1.1):
			n.vel2 = Vector2.ZERO
			n.facing = rotate_toward(n.facing, (player.pos2 - n.pos2).angle(), 4.0 * delta)
			_spotted(site, "public" if n.has_meta("visitor") else "staff", 0.0, 2.2, delta, player, events)
			if site.alarm:
				npcs.fright.spot(n)
			return


## Derrière la porte de service ou dans le coffre : personne n'a rien à y faire, même de jour.
func off_limits(site: Dictionary, p: Vector2) -> bool:
	return has_door(site, "staff_door") and (site.it.inner as Rect2).has_point(p) and p.y < door_rect(site, "staff_door").position.y


# ————————————————————————— Faisceaux laser —————————————————————————

## Où est ce faisceau, et est-il allumé ? {a, b, on, low}.
func beam(site: Dictionary, i: int) -> Dictionary:
	var l: Dictionary = site.lasers[i]
	var on: bool = site.power_off <= 0.0 and not site.open and not site.alarm and not site.mute
	if on and l.has("on"):
		on = fposmod(_time + float(l.get("at", 0.0)), float(l.on) + float(l.off)) < float(l.on)
	var shift := Vector2.ZERO
	if l.has("slide"):
		shift = _v(l.slide) * (0.5 - 0.5 * cos(TAU * _time / float(l.time)))
	return {"a": l.a + shift, "b": l.b + shift, "on": on, "low": l.get("low", false)}


func _lasers(site: Dictionary, player: Player, here: bool, events: Array) -> void:
	if not here or not player.alive:
		return
	for i in site.lasers.size():
		var l := beam(site, i)
		if not l.on or (l.low and player.hop > DATA.LOW_BEAM):
			continue
		if Geometry2D.get_closest_point_to_segment(player.pos2, l.a, l.b).distance_to(player.pos2) < DATA.BEAM:
			_alarm(site, player, events, "Tu as coupé un faisceau : l'alarme sonne !")
			return


# ————————————————————————— Repérage —————————————————————————

## Ce que ce coup a comme protections (clés de DATA.FACTS), dans l'ordre où on les remarque.
func facts(site: Dictionary) -> Array:
	var c: Dictionary = site.cfg
	var out := ["cameras"]
	if not (c.guards as Array).is_empty():
		out.append("guards")
	if int(c.get("glass", 1)) > 1:
		out.append("glass")
	if not (c.safe as Array).is_empty():
		out.append("double" if c.safe.size() > 1 else "safe")
	if not (c.lasers as Array).is_empty():
		out.append("lasers")
	if float(site.lv.shutter) > 0.0:
		out.append("shutter")
	if c.has("backup"):
		out.append("backup")
	if not (c.rounds as Array).is_empty():
		out.append("rounds")
	if Infiltration.grand(site) and int(site.level) >= 2:
		out.append("watcher")
	return out


## Les façons discrètes d'entrer ou de passer (clés de DATA.WAYS), dans une grande salle.
func ways(site: Dictionary) -> Array:
	return ["sewer", "badge", "uniform", "code", "panel"] if Infiltration.grand(site) else []


func knows(site: Dictionary, fact: String) -> bool:
	return (known.get(site.id, []) as Array).has(fact)


func has_tip(site: Dictionary, tip: String) -> bool:
	return (tips.get(site.id, []) as Array).has(tip)


func _learn(site: Dictionary, fact: String) -> void:
	if not knows(site, fact):
		known[site.id] = known.get(site.id, []) + [fact]


## De jour, sans arme ni masque, on regarde autour de soi : une protection remarquée toutes les deux secondes.
func _scout(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	if not here or not site.open or site.alarm or player.mask_on or player.weapon != "fists" or not player.alive:
		return
	site.look = float(site.look) + delta
	if site.look < DATA.LOOK_TIME:
		return
	site.look = 0.0
	for f: String in facts(site):
		if not f in ["rounds", "watcher"] and not knows(site, f):
			_learn(site, f)
			events.append({"kind": "toast", "text": "Repéré : %s." % (DATA.FACTS[f] as String).to_lower(), "time": 2.0})
			events.append({"kind": "scouted", "site": site.id})
			return
	# Puis les façons de passer, à force d'observer.
	for w: String in ways(site):
		if w in ["badge", "uniform"] and not knows(site, w):
			_learn(site, w)
			events.append({"kind": "toast", "text": "Remarqué : %s." % DATA.WAYS[w], "time": 3.0})
			events.append({"kind": "scouted", "site": site.id})
			return


## Un tuyau de La Fouine pour ce coup : son prix, ou -1 s'il n'a pas de sens ici ou qu'on l'a déjà.
func tip_price(site: Dictionary, tip: String) -> int:
	if has_tip(site, tip) or (tip == "rounds" and (site.cfg.rounds as Array).is_empty()) or (tip == "code" and not has_door(site, "staff_door")):
		return -1
	return int(DATA.TIPS[tip][1]) * int(site.level)


func buy_tip(site: Dictionary, tip: String) -> void:
	tips[site.id] = tips.get(site.id, []) + [tip]
	if tip == "plan":
		for f: String in facts(site) + ways(site):
			_learn(site, f)
	elif tip == "rounds":
		_learn(site, "rounds")
		if facts(site).has("watcher"):
			_learn(site, "watcher")
	version += 1


## Ce que l'on sait d'un coup, pour le téléphone et la fiche à l'approche :
## {id, name, level, gain, facts: [[texte, connu]], need: [[outil, possédé]], wait (s), done, tips, hours}.
func card(id: String, player: Player) -> Dictionary:
	var site: Dictionary = sites[id]
	var out := {"id": id, "name": String(site.it.def.name), "level": int(site.level), "gain": int(site.cfg.gain), "facts": [], "need": [],
		"wait": float(cooldowns.get(id, 0.0)), "done": int(done.get(id, 0)), "tips": tips.get(id, []), "hours": site.it.def.get("hours", [])}
	for f: String in facts(site):
		out.facts.append([DATA.FACTS[f], knows(site, f)])
	out.ways = ways(site).map(func(w: String) -> Array: return [DATA.WAYS_SHORT[w], knows(site, w)])
	var t: Array = player.tools
	out.need.append(["crochets ou pied-de-biche", t.has("picks") or t.has("crowbar")])
	if (site.cfg.safe as Array).size() > 1:
		out.need.append(["perceuse", t.has("drill")])
		out.need.append(["stéthoscope", t.has("scope")])
	elif not (site.cfg.safe as Array).is_empty():
		out.need.append(["stéthoscope, perceuse ou charge", t.has("scope") or t.has("drill") or t.has("charge")])
	else:
		out.need.append(["coupe-verre", t.has("cutter")])
	if int(site.cfg.gain) > RULES.BAG_CAP:
		out.need.append(["grand sac", t.has("big_bag")])
	return out


# ————————————————————————— Gardes —————————————————————————

func _guards(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	for g in site.guards:
		# (Un blessé emmené par l'ambulance n'existe plus.)
		if not is_instance_valid(g) or not g.alive or g.state == Npc.State.KNOCKED:
			continue
		if g.state != Npc.State.WALK and g.state != Npc.State.CHASE:
			g.state = Npc.State.CHASE if site.alarm or g.provoked else Npc.State.WALK
		g.punch_cooldown = maxf(0.0, g.punch_cooldown - delta)
		if g.state == Npc.State.CHASE:
			if not g.has_meta("jolt"):
				g.model.hands().work = ""
			_fight(site, g, delta, player, events)
		elif g.has_meta("watcher"):
			spy.watcher(site, g, delta, player, here, events)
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


## Par où passer : tout droit, ou autour des cloisons d'une grande salle.
func _via(g: Npc, to: Vector2) -> Vector2:
	return world.halls.toward(g.pos2, to) if world.halls.at(g.pos2) >= 0 else to


func _sees(g: Npc, target: Vector2, reach: float, half_angle := PI) -> bool:
	var rel := target - g.pos2
	if rel.length() > reach:
		return false
	if half_angle < PI and absf(angle_difference(g.facing, rel.angle())) > half_angle:
		return false
	# Par-dessus les comptoirs et les vitrines ; les cloisons et les portes fermées cachent.
	var site: Dictionary = sites[g.get_meta("heist_guard", g.get_meta("director", g.get_meta("interior", "")))]
	return rel.length() <= sight(site, _blinds(site), g.pos2, rel.angle(), reach) + 0.05


## Garde de jour à son poste : il remarque une arme sortie ou un masque dans la banque.
func _watch(site: Dictionary, g: Npc, delta: float, player: Player, here: bool, events: Array) -> void:
	var post: Vector2 = g.get_meta("post")
	if site.alarm and here and player.alive and player.vehicle == null and _sees(g, player.pos2, RULES.MASK_NOTICE, 1.4):
		# Revenu à son poste, il le revoit : c'est reparti.
		g.state = Npc.State.CHASE
		g.provoked = true
		g.set_meta("last_seen", _time)
		g.set_meta("last_at", player.pos2)
		jolt(g, "alarm", player.pos2)
		return
	if g.pos2.distance_to(post) > 0.4:
		_walk(g, _via(g, post), 1.6, delta)
	else:
		g.vel2 = Vector2.ZERO
		g.facing = rotate_toward(g.facing, float(g.get_meta("post_facing")), 3.0 * delta)
	spy.guard_eyes(site, g, delta, player, here, events)
	# On trafique une serrure ou une vitrine sous ses yeux.
	if here and player.alive and not work.is_empty() and not work.get("calm", false) and _sees(g, player.pos2, RULES.MASK_NOTICE):
		g.say(g.pick_line(LINES.alert), 2.0, true)
		_alarm(site, player, events)
		return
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
	var pts: Array = site.cfg.rounds[int(g.get_meta("round", 0))]
	if g.has_meta("scold"):
		g.remove_meta("scold")
	# Un collègue à terre dans sa lumière : il va le secouer, puis donne l'alerte.
	for other in site.guards:
		if other == g or not is_instance_valid(other) or other.state != Npc.State.KNOCKED:
			continue
		if not g.has_meta("found") and not _lit(site, g.pos2, g.facing, RULES.GUARD_HALF_ANGLE, RULES.GUARD_SIGHT, other.pos2):
			continue
		if not g.has_meta("found"):
			g.say(g.pick_line(LINES.found), 2.0, true)
		g.set_meta("found", float(g.get_meta("found", 0.0)) + delta)
		_walk(g, _via(g, other.pos2 + (g.pos2 - other.pos2).normalized() * 0.9), 2.4, delta)
		if float(g.get_meta("found")) > DATA.FOUND:
			_alarm(site, player, events, "Un vigile a trouvé son collègue : il donne l'alarme !")
		return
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
		to = spot(o, site.mirror, pts[leg % pts.size()])
		if g.pos2.distance_to(to) < 0.5:
			g.set_meta("leg", (leg + 1) % pts.size())
	if g.has_meta("heard") and g.pos2.distance_to(to) < 1.0:
		# Sur place : il éclaire autour de lui.
		g.vel2 = Vector2.ZERO
		g.facing += sin(_time * 1.8) * delta * 1.6
	else:
		_walk(g, _via(g, to), (1.2 if not Infiltration.grand(site) else 1.45) if not g.has_meta("heard") else 2.2, delta)
	if player.alive and player.vehicle == null and _lit(site, g.pos2, g.facing, RULES.GUARD_HALF_ANGLE, RULES.GUARD_SIGHT, player.pos2):
		var was: float = site.heat
		_spotted(site, "guard", 1.0 - g.pos2.distance_to(player.pos2) / RULES.GUARD_SIGHT, float(site.lv.spot), delta, player, events)
		if was < DATA.WARY and site.heat >= DATA.WARY:
			g.say(g.pick_line(LINES.hear), 1.5, true)
		if site.heat >= DATA.WARY:
			# Il s'approche pour voir : sortir de sa lumière le laisse chercher.
			_noise(site, player.pos2)
			g.facing = rotate_toward(g.facing, (player.pos2 - g.pos2).angle(), 2.0 * delta)


## Alerte : le garde poursuit (sans s'éloigner de sa banque) et tire.
func _fight(site: Dictionary, g: Npc, delta: float, player: Player, events: Array) -> void:
	var car := player.vehicle
	var target := car.pos2 if car else player.pos2
	if g.has_meta("jolt"):
		g.set_meta("jolt", float(g.get_meta("jolt")) - delta)
		g.set_meta("last_seen", _time)
		g.vel2 = Vector2.ZERO
		if g.get_meta("jolt") > 0.0:
			return
		g.model.hands().work = ""
		if g.get_meta("jolt_why") == "blast":
			g.say(g.pick_line(FRIGHT.LINES.guard_blast), 2.2, true)
			# Il court vers la fumée.
			if site.noise.has("pos"):
				g.set_meta("last_at", site.noise.pos)
		g.remove_meta("jolt")
	var d := g.pos2.distance_to(target)
	var sees := player.alive and d < 30.0 and world.halls.together(g.pos2, target) and world.clear_sight(g.pos2, target)
	if sees:
		g.set_meta("last_seen", _time)
	var post: Vector2 = g.get_meta("post")
	var inside := world.halls.at(g.pos2) >= 0 and world.halls.together(g.pos2, target)
	if inside and site.alarm and not sees and _time > float(g.get_meta("hunt", 0.0)):
		# « Il est par là ! » : la fouille se resserre.
		g.set_meta("hunt", _time + FRIGHT.HUNT)
		g.set_meta("last_at", target + Vector2.from_angle(rng.randf() * TAU) * FRIGHT.HUNT_NEAR)
	if _time - float(g.get_meta("last_seen", _time)) > (FRIGHT.CALM if inside else 12.0) or not player.alive:
		g.state = Npc.State.WALK
		g.provoked = false
		g.say(g.pick_line(LINES.calm), 2.0)
		return
	var goal := target if sees and d > 6.0 and target.distance_to(post) < 35.0 else (g.pos2 if sees else post)
	# Dans une grande salle, il va là où il l'a vu en dernier.
	if sees:
		g.set_meta("last_at", target)
	elif g.has_meta("last_at") and world.halls.together(g.pos2, target) and g.pos2.distance_to(g.get_meta("last_at")) > 1.5:
		goal = g.get_meta("last_at")
	_walk(g, _via(g, goal), 4.2, delta)
	if sees:
		g.facing = rotate_toward(g.facing, (target - g.pos2).angle(), 10.0 * delta)
	var pg: Dictionary = RULES.GUARD_PISTOL
	if sees and d < float(pg.range) and g.punch_cooldown <= 0.0 and ViewFrame.holds(target, g.pos2):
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
	if not n.has_meta("heist_guard") or n.state != Npc.State.WALK or n.has_meta("visitor"):
		return false
	if absf(angle_difference(n.facing, (from - n.pos2).angle())) < 1.9:
		return false
	n.state = Npc.State.KNOCKED
	n.struck = "drop"
	n.timer = 90.0
	n.vel2 = (n.pos2 - from).normalized() * 1.5
	n.say("Ugh…", 1.2, true)
	# Son badge ouvre la porte de service.
	if n.has_meta("badge") or not n.has_meta("clerk"):
		sites[n.get_meta("heist_guard")].badge = true
	return true


# ————————————————————————— Caméras —————————————————————————

func _cameras(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	var powered: bool = site.power_off <= 0.0 and not site.cams_off
	var watched := spy.watched(site)
	if watched != bool(site.get("watched", true)):
		site.watched = watched
		if here and not site.alarm and not watched and not site.cams_off:
			events.append({"kind": "toast", "text": "Plus personne devant les écrans : les caméras tournent pour rien.", "time": 3.0})
	for cam: Dictionary in site.cameras:
		if powered:
			cam.dir = float(cam.base) + float(site.lv.sweep[0]) * sin(TAU * _time / float(site.lv.sweep[1]) + float(cam.phase))
		cam.sees = powered and here and player.alive and _lit(site, cam.pos, cam.dir, RULES.CAMERA_HALF_ANGLE, DATA.CAMERA_REACH, player.pos2)
		if not cam.sees:
			continue
		if not player.mask_on:
			site.face_t = _time
			if site.alarm:
				events.append({"kind": "face"})
		if watched and (not site.open or off_limits(site, player.pos2) and not spy.passes(player)):
			_spotted(site, "cam", 1.0 - (cam.pos as Vector2).distance_to(player.pos2) / DATA.CAMERA_REACH, float(site.lv.cam), delta, player, events)


# ————————————————————————— Coffre —————————————————————————

func _drill(site: Dictionary, delta: float, events: Array) -> void:
	var dr: Dictionary = site.drill
	if dr.is_empty():
		return
	_noise(site, door_rect(site, "vault_door").get_center())
	if dr.jammed or work.get("what", "") == "hand":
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
		_unlocked(site, events)


## Une serrure du coffre a cédé : la suivante, ou la porte s'ouvre.
func _unlocked(site: Dictionary, events: Array) -> void:
	site.drill = {}
	site.safe_left.pop_front()
	version += 1
	events.append({"kind": "sound", "name": "port_clank", "db": -8.0})
	if not (site.safe_left as Array).is_empty():
		events.append({"kind": "toast", "text": "Le blindage est percé. Reste la molette.", "time": 3.0})
		return
	_set_door(site, "vault_door", true)
	events.append({"kind": "toast", "text": "Le coffre est ouvert ! Prends le butin.", "time": 3.0})


func drill_progress(site: Dictionary) -> float:
	var dr: Dictionary = site.drill
	return 0.0 if dr.is_empty() else clampf(float(dr.t) / float(dr.total), 0.0, 1.0)


func _director(site: Dictionary, delta: float, player: Player, here: bool, events: Array) -> void:
	var dir: Npc = site.director
	if dir == null or not is_instance_valid(dir):
		return
	if not dir.has_meta("fright"):
		npcs.set_present(dir, site.open)
	if site.director_t < 0.0:
		# On entre dans son bureau sans y être invité : il hésite, puis appuie sur l'alarme.
		if here and site.open and player.alive and off_limits(site, player.pos2) and dir.visible and not dir.has_meta("hands_up") and _sees(dir, player.pos2, 7.0, 1.2) \
				and not (spy.passes(player) and work.is_empty()):
			_spotted(site, "desk", 0.0, 2.2, delta, player, events)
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
		site.unlocked["sas_door"] = true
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
		"down", "sewer":
			# Par les égouts : HallSide joue la descente et la sortie.
			site.hatch = true
			version += 1
			events.append({"kind": "pass", "site": c.site, "down": c.what == "down"})
		"unjam":
			site.drill.jammed = false
			version += 1
			events.append({"kind": "sound", "name": "punch", "db": -10.0})
		"drill":
			_place_drill(site, player, events)
		"director":
			var dir: Npc = site.director
			dir.set_meta("hands_up", true)
			dir.vel2 = Vector2.ZERO
			dir.remove_meta("seated")
			dir.model.hands().work = ""
			dir.facing = (player.pos2 - dir.pos2).angle()
			dir.say(dir.pick_line(LINES.director), 2.5, true)
			site.director_t = 0.0
			# L'alarme silencieuse part tout de suite.
			_alarm(site, player, events)
		_:
			_begin(site, c, player)
	return events


## La perceuse est posée : elle avance seule (et se coince), ou bien plus vite tenue en main.
func _place_drill(site: Dictionary, player: Player, events: Array) -> void:
	var total: float = site.lv.drill
	var jams := []
	for k in RULES.DRILL_JAMS:
		jams.append(total * (0.25 + 0.5 * k / maxf(1.0, RULES.DRILL_JAMS - 1)) + rng.randf_range(-2.0, 2.0))
	site.drill = {"t": 0.0, "total": total, "jams": jams, "jammed": false}
	version += 1
	events.append({"kind": "toast", "text": "La perceuse mord. Prends-la en main pour aller bien plus vite.", "time": 3.0})
	_noisy(site, player, events)


## Commence un geste : à la main (HeistTouch) ou simplement chronométré.
func _begin(site: Dictionary, c: Dictionary, player: Player) -> void:
	work = {"site": c.site, "what": c.what, "index": c.get("index", -1), "t": 0.0, "total": c.get("time", 1.0),
		"pos": player.pos2, "text": c.doing, "calm": c.what == "grab" and site.alarm or bool(c.get("calm", false)), "c": c}
	var lv: Dictionary = site.lv
	match String(c.get("by", "")):
		"pick":
			work.touch = HeistTouch.pick(int(lv.pins), float(lv.green))
		"dial":
			work.touch = HeistTouch.dial(int(lv.dial), float(lv.near), 1 if has_tip(site, "code") else 0)
		"hand":
			work.touch = HeistTouch.hold("drill", float(site.drill.total) / 2.5, float(lv.band), drill_progress(site))
		"cut":
			work.touch = HeistTouch.hold("cut", 2.6 + 0.5 * int(site.level), float(lv.band))
	if work.has("touch"):
		# On reprend où l'on en était : les goupilles et les chiffres trouvés le restent.
		var key := "%s%d%s" % [c.what, int(c.get("index", -1)), c.get("door", "")]
		if site.begun.has(key) and c.what != "hand":
			work.touch = site.begun[key]
			work.touch.stuck = 0.0
		else:
			site.begun[key] = work.touch
			work.touch.rng.seed = rng.randi()
			if work.touch.kind in ["pick", "dial"]:
				work.touch._aim()
	if work.has("touch") or c.what in ["copy", "screens", "mute", "guise", "hatch", "plant", "combo", "badge", "handle"]:
		var to := _target(site, c, player.pos2) - player.pos2
		if to.length() > 0.1:
			player.facing = to.angle()


## Ce que l'on trafique, pour s'y tourner.
func _target(site: Dictionary, c: Dictionary, player_at := Vector2.ZERO) -> Vector2:
	match String(c.what):
		"gate": return door_rect(site, "gate").get_center()
		"staff", "handle": return door_rect(site, c.get("door", "staff_door")).get_center()
		"dial", "hand": return door_rect(site, "vault_door").get_center()
		"cut": return (site.showcases[int(c.index)].rect as Rect2).get_center()
		"copy": return spy.point(site, "computer") + Vector2(0, 0.9)
		"screens": return spy.point(site, "monitors") + Vector2(0, -0.9)
		"mute": return spy.point(site, "panel") + Vector2(0, -0.9)
		"guise": return spy.point(site, "lockers") + Vector2(0, -0.9)
		"hatch": return site.hatch_out
		"plant", "combo": return door_rect(site, "vault_door").get_center()
		"badge": return (c.npc as Npc).pos2 if is_instance_valid(c.get("npc")) else player_at
	return site.center


## Le geste à la main en cours (l'écran le montre, le joueur ne marche plus), ou null.
func touch() -> HeistTouch:
	return work.get("touch", null)


## Le joueur lâche tout.
func cancel() -> void:
	work = {}


## Ce qu'il y a à faire ici (le plus proche d'abord) : {site, what, label, text, can, why, by ou time, doing, index}.
func _choice(player: Player, inside) -> Dictionary:
	if player.vehicle or not work.is_empty() or not player.alive:
		return {}
	var p := player.pos2
	var crowbar: bool = player.tools.has("crowbar")
	var picks: bool = player.tools.has("picks")
	for id: String in order:
		var site: Dictionary = sites[id]
		if p.distance_to(site.center) > 30.0 and p.distance_to(site.street) > 30.0:
			continue
		var here: bool = inside == site.it
		# Boîtier électrique, dehors.
		if p.distance_to(site.fuse) < REACH and site.power_off <= 0.0:
			var spent: bool = site.broken.has("fuse") and site.cfg.has("backup")
			return {"site": id, "what": "fuse", "label": "Couper", "text": "Couper le courant (caméras, faisceaux, alarme)", "can": not spent,
				"why": "Le groupe de secours a pris le relais : il est à l'intérieur, dans le local technique.",
				"time": RULES.FUSE_WORK, "doing": "Tu coupes les fils…"}
		# Le rideau de fer, d'un côté ou de l'autre.
		if site.shutter and _rect_dist(way_out(site, here), p) < 1.6:
			return {"site": id, "what": "lift", "label": "Relever", "text": "Relever le rideau de fer", "can": true,
				"time": DATA.LIFT.crowbar if crowbar else DATA.LIFT.hands, "doing": "Tu relèves le rideau…"}
		# L'entrée fermée à clé.
		if has_door(site, "gate") and not door_open(site, "gate") and _rect_dist(door_rect(site, "gate"), p) < 1.6:
			return _lock(id, "gate", picks, crowbar, "la porte", "Fermé à clé. Le receleur des docks vend des crochets et des pieds-de-biche.")
		var sly := spy.choice(site, player, here)
		if not sly.is_empty():
			return sly
		if not here:
			continue
		var vault := door_rect(site, "vault_door")
		if vault.size != Vector2.ZERO and not door_open(site, "vault_door") and _rect_dist(vault, p) < 1.8:
			if not site.drill.is_empty():
				if site.drill.jammed:
					return {"site": id, "what": "unjam", "label": "Débloquer", "text": "Débloquer la perceuse", "can": true}
				return {"site": id, "what": "hand", "by": "hand", "label": "Doser", "text": "Prendre la perceuse en main", "can": true, "doing": "Tu perces le coffre…"}
			var known_code := spy.vault(site, player)
			if not known_code.is_empty():
				return known_code
			var drill: bool = player.tools.has("drill")
			var next := String(site.safe_left[0]) if not (site.safe_left as Array).is_empty() else "drill"
			if next == "dial" and player.tools.has("scope"):
				return {"site": id, "what": "dial", "by": "dial", "label": "Écouter", "can": true, "doing": "Tu écoutes la molette…",
					"text": "Trouver la combinaison au stéthoscope" + (" (frapper : %s)" % ("charge" if player.tools.has("charge") else "perceuse") if drill or player.tools.has("charge") else "")}
			return {"site": id, "what": "drill", "label": "Percer" if drill else "Coffre",
				"text": ("Percer le blindage" if next == "drill" else "Poser la perceuse sur le coffre (bruyant)") if drill else "Coffre fermé",
				"can": drill, "why": "Il faut une perceuse%s (receleur), ou faire ouvrir le coffre par le directeur." % ("" if next == "drill" else " ou un stéthoscope")}
		# Porte du personnel.
		if not Infiltration.grand(site) and has_door(site, "staff_door") and not door_open(site, "staff_door") and _rect_dist(door_rect(site, "staff_door"), p) < 1.4:
			if site.badge:
				return {"site": id, "what": "code", "label": "Badge", "text": "Ouvrir avec le badge du garde", "can": true, "time": 0.6, "doing": "Tu passes le badge…"}
			if has_tip(site, "code"):
				return {"site": id, "what": "code", "label": "Code", "text": "Taper le code de La Fouine", "can": true, "time": 0.8, "doing": "Tu tapes le code…"}
			return _lock(id, "staff", picks, crowbar, "la porte du personnel", "Fermée à clé : des crochets, un pied-de-biche, ou le badge (braque le guichetier, ou assomme un garde).")
		# Le groupe de secours.
		if site.cfg.has("backup") and not site.backup_off and p.distance_to(spot(site.origin, site.mirror, site.cfg.backup)) < REACH:
			return {"site": id, "what": "backup", "label": "Couper", "text": "Éteindre le groupe de secours", "can": true,
				"time": RULES.FUSE_WORK, "doing": "Tu éteins le groupe…"}
		# Le directeur, arme en main.
		var dir = site.director
		if dir != null and is_instance_valid(dir) and (dir as Npc).visible and site.director_t < 0.0 and player.weapon != "fists" \
				and vault.size != Vector2.ZERO and not door_open(site, "vault_door") and p.distance_to((dir as Npc).pos2) < 2.6:
			return {"site": id, "what": "director", "label": "Menacer", "text": "Menacer le directeur (il ouvre le coffre)", "can": true}
		# Le butin du coffre.
		for i in site.loot.size():
			var l: Dictionary = site.loot[i]
			if not l.taken and p.distance_to(l.pos) < 1.3:
				return {"site": id, "what": "grab", "index": i, "label": "Prendre",
					"text": "Prendre %s (%d €)" % [{"gold": "les lingots", "crown": "le diadème"}.get(l.kind, "les billets"), int(l.value)], "can": player.bag_room() > 0,
					"why": "Ton sac est plein. Va revendre au receleur.",
					"time": RULES.GRAB_TIME, "doing": "Tu remplis le sac…"}
		# Une vitrine à découper sans bruit.
		if player.tools.has("cutter") and not mine.call(id):
			for i in site.showcases.size():
				if not site.showcases[i].broken and _rect_dist(site.showcases[i].rect, p) < 0.9:
					return {"site": id, "what": "cut", "by": "cut", "index": i, "label": "Découper", "text": "Découper la vitre sans bruit",
						"can": player.bag_room() > 0, "why": "Ton sac est plein. Va revendre au receleur.", "doing": "Tu découpes la vitre…"}
	return {}


## Une porte fermée à clé : crochets d'abord (silencieux), sinon pied-de-biche (rapide, bruyant).
func _lock(id: String, what: String, picks: bool, crowbar: bool, name: String, why: String) -> Dictionary:
	if picks:
		return {"site": id, "what": what, "by": "pick", "label": "Crocheter", "can": true, "doing": "Tu crochètes la serrure…",
			"text": "Crocheter %s%s" % [name, " (frapper : pied-de-biche)" if crowbar else ""]}
	return {"site": id, "what": what, "label": "Forcer" if crowbar else "Fermé", "can": crowbar, "why": why, "loud": true,
		"text": ("Forcer %s au pied-de-biche" % name) if crowbar else "Fermé à clé",
		"time": RULES.CROWBAR_TIME, "doing": "Tu forces la porte…"}


## Geste en cours : il faut rester sur place.
func _work(delta: float, player: Player, events: Array) -> void:
	if work.is_empty():
		return
	if player.vehicle or not player.alive or player.stun_time > 0.0 or player.pos2.distance_to(work.pos) > 1.2:
		work = {}
		events.append({"kind": "toast", "text": "Interrompu.", "time": 1.2})
		return
	var site: Dictionary = sites[work.site]
	var what: String = work.what
	var hand := touch()
	if hand:
		if not _handle(site, hand, delta, player, events):
			return
	else:
		work.t = float(work.t) + delta
		if work.t < float(work.total):
			return
	var index: int = work.index
	var made: Dictionary = work.get("c", {})
	work = {}
	if spy.finish(site, made, player, events):
		return
	match what:
		"fuse":
			site.power_off = float(site.lv.power)
			site.broken["fuse"] = true
			version += 1
			events.append({"kind": "crime", "crime": "burglary", "pos": site.fuse})
			events.append({"kind": "toast", "text": "Courant coupé : caméras, faisceaux et alarme éteints pendant %d min %02d." % [
				int(site.power_off) / 60, int(site.power_off) % 60], "time": 3.0})
			events.append({"kind": "sound", "name": "taser", "db": -8.0})
		"gate":
			site.broken["gate"] = true
			_set_door(site, "gate", true)
			events.append({"kind": "crime", "crime": "burglary", "pos": door_rect(site, "gate").get_center()})
			_opened(site, hand != null, player, events)
		"staff":
			site.broken[made.get("door", "staff_door")] = true
			_set_door(site, made.get("door", "staff_door"), true)
			_opened(site, hand != null, player, events)
		"code":
			_open_staff(site)
			events.append({"kind": "sound", "name": "door_swing", "db": -8.0})
		"lift":
			site.shutter = false
			site.broken["shutter"] = true
			site.broken["gate"] = true
			_set_door(site, "gate", true)
			events.append({"kind": "sound", "name": "port_clank", "db": -4.0})
		"backup":
			site.backup_off = true
			site.power_off = maxf(float(site.power_off), RULES.POWER_CUT)
			version += 1
			events.append({"kind": "toast", "text": "Groupe de secours éteint : plus rien ne se rallume avant %d min %02d." % [
				int(site.power_off) / 60, int(site.power_off) % 60], "time": 3.0})
			events.append({"kind": "sound", "name": "taser", "db": -8.0})
		"dial", "hand":
			_unlocked(site, events)
		"cut":
			_emptied(site, site.showcases[index], player, events)
			events.append({"kind": "sound", "name": "door_bell", "db": -14.0})
		"grab":
			var l: Dictionary = site.loot[index]
			var got := player.add_loot("jewels" if l.kind == "crown" else String(l.kind), int(l.value))
			l.value = int(l.value) - got
			if int(l.value) <= 0:
				l.taken = true
			version += 1
			_taken(site)
			events.append({"kind": "loot", "value": got, "pos": l.pos, "what": l.kind})
			events.append({"kind": "sound", "name": "buy", "db": -8.0})
			if int(l.value) > 0:
				events.append({"kind": "toast", "text": "Sac plein ! Il reste %d € ici." % int(l.value), "time": 2.5})


## Un pas du geste à la main. Vrai quand il est réussi.
func _handle(site: Dictionary, hand: HeistTouch, delta: float, player: Player, events: Array) -> bool:
	var what: String = work.what
	if what == "hand":
		if site.drill.is_empty():
			work = {}
			return false
		_noise(site, player.pos2)
	for e: String in hand.step(delta, float(hands.turn), bool(hands.press), bool(hands.held)):
		match e:
			"done":
				return true
			"click":
				events.append({"kind": "sound", "name": "gear_shift", "db": -8.0})
				events.append({"kind": "touch", "good": true})
			"slip":
				# Un petit bruit : le vigile l'entend, pas l'alarme.
				_noise(site, player.pos2)
				events.append({"kind": "sound", "name": "port_forks", "db": -14.0})
				events.append({"kind": "touch", "good": false})
			"noise":
				events.append({"kind": "sound", "name": "crash", "db": -10.0})
				if what == "cut":
					# Trop appuyé : la vitre éclate.
					var sc: Dictionary = site.showcases[int(work.index)]
					work = {}
					events.append({"kind": "shards", "pos": (sc.rect as Rect2).get_center()})
					_emptied(site, sc, player, events)
					_noisy(site, player, events)
					return false
				events.append({"kind": "toast", "text": "Trop chaud ! La mèche refroidit.", "time": 1.6})
	if what == "hand":
		site.drill.t = hand.progress * float(site.drill.total)
	return false


## Une porte vient de céder : sans bruit aux crochets, avec fracas au pied-de-biche.
func _opened(site: Dictionary, quiet: bool, player: Player, events: Array) -> void:
	events.append({"kind": "sound", "name": "door_swing" if quiet else "crash", "db": -8.0})
	if not quiet:
		_noisy(site, player, events)


## Le contenu d'une vitrine passe dans le sac.
func _emptied(site: Dictionary, sc: Dictionary, player: Player, events: Array) -> void:
	sc.broken = true
	version += 1
	var got := player.add_loot("jewels", int(sc.value))
	sc.value = int(sc.value) - got
	_taken(site)
	if got > 0:
		events.append({"kind": "loot", "value": got, "pos": (sc.rect as Rect2).get_center(), "what": "jewels"})
	elif int(sc.value) > 0:
		events.append({"kind": "toast", "text": "Ton sac est plein !", "time": 2.0})


## Un bruit fort (porte forcée, vitre, perceuse) : le jour, le personnel donne l'alarme ; la nuit,
## l'alarme sonne si le courant n'est pas coupé, sinon le vigile vient voir.
func _noisy(site: Dictionary, player: Player, events: Array) -> void:
	_noise(site, player.pos2)
	if site.open or site.power_off <= 0.0 and not site.mute:
		_alarm(site, player, events, "" if site.open else "L'alarme sonne !")


## Progression du geste en cours, pour l'écran : [phrase, 0..1] ou [].
func progress() -> Array:
	if work.is_empty() or touch():
		return []
	return [work.text, clampf(float(work.t) / float(work.total), 0.0, 1.0)]


# ————————————————————————— Vitrines —————————————————————————

## Le joueur frappe ou tire : une vitrine touchée vole en éclats, les bijoux vont dans le sac.
## traces : segments des balles ([from, to]) ; vide pour un coup au corps à corps.
func strike(player: Player, inside, traces: Array) -> Array:
	var events := []
	if traces.is_empty() and _brute(player, inside, events):
		return events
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
		sc.hits = int(sc.hits) + 1
		events.append({"kind": "sound", "name": "crash", "db": -4.0})
		if int(sc.hits) < int(site.cfg.get("glass", 1)):
			# Vitrine blindée : elle s'étoile d'abord.
			events.append({"kind": "toast", "text": "Vitre blindée : encore %d." % (int(site.cfg.glass) - int(sc.hits)), "time": 1.2})
		else:
			events.append({"kind": "shards", "pos": r.get_center()})
			_emptied(site, sc, player, events)
		_noisy(site, player, events)
		break
	return events


## Frapper une porte fermée (pied-de-biche) ou un coffre (perceuse) : la manière forte, quand on a aussi l'outil discret.
func _brute(player: Player, inside, events: Array) -> bool:
	var c := _choice(player, inside)
	if c.is_empty() or not c.can:
		return false
	var site: Dictionary = sites[c.site]
	if c.what in ["gate", "staff"] and c.get("by", "") == "pick" and player.tools.has("crowbar"):
		_begin(site, {"site": c.site, "what": c.what, "door": c.get("door", "staff_door"), "time": RULES.CROWBAR_TIME, "doing": "Tu forces la porte…"}, player)
		return true
	if c.what in ["dial", "drill", "combo"] and player.tools.has("charge"):
		_begin(site, spy.plant(site), player)
		return true
	if c.what in ["dial", "combo"] and player.tools.has("drill"):
		_place_drill(site, player, events)
		return true
	return false
