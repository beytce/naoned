class_name FarmGame
extends RefCounted
## La campagne, côté joueur (étape 23) : tracteur (charrue, fourche), camionnette du marché, truffes, vente au
## courtier. Relie Farm, Truffles et Countryside au jeu, comme PortGame pour le port.

const DATA := preload("res://data/farm.gd")

var g
var farm: Farm
var truffles: Truffles
var country: Countryside
var _last_kind := ""
var _told_wood := false


func _init(game) -> void:
	g = game
	farm = Farm.new(g.world, g._add_vehicle, g._remove_vehicle)
	farm.host = g
	truffles = Truffles.new(g.world, g.npcs, g.police)
	country = Countryside.new(g.world, g.npcs)
	g.jobs.farm = farm
	if farm.exists():
		farm.tend(farm.center(), false)


func _job() -> String:
	var k: String = g.jobs.active.get("kind", "")
	return k if k in Jobs.FARM_KINDS else ""


# ————————————————————————— Bouton d'action —————————————————————————

func context() -> Array:
	var p: Player = g.player
	if p.vehicle:
		if p.vehicle != farm.tractor or p.vehicle.wrecked:
			return []
		match _job():
			"plough":
				if p.vehicle.forks > 0.5:
					return ["Relever", "Relever la charrue"]
				if farm.in_plot(p.vehicle.pos2, 8.0):
					return ["Labourer", "Baisser la charrue"]
			"bales":
				if not farm.held().is_empty():
					return ["Poser", "Ranger la botte dans la grange" if farm.in_barn(farm.fork_tip(p.vehicle)) else "Poser la botte ici"]
				if not farm.bale_ahead(p.vehicle).is_empty():
					return ["Piquer", "Piquer la botte de paille"]
		return []
	var buyer := _buyer()
	if buyer:
		if p.truffles > 0:
			return ["Vendre", "Vendre tes truffes à %s (%d g, %d €)" % [buyer.person_name, p.truffles, price(p.truffles)]]
		return ["Parler", "Parler à " + buyer.person_name]
	if g._nearest_free_vehicle() == null and g.npcs.nearest_talkable(p.pos2) == null:
		return truffles.choice(p)
	return []


func action() -> bool:
	if context().is_empty():
		return false
	var p: Player = g.player
	var v := p.vehicle
	if v:
		if _job() == "plough":
			v.forks = 0.0 if v.forks > 0.5 else 1.0
			g.city_audio.play("port_forks", -14.0)
			return true
		g.city_audio.play("port_forks", -10.0)
		if farm.held().is_empty():
			farm.lift(farm.bale_ahead(v))
			v.speed *= 0.4
			return true
		v.speed *= 0.3
		if farm.put(v):
			g._job_event_if(g.jobs.bale_done())
		return true
	var buyer := _buyer()
	if buyer:
		buyer.facing = (p.pos2 - buyer.pos2).angle()
		if g.police.stars > 0:
			buyer.say("Pas avec la police aux trousses. Je suis un commerçant honnête, moi.", 3.0, true)
		elif p.truffles <= 0:
			buyer.say(buyer.pick_line(["La truffe, ça se cherche la nuit, au bois des Truffières, à l'ouest du village. Je n'ai rien dit.", "Apporte-moi du noir, je te donne du bleu.",
				"Un gramme, quatre-vingt-dix centimes. Et je ne demande pas d'où elle vient."]), 4.0, true)
		else:
			sell(DATA.TRUFFLES.price)
			buyer.say(buyer.pick_line(["Quel parfum ! Je ne veux pas savoir d'où elles viennent.", "Belle récolte. Reviens demain, avant onze heures."]), 3.5, true)
		return true
	if not truffles.night:
		g.hud.toast("En plein jour, tout le monde te verrait. Reviens après 21 heures.", 2.5)
	else:
		truffles.dig(p)
	return true


## Le courtier en truffes, à portée de voix.
func _buyer() -> Npc:
	var n: Npc = g.npcs.nearest_talkable(g.player.pos2)
	return n if n and n.has_meta("fence") and n.get_meta("fence") == "norbert" else null


static func price(grams: int, per := float(DATA.TRUFFLES.price)) -> int:
	return int(round(grams * per))


func sell(per: float) -> void:
	var p: Player = g.player
	var pay := price(p.truffles, per)
	if pay <= 0:
		return
	p.dirty += pay
	g.hud.toast("%d g de truffes vendus : +%d €" % [p.truffles, pay], 3.0)
	p.truffles = 0
	g.sound.play("buy")
	g._save()


# ————————————————————————— Chaque tour —————————————————————————

## Après la conduite, avant que le jeu n'oublie les chocs du tour.
func physics(delta: float) -> void:
	var p: Player = g.player
	if not farm.exists():
		return
	var job := _job()
	if job != _last_kind:
		_last_kind = job
		if job == "":
			farm.finish()
	if g._tick % 60 == 0:
		farm.tend(p.pos2, job in ["plough", "bales"])
	var v: Vehicle = p.vehicle
	if v != null and v == farm.tractor:
		v.tool = {"plough": "plough", "bales": "fork"}.get(job, "")
		if job == "plough" and v.forks > 0.5:
			v.speed = clampf(v.speed, -0.5, DATA.PLOUGH.speed)
			if farm.plough(v) > 0 and farm.done_share() >= DATA.PLOUGH.enough:
				v.forks = 0.0
				g._job_event_if(g.jobs.plough_done())
	elif farm.tractor and is_instance_valid(farm.tractor) and v == null:
		farm.tractor.forks = 0.0 if job != "bales" else farm.tractor.forks
	if job == "market":
		_market(v)
	# On sait où l'on met les pieds (une fois par visite).
	var inside := p.vehicle == null and truffles.in_wood(p.pos2)
	if inside and not _told_wood:
		g.hud.toast("Bois des Truffières : propriété privée. %s" % ("Gare au garde et à son chien." if truffles.night else "La nuit, on y creuse au pied des chênes cerclés de terre brune."), 4.5)
		_told_wood = true
	elif _told_wood and not inside and p.pos2.distance_to(truffles.center()) > DATA.TRUFFLES.near:
		_told_wood = false
	for e in truffles.update(delta, p, g.clock.hour):
		_truffle_event(e)
	country.update(delta, p.pos2, g.vehicles, g.clock.hour)
	for s: Dictionary in country.noises:
		g.city_audio.play_at(s.sound, s.pos, s.volume, p.pos2, s.get("reach", 60.0))


func _market(v: Vehicle) -> void:
	if not is_instance_valid(farm.van) or farm.van.wrecked or farm.van.burning:
		g._job_event(g.jobs.farm_failed("La camionnette d'Honoré est fichue, et ses légumes avec."))
		return
	var lost := farm.shock(farm.van.last_hit)
	if lost > 0:
		g._country_view.spill(farm.van, lost)
		g.sound.play("crash", -12.0)
		if farm.crates <= 0:
			g._job_event(g.jobs.farm_failed("Plus un cageot entier. Honoré ne te paiera pas la compote."))
			return
		g.hud.toast("%s ! Il en reste %d." % ["Un cageot par terre" if lost == 1 else "%d cageots par terre" % lost, farm.crates], 2.0)
	if v == farm.van and v.pos2.distance_to(farm.market()) < DATA.MARKET.reach and absf(v.speed) < 0.8:
		g._job_event(g.jobs.crates_delivered(farm.crates))
		farm.crates = 0
		v.kind = "extra"
		farm.van = null


func _truffle_event(e: Dictionary) -> void:
	var p: Player = g.player
	match String(e.kind):
		"found":
			g.city_audio.play("dig", -10.0)
			g.hud.toast("Une truffe de %d g ! (%d g en poche)" % [e.grams, p.truffles], 2.5)
			g._save()
		"empty":
			g.city_audio.play("dig", -10.0)
			g.hud.toast("Rien. Le chien est déjà passé par là.", 2.0)
		"bark":
			g.city_audio.play_at("bark", e.pos, -3.0, p.pos2, 90.0)
		"seen":
			g.hud.toast("Le garde t'a vu ! File, ou sors du bois.", 2.5)
		"bite":
			p.hurt(e.damage)
			p.vel2 *= 0.25
			g.hud.flash_hurt()
			g._flinch(p.pos2 + Vector2.from_angle(p.facing), 0.5)
			g.sound.play("punch", -10.0)
			g.effects.star(p.pos2, g._ground_at(p.pos2))
		"caught":
			g.hud.toast("Pris ! %s" % ("Le garde reprend ses %d g de truffes." % e.grams if e.grams > 0 else "Le garde a appelé la police."), 3.5)
			g.sound.play("punch", -12.0)
			g._save()


## Coup du joueur (poings, arme) : le chien détale.
func strike(from: Vector2, facing: float, traces: Array) -> void:
	if truffles.strike(from, facing, traces):
		g.city_audio.play("whine", -6.0)
		g.effects.star(truffles.dog.pos, g._ground_at(truffles.dog.pos))


## Le joueur a été arrêté ou assommé.
func reset() -> void:
	g.player.truffles = 0
	truffles.digging = {}
	truffles.clear()


func help(gamepad: bool) -> String:
	var v: Vehicle = g.player.vehicle
	if v == null or v != farm.tractor or not _job() in ["plough", "bales"]:
		return ""
	var what := "baisser / relever la charrue" if _job() == "plough" else "piquer / poser la botte"
	if gamepad:
		return "Stick gauche : tourner · %s : avancer · %s : reculer\n%s : %s" % [Controls.pad("rt"), Controls.pad("lt"), Controls.pad("action"), what]
	return "ZQSD / flèches : conduire le tracteur\nE : %s" % what


func status() -> Array:
	var k := truffles.progress()
	if k >= 0.0:
		return ["Tu creuses… %d %%" % int(k * 100.0), false]
	if not truffles.dog.is_empty() and truffles.dog.state == "chase":
		return ["Le chien est à tes trousses !", true]
	if g.player.truffles > 0 and g.player.vehicle == null:
		return ["Truffes : %d g (%d € chez Norbert, au village, 5 h–11 h)" % [g.player.truffles, price(g.player.truffles)], false]
	return []
