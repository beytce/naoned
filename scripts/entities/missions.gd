class_name Missions
extends RefCounted
## Moteur des missions (étape 20.7) : lit data/missions.gd, suit l'étape en cours et dit au jeu ce
## qui se passe (événements). Aucun affichage ici ; le jeu résout les lieux (resolve) et fait
## apparaître les personnages.
##
## Événements renvoyés par update() et les autres fonctions :
##   {kind: "step", text}                 — nouvel objectif
##   {kind: "dialogue", lines}            — un dialogue à montrer (le jeu rappelle dialogue_done())
##   {kind: "spawn", step, at, name, look} — faire apparaître la cible d'une étape « knock »
##   {kind: "wanted", stars}              — la police recherche le joueur
##   {kind: "take_car"}                   — la voiture livrée est reprise
##   {kind: "done", id, title, reward, outro}
##   {kind: "failed", title, why}

const DATA := preload("res://data/missions.gd")

## Missions terminées (ids).
var done: Array = []
## Mission en cours : {id, step, time_left, target (Vector2), waiting (dialogue en cours), npc}.
var active := {}
## Numéros reçus sur le téléphone (ids de DATA.PHONE) et messages [{from, text}].
var phone_contacts: Array = []
var messages: Array = []
## Lieu → position (Vector2), fourni par le jeu.
var resolve: Callable


func title_of(id: String) -> String:
	return String(DATA.MISSIONS.get(id, {}).get("title", id))


## Missions qu'un donneur peut proposer maintenant (« gaston », « phone:pivoine »…).
func offers(giver: String, rep: Reputation) -> Array:
	var out := []
	if not active.is_empty():
		return out
	for id: String in DATA.MISSIONS:
		var m: Dictionary = DATA.MISSIONS[id]
		if m.giver != giver or done.has(id):
			continue
		var req: Dictionary = m.get("requires", {})
		var ok := true
		for g: String in req.get("rep", {}):
			ok = ok and rep.get_rep(g) >= int(req.rep[g])
		for d: String in req.get("done", []):
			ok = ok and done.has(d)
		if ok:
			out.append(id)
	out.sort()
	return out


func intro(id: String) -> Array:
	return DATA.MISSIONS[id].get("intro", [])


func start(id: String) -> Array:
	active = {"id": id, "step": -1, "time_left": 0.0, "target": Vector2.INF, "waiting": false, "npc": null}
	return _next()


func step_def() -> Dictionary:
	if active.is_empty() or active.step < 0:
		return {}
	var steps: Array = DATA.MISSIONS[active.id].steps
	return steps[active.step] if active.step < steps.size() else {}


## Le texte de l'objectif (avec le temps restant s'il y en a un).
func objective_text() -> String:
	var s := step_def()
	if s.is_empty():
		return ""
	var t := String(s.get("text", ""))
	if float(s.get("time", 0.0)) > 0.0:
		t += "  ·  %d:%02d" % [int(active.time_left) / 60, int(active.time_left) % 60]
	return t


func target() -> Vector2:
	return active.get("target", Vector2.INF) if not active.is_empty() else Vector2.INF


## ctx : {pos, vehicle (Vehicle ou null), stars, alive}.
func update(delta: float, ctx: Dictionary) -> Array:
	if active.is_empty() or active.waiting:
		return []
	var s := step_def()
	if s.is_empty():
		return []
	if float(s.get("time", 0.0)) > 0.0:
		active.time_left -= delta
		if active.time_left <= 0.0:
			return fail("Trop tard.")
	var pos: Vector2 = ctx.pos
	var car: Vehicle = ctx.get("vehicle")
	match String(s.kind):
		"goto":
			if pos.distance_to(active.target) < float(s.get("radius", 5.0)) and (car != null or not s.get("in_car", false)):
				return _next()
		"steal_car":
			if car != null and car.kind not in ["rental", "home"] and not car.two_wheels:
				return _next()
		"deliver":
			if car != null and not car.two_wheels and pos.distance_to(active.target) < float(s.get("radius", 6.0)):
				if s.get("clean", false) and int(ctx.get("stars", 0)) > 0:
					return []
				var out := [{"kind": "take_car"}]
				out.append_array(_next())
				return out
		"lose_police":
			if int(ctx.get("stars", 0)) == 0:
				return _next()
		"knock":
			var n: Npc = active.get("npc")
			if n == null or not is_instance_valid(n):
				return []
			active.target = n.pos2
			if not n.alive:
				if s.get("spare", false):
					return fail("Il ne fallait pas le tuer.")
				return _next()
			if n.state == Npc.State.KNOCKED:
				return _next()
	return []


## Le jeu a fini de montrer le dialogue d'une étape « talk ».
func dialogue_done() -> Array:
	if active.is_empty() or not active.waiting:
		return []
	active.waiting = false
	return _next()


## La cible d'une étape « knock » est apparue.
func set_npc(n: Npc) -> void:
	if not active.is_empty():
		active.npc = n


func fail(why: String) -> Array:
	if active.is_empty():
		return []
	var t := title_of(active.id)
	active = {}
	return [{"kind": "failed", "title": t, "why": why}]


func _next() -> Array:
	active.step += 1
	var m: Dictionary = DATA.MISSIONS[active.id]
	var steps: Array = m.steps
	if active.step >= steps.size():
		var id: String = active.id
		done.append(id)
		active = {}
		return [{"kind": "done", "id": id, "title": m.title, "reward": m.get("reward", {}), "outro": m.get("outro", [])}]
	var s: Dictionary = steps[active.step]
	active.time_left = float(s.get("time", 0.0))
	active.target = resolve.call(s.at) if s.has("at") and resolve.is_valid() else Vector2.INF
	var out := []
	match String(s.kind):
		"talk":
			active.waiting = true
			out.append({"kind": "dialogue", "lines": s.get("lines", [])})
			return out
		"wanted":
			out.append({"kind": "wanted", "stars": int(s.get("stars", 1))})
			out.append_array(_next())
			return out
		"knock":
			out.append({"kind": "spawn", "at": active.target, "name": String(s.get("name", "")), "look": s.get("look", {})})
	out.append({"kind": "step", "text": String(s.get("text", ""))})
	return out


## Un nouveau numéro arrive sur le téléphone (avec son premier message).
func add_phone_contact(id: String) -> bool:
	if phone_contacts.has(id) or not DATA.PHONE.has(id):
		return false
	phone_contacts.append(id)
	messages.push_front({"from": id, "text": String(DATA.PHONE[id].text)})
	return true


func to_save() -> Dictionary:
	var out := {"done": done.duplicate(), "phone": phone_contacts.duplicate(), "messages": messages.duplicate(true)}
	# Une mission en cours n'est pas gardée : au chargement, on la redemande à celui qui la donne.
	return out


func from_save(d: Dictionary) -> void:
	done = []
	for id in d.get("done", []):
		if DATA.MISSIONS.has(String(id)):
			done.append(String(id))
	phone_contacts = []
	for id in d.get("phone", []):
		if DATA.PHONE.has(String(id)):
			phone_contacts.append(String(id))
	messages = []
	for msg in d.get("messages", []):
		if msg is Dictionary and DATA.PHONE.has(String(msg.get("from", ""))):
			messages.append({"from": String(msg.from), "text": String(msg.get("text", ""))})
	active = {}
