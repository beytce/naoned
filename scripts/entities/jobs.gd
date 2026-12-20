class_name Jobs
extends RefCounted
## Petits boulots louches : on parle à un contact marqué d'un « ! », il propose un boulot,
## payé une fois fait. Un seul boulot à la fois. Aucun affichage ici : le jeu lit l'état.
##
## Trois sortes :
##   delivery : porter un paquet à un endroit avant la fin du temps ;
##   debt     : secouer un débiteur (un coup suffit ; s'il meurt, c'est raté) ;
##   order    : amener au garage une voiture d'une couleur donnée (bonus sur la vente).

const DATA := preload("res://data/jobs.gd")

var zone: Dictionary
## Boulot en cours : {kind, contact, pay, time_left, target (Vector2), place, debtor (Npc), color}.
var active := {}
## Attente avant qu'un contact repropose un boulot (id → secondes).
var waits := {}
var rng := RandomNumberGenerator.new()
## Heure de la journée (le jeu la met à jour) : certains contacts ont des horaires.
var hour := 12.0


func _init(z: Dictionary) -> void:
	zone = z
	rng.randomize()


func contact_name(id: String) -> String:
	return DATA.CONTACTS[id].name if DATA.CONTACTS.has(id) else id


## Le contact a-t-il un boulot à proposer maintenant ?
func available(id: String) -> bool:
	return DATA.CONTACTS.has(id) and active.is_empty() and float(waits.get(id, 0.0)) <= 0.0 and on_duty(id)


## Le contact travaille-t-il à cette heure ?
func on_duty(id: String) -> bool:
	return DayClock.open_at(hour, DATA.CONTACTS.get(id, {}).get("hours", []))


## On parle au contact : renvoie {line, job} (job vide si rien de neuf).
## spawn_debtor(pos, name) -> Npc : le jeu crée le débiteur (les passants sont gérés ailleurs).
func talk(id: String, from: Vector2, spawn_debtor: Callable) -> Dictionary:
	var c: Dictionary = DATA.CONTACTS.get(id, {})
	if c.is_empty():
		return {"line": "", "job": {}}
	if not active.is_empty():
		return {"line": c.busy if active.contact == id else c.rest, "job": {}}
	if not on_duty(id) and c.get("closed", "") != "":
		return {"line": c.closed, "job": {}}
	if not available(id):
		return {"line": c.rest, "job": {}}
	var kinds: Array = c.kinds
	var kind: String = kinds[rng.randi() % kinds.size()]
	var job := {}
	match kind:
		"delivery":
			job = _delivery(from)
		"debt":
			job = _debt(from, spawn_debtor)
		"order":
			job = _order()
	if job.is_empty():
		return {"line": c.rest, "job": {}}
	job.contact = id
	job.pay = int(snappedf(float(job.pay) * float(c.get("pay_bonus", 1.0)), 10.0))
	active = job
	return {"line": job.offer, "job": job}


func _delivery(from: Vector2) -> Dictionary:
	var drops: Array = zone.get("jobs", {}).get("drops", [])
	var far := drops.filter(func(d): return from.distance_to(Vector2(d.x, d.y)) > 60.0)
	if far.is_empty():
		return {}
	var d: Dictionary = far[rng.randi() % far.size()]
	var target := Vector2(d.x, d.y)
	var dist := from.distance_to(target)
	var t := ceilf(DATA.DELIVERY.time_base + DATA.DELIVERY.time_per_meter * dist)
	return {"kind": "delivery", "target": target, "place": d.name, "time_left": t,
		"pay": int(snappedf(DATA.DELIVERY.base + DATA.DELIVERY.per_meter * dist, 10.0)),
		"offer": DATA.DELIVERY.offer % [d.name, int(t)]}


func _debt(from: Vector2, spawn_debtor: Callable) -> Dictionary:
	var names: Array = DATA.DEBT.names
	var who: String = names[rng.randi() % names.size()]
	var debtor = spawn_debtor.call(from, who)
	if debtor == null:
		return {}
	return {"kind": "debt", "debtor": debtor, "place": who, "time_left": 150.0,
		"health": float(debtor.health),
		"pay": rng.randi_range(int(DATA.DEBT.pay_min / 10.0), int(DATA.DEBT.pay_max / 10.0)) * 10,
		"offer": DATA.DEBT.offer % who}


func _order() -> Dictionary:
	var colors: Array = DATA.ORDER.colors.keys()
	var hex: String = colors[rng.randi() % colors.size()]
	return {"kind": "order", "color": hex, "place": DATA.ORDER.colors[hex], "time_left": 180.0,
		"pay": int(DATA.ORDER.bonus), "offer": DATA.ORDER.offer % [DATA.ORDER.colors[hex], DATA.ORDER.bonus]}


## Où aller (pour le repère et la mini-carte) ; INF si rien à montrer.
func target() -> Vector2:
	if active.is_empty():
		return Vector2.INF
	match active.kind:
		"delivery":
			return active.target
		"debt":
			var n = active.debtor
			return n.pos2 if is_instance_valid(n) else Vector2.INF
		"order":
			var g: Dictionary = zone.get("chop_shop", {})
			return Vector2(g.x + g.w / 2.0, g.y + g.h / 2.0) if not g.is_empty() else Vector2.INF
	return Vector2.INF


## La voiture correspond-elle à la commande en cours ?
func order_matches(car_color: Color) -> bool:
	return not active.is_empty() and active.kind == "order" and car_color.is_equal_approx(Color(active.color))


## La commande est livrée (le jeu vend la voiture) : renvoie le bonus.
func complete_order() -> int:
	var pay: int = active.pay
	_finish()
	return pay


## Renvoie les événements : {kind: "paid", pay, line?} ou {kind: "failed", reason}.
func update(delta: float, player_pos: Vector2) -> Array:
	for id in waits.keys():
		waits[id] = maxf(0.0, float(waits[id]) - delta)
	if active.is_empty():
		return []
	active.time_left -= delta
	match active.kind:
		"delivery":
			if player_pos.distance_to(active.target) < DATA.DELIVERY.reach:
				return [_pay()]
		"debt":
			var n = active.debtor
			if not is_instance_valid(n) or not n.alive:
				return [_fail("%s est mort. Il ne paiera plus personne." % active.place)]
			if float(n.health) < float(active.health):
				var lines: Array = DATA.DEBT.paid
				var e := _pay()
				e.line = lines[rng.randi() % lines.size()]
				e.npc = n
				return [e]
	if active.time_left <= 0:
		return [_fail("Trop tard : le boulot est raté.")]
	return []


## Le boulot est abandonné (arrêté, K.-O.) : raté, sans attente supplémentaire.
func abandon() -> void:
	if not active.is_empty():
		_finish()


func _pay() -> Dictionary:
	var e := {"kind": "paid", "pay": int(active.pay), "job": active.kind, "contact": active.contact}
	_finish()
	return e


func _fail(reason: String) -> Dictionary:
	var e := {"kind": "failed", "reason": reason, "job": active.kind, "contact": active.contact}
	_finish()
	return e


func _finish() -> void:
	# Le débiteur redevient un passant comme les autres (il quittera le quartier).
	var n = active.get("debtor")
	if is_instance_valid(n):
		n.extra = true
		if n.has_meta("talk_lines"):
			n.remove_meta("talk_lines")
	waits[active.contact] = DATA.CONTACT_WAIT
	active = {}
