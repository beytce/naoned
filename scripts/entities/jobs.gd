class_name Jobs
extends RefCounted
## Petits boulots louches : on parle à un contact marqué d'un « ! », il propose un boulot,
## payé une fois fait. Un seul boulot à la fois. Aucun affichage ici : le jeu lit l'état.
##
## Quatre sortes :
##   delivery : porter un paquet à un endroit avant la fin du temps ;
##   debt     : secouer un débiteur (un coup suffit ; s'il meurt, c'est raté) ;
##   pallets  : au port, porter des palettes au chariot élévateur (payé à la pièce, honnête) ;
##   plough, bales, market : à la ferme, labourer, rentrer les bottes, livrer les cageots (honnête, étape 23) ;
##   order    : amener au garage une voiture d'une couleur donnée (bonus sur la vente).

const DATA := preload("res://data/jobs.gd")

const FARM_KINDS := ["plough", "bales", "market"]
## La ferme d'Honoré, réglée par le jeu.
var farm: Farm

var zone: Dictionary
## Boulot en cours : {kind, contact, pay, time_left, target (Vector2), place, debtor (Npc), color}.
var active := {}
## Attente avant qu'un contact repropose un boulot (id → secondes).
var waits := {}
var rng := RandomNumberGenerator.new()
## Heure de la journée (le jeu la met à jour) : certains contacts ont des horaires.
var hour := 12.0
## Le port (PortLife) et le véhicule du joueur, tenus à jour par le jeu : ils servent au boulot des palettes.
var port: PortLife
var rider: Vehicle
## La contrebande (Smuggling) et de quoi faire venir la camionnette d'une mission, réglés par le jeu.
var smuggling: Smuggling
var add_van: Callable
## Monte un dépannage (CoupSide.start_tow) : reçoit la place de Toinette, renvoie le boulot.
var tow: Callable
## Essais : sorte de boulot voulue, si le contact la propose.
var wish := ""


func _init(z: Dictionary) -> void:
	zone = z
	rng.randomize()


func contact_name(id: String) -> String:
	return DATA.CONTACTS[id].name if DATA.CONTACTS.has(id) else id


## Le contact a-t-il un boulot à proposer maintenant ?
func available(id: String) -> bool:
	return DATA.CONTACTS.has(id) and active.is_empty() and float(waits.get(id, 0.0)) <= 0.0 and on_duty(id) and not resting(id)


## Le contact travaille-t-il à cette heure ?
func on_duty(id: String) -> bool:
	return DayClock.open_at(hour, DATA.CONTACTS.get(id, {}).get("hours", []))


## Le contact est là, mais c'est la pause.
func resting(id: String) -> bool:
	for b: Array in DATA.CONTACTS.get(id, {}).get("breaks", []):
		if hour >= b[0] and hour < b[1]:
			return true
	return false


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
	if resting(id):
		return {"line": c.pause, "job": {}}
	if not available(id):
		return {"line": c.rest, "job": {}}
	var kinds: Array = c.kinds
	kinds = kinds.filter(possible)
	if kinds.is_empty():
		return {"line": DATA.PALLETS.no_ship if id == "marius" else c.rest, "job": {}}
	var kind: String = wish if kinds.has(wish) else kinds[rng.randi() % kinds.size()]
	var job := {}
	match kind:
		"delivery":
			job = _delivery(from)
		"debt":
			job = _debt(from, spawn_debtor)
		"order":
			job = _order()
		"pallets":
			job = _pallets(from)
		"containers":
			job = _containers(from)
		"smuggle_van", "smuggle_boat":
			job = smuggling.start_job(kind.trim_prefix("smuggle_"), add_van)
		"plough", "bales", "market":
			job = farm.start(kind)
		"tow":
			job = tow.call(from)
	if job.is_empty():
		return {"line": c.rest, "job": {}}
	job.contact = id
	if not kind in ["pallets", "containers", "smuggle_van", "smuggle_boat"] + ["tow"] + FARM_KINDS:
		job.pay = int(snappedf(float(job.pay) * float(c.get("pay_bonus", 1.0)), 10.0))
	active = job
	return {"line": job.offer, "job": job}


## Ce boulot est-il faisable maintenant ? (au port, il faut que le bon navire soit à quai)
func possible(kind: String) -> bool:
	match kind:
		"pallets":
			return port != null and not port.data.is_empty() and port.harbor.hours_left(1, hour) > 1.0
		"containers":
			return port != null and not port.data.is_empty() and port.harbor.hours_left(0, hour) > 1.0
		"smuggle_van", "smuggle_boat":
			return smuggling != null and smuggling.can_start(kind.trim_prefix("smuggle_"))
		"plough", "bales", "market":
			# Les marchands du Carillon remballent à 19 h.
			return farm != null and farm.exists() and (kind != "market" or hour < 18.0)
		"tow":
			return tow.is_valid()
	return true


## Fin d'une mission de contrebande : "done", ou la raison de l'échec.
func finish_smuggle(result: String) -> Dictionary:
	return _pay() if result == "done" else _fail(result)


func _containers(from: Vector2) -> Dictionary:
	port.stock_containers()
	return {"kind": "containers", "place": "", "time_left": float(DATA.CONTAINERS.time), "pay": int(DATA.CONTAINERS.pay), "done": 0, "broken": 0,
		"total": int(DATA.CONTAINERS.count), "from": from, "offer": DATA.CONTAINERS.offer % [DATA.CONTAINERS.pay, DATA.CONTAINERS.bonus]}


## Un conteneur est sur le camion : payé tout de suite, prime avec le dernier.
func container_done() -> Dictionary:
	if active.get("kind", "") != "containers":
		return {}
	active.done += 1
	var e := {"kind": "container", "pay": int(active.pay), "done": active.done, "total": active.total, "contact": active.contact, "bonus": 0}
	if active.done >= active.total:
		e.bonus = int(DATA.CONTAINERS.bonus)
		_finish()
	return e


func container_broken() -> Dictionary:
	if active.get("kind", "") != "containers":
		return {}
	active.broken += 1
	if active.broken >= int(DATA.CONTAINERS.broken_max):
		return _fail(DATA.CONTAINERS.fired)
	return {"kind": "container_broken", "cost": int(DATA.CONTAINERS.broken_cost)}


## La parcelle est retournée : payé d'un coup.
func plough_done() -> Dictionary:
	if active.get("kind", "") != "plough":
		return {}
	var e := _pay()
	e.boss = Farm.DATA.PLOUGH.thanks
	return e


## Une botte est rangée dans la grange : payée tout de suite, prime avec la dernière.
func bale_done() -> Dictionary:
	if active.get("kind", "") != "bales":
		return {}
	active.done += 1
	var e := {"kind": "bale", "pay": int(active.pay), "done": active.done, "total": active.total, "contact": active.contact, "bonus": 0}
	if active.done >= active.total:
		e.bonus = int(Farm.DATA.BALES.bonus)
		_finish()
	return e


## La camionnette est au marché : tant par cageot entier, et une prime s'ils y sont tous.
func crates_delivered(count: int) -> Dictionary:
	if active.get("kind", "") != "market":
		return {}
	active.pay = int(active.pay) * count + (int(Farm.DATA.MARKET.bonus) if count >= int(Farm.DATA.MARKET.crates) else 0)
	return _pay()


## Dépannage : la voiture est à l'atelier, payé d'un coup. boss : ce que dit Toinette.
func tow_done(boss: Array) -> Dictionary:
	var e := _pay()
	e.boss = boss
	return e


func farm_failed(reason: String) -> Dictionary:
	return _fail(reason)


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


func _pallets(from: Vector2) -> Dictionary:
	if port == null or port.data.is_empty():
		return {}
	port.refill_job_stock()
	return {"kind": "pallets", "place": "", "time_left": float(DATA.PALLETS.time), "pay": int(DATA.PALLETS.pay), "done": 0, "broken": 0,
		"total": int(DATA.PALLETS.count), "from": from, "offer": DATA.PALLETS.offer % [DATA.PALLETS.pay, DATA.PALLETS.bonus]}


## Une palette est posée sous la grue : payée tout de suite, et la prime avec la dernière.
func pallet_done() -> Dictionary:
	if active.get("kind", "") != "pallets":
		return {}
	active.done += 1
	var e := {"kind": "pallet", "pay": int(active.pay), "done": active.done, "total": active.total, "contact": active.contact, "bonus": 0}
	if active.done >= active.total:
		e.bonus = int(DATA.PALLETS.bonus)
		_finish()
	return e


## Une palette est cassée : retenue sur la paie, renvoyé à la troisième.
func pallet_broken() -> Dictionary:
	if active.get("kind", "") != "pallets":
		return {}
	active.broken += 1
	if active.broken >= int(DATA.PALLETS.broken_max):
		return _fail(DATA.PALLETS.fired)
	return {"kind": "broken", "cost": int(DATA.PALLETS.broken_cost), "left": int(DATA.PALLETS.broken_max) - int(active.broken)}


## Où aller pour les palettes : un chariot, la palette suivante, puis un carré vert.
func _pallet_target() -> Vector2:
	if port == null:
		return Vector2.INF
	if rider != null and not port.fork_of(rider).is_empty():
		if not port.carried(rider).is_empty():
			return port.job_slot_goal(rider.pos2)
		return port.job_pallet_goal(rider.pos2)
	var best := Vector2.INF
	var bd := INF
	for f in port.forklifts:
		var v: Vehicle = f.v
		if v.occupied or v.wrecked or not v.driver.is_empty():
			continue
		var d: float = v.pos2.distance_to(active.from)
		if d < bd:
			bd = d
			best = v.pos2
	return best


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
		"pallets":
			return _pallet_target()
		"smuggle", "tow":
			return active.get("goal", Vector2.INF)
		"plough", "bales", "market":
			return farm.target(active.kind, rider, rider.pos2 if rider else active.from)
		"containers":
			# La grue, puis (dans la cabine) le camion.
			var c: Dictionary = port.gantries[0]
			return c.pos + Vector2(-7.5, 6.0) if port.cab.is_empty() else Vector2.INF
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
		"pallets":
			if player_pos.distance_to(active.from) > float(DATA.PALLETS.leave):
				return [_fail("Tu as quitté le port : Marius donne ta place à un autre.")]
			if active.time_left <= 0:
				return [_fail("Fin du service : %d palettes sur %d. Pas de prime." % [active.done, active.total])]
		"containers":
			if player_pos.distance_to(active.from) > float(DATA.CONTAINERS.leave):
				return [_fail("Tu as quitté le port : Marius a trouvé un autre grutier.")]
			if active.time_left <= 0:
				return [_fail("Fin du service : %d conteneurs sur %d. Pas de prime." % [active.done, active.total])]
		"plough", "bales":
			if player_pos.distance_to(active.from) > float(Farm.DATA[String(active.kind).to_upper()].leave):
				return [_fail("Tu as quitté la ferme : Honoré finira sans toi.")]
			if active.time_left <= 0:
				return [_fail("Trop lent : la journée d'Honoré est fichue." if active.kind == "plough" else "L'orage est là : %d bottes sur %d à l'abri. Pas de prime." % [active.done, active.total])]
		"market":
			if active.time_left <= 0:
				return [_fail("Trop tard : les marchands sont servis.")]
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
