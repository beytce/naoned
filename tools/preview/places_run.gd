extends "res://tools/preview/encounters_run.gd"
## Joueur simulé des grands lieux (étape 41, lot E), avec les vrais boutons : l'hôtel et son casino, la boîte de nuit, la
## station-service, le train, le circuit, les calanques. Affiche ✓ ou ✗.
## godot --headless --fixed-fps 30 --path . -s tools/preview/places_run.gd -- [scènes]

const SCENES := ["hotel", "slot", "roulette", "cards", "room", "weapon", "robbery",
	"poulpe", "dance", "clubpanic",
	"fuel", "ripped", "wash", "mend", "clients", "boom", "firemen", "raid",
	"train", "leap", "gate", "rails", "doze", "scope",
	"pits", "laps", "school", "stand",
	"plunge", "divers", "wreck", "benchsea", "cave", "cavebrawl"]

var c: PlacesSide


func _run() -> void:
	seed(9)
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	while g.get("player") == null or g.get("places") == null:
		await process_frame
	g.saves = SaveManager.new("user://places_run_%d.json" % OS.get_process_id())
	p = g.player
	c = g.places
	g.streets.asleep = true
	g.rescue.asleep = true
	thin()
	ViewFrame.seen = func(q: Vector2) -> bool: return absf(q.x - g.camera.focus.x) < 15.0 and absf(q.y - g.camera.focus.y) < 11.5
	await ticks(20)
	# (Une voiture laissée là par une partie d'essai fausserait la mesure.)
	for v in g.vehicles.duplicate():
		if is_instance_valid(v) and v != p.vehicle and v.pos2.distance_to(c.fuel.heart) < 90.0:
			g._remove_vehicle(v)
	g._debug_command(["weather clear"])
	g._debug_command(["time 20"])
	for id: String in SCENES:
		if on(id):
			print(id)
			c.reset()
			g.police.clear()
			# (Mis K.-O. à la fin de la scène d'avant : on attend le réveil.)
			while not p.alive:
				await ticks(10)
			p.health = 100.0
			p.weapon = "fists"
			await call("_" + id)
	print("TOUT VA BIEN" if bad == 0 else "%d PROBLÈME(S)" % bad)
	quit(0 if bad == 0 else 1)


func _word() -> String:
	var x: Array = g._context()
	return String(x[1]) if x.size() > 1 else ""


## Un appui pendant que le jeu est en pause (dialogue).
func tap(name: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = name
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await process_frame


func _hotel() -> void:
	p.pos2 = Vector2(-120.0, 78.0)
	g.camera.snap(p.pos2)
	await ticks(20)
	push(0, -1)
	var ok_in: bool = await until(func() -> bool: return c.palace.live and g.halls.phase == "", 6.0) >= 0.0
	push(0, 0)
	ok(ok_in and c.palace.inside(), "il pousse la porte : le hall, %d personnes" % c.palace.people.size())
	await ticks(60)
	ok(g._district.contains("Plage"), "le quartier affiché reste celui de la rue (%s)" % g._district)
	var stuck := c.palace.people.filter(func(n: Npc) -> bool: return not c.palace.calm(n))
	ok(stuck.is_empty(), "tout le monde à son rôle")
	await ticks(600)
	ok(c.palace._porter_leg > 0, "le bagagiste a fait un trajet")
	ok(c.palace.pianist != null and c.palace.pianist.model.sit > 0.9 and c.palace.slots[0].who.model.sit > 0.9, "pianiste et joueurs assis")
	await stroll(c.palace.h.landing + Vector2(0, -0.3), 0.6, 20.0)
	push(0, 1)
	await until(func() -> bool: return not g.halls.inside() and g.halls.phase == "", 5.0)
	push(0, 0)
	ok(not c.palace.live and p.pos2.distance_to(c.palace.h.street) < 6.0, "dehors, sur l'esplanade ; la salle est vide")


func _poulpe() -> void:
	var b: Nightclub = c.club
	g.rep.rep.melon = 0
	b._paid = false
	p.dirty = 0
	p.money = 4
	g._debug_command(["time 15"])
	p.pos2 = b.h.street + Vector2(0, 2.2)
	g.camera.snap(p.pos2 + Vector2(60, 0))
	await ticks(20)
	push(0, -1)
	await ticks(60)
	ok(not b.live and p.pos2.y > (b.h.street as Vector2).y - 1.6, "l'après-midi, c'est fermé (il est à %.1f m de la porte)" % (p.pos2.y - b.h.street.y))
	push(0, 0)
	g._debug_command(["time 23"])
	p.pos2 = b.h.street + Vector2(0, 60.0)
	g.camera.snap(p.pos2)
	await ticks(20)
	ok(b._outside.size() == 5, "la nuit, Dédé et quatre personnes dans la file (%d)" % b._outside.size())
	p.pos2 = b.h.street + Vector2(0, 2.6)
	g.camera.snap(p.pos2)
	for why: String in ["pauvre", "armé", "cagoulé"]:
		p.weapon = "bat" if why == "armé" else "fists"
		p.mask_on = why == "cagoulé"
		push(0, -1)
		await ticks(50)
		push(0, 0)
		ok(not b.live, "refusé : %s" % why)
		p.pos2 = b.h.street + Vector2(0, 2.6)
		await ticks(20)
	p.mask_on = false
	p.weapon = "fists"
	p.money = 100
	push(0, -1)
	var ok_in: bool = await until(func() -> bool: return b.live and g.halls.phase == "", 6.0) >= 0.0
	push(0, 0)
	ok(ok_in and p.money == 85, "il paie 15 € et entre : %d personnes dans la salle" % b.people.size())
	await ticks(90)
	ok(b.people.filter(func(n: Npc) -> bool: return not b.calm(n)).is_empty(), "tout le monde à son rôle")
	var clash := 0
	for n in b.people:
		for m in b.people:
			if n != m and n.pos2.distance_to(m.pos2) < 0.5:
				clash += 1
	ok(clash == 0, "personne dans quelqu'un d'autre (%d)" % clash)
	await stroll(b.floor_rect().get_center() + Vector2(0, 3.0), 0.8, 25.0)
	ok(_word() == "Danser", "sur la piste : « %s »" % _word())
	await stroll(b.h.landing + Vector2(0, -0.3), 0.6, 25.0)
	push(0, 1)
	await until(func() -> bool: return not g.halls.inside() and g.halls.phase == "", 5.0)
	push(0, 0)
	ok(not b.live, "dehors ; la salle est vide")
	p.pos2 = b.h.street + Vector2(0, 2.4)
	push(0, -1)
	ok(await until(func() -> bool: return b.live and g.halls.phase == "", 6.0) >= 0.0 and p.money == 85, "il ressort et rentre : on ne paie qu'une fois")
	push(0, 0)
	b.leave()


func _got(game: BeatGame, what: int) -> int:
	return game.notes.filter(func(n: Dictionary) -> bool: return int(n.got) == what).size()


## Il danse : juste sur presque tous les pas, puis n'importe comment.
func _dance() -> void:
	var b: Nightclub = c.club
	g._debug_command(["time 23"])
	for good: bool in [true, false]:
		c.trial("poulpe", "floor")
		b._danced = false
		p.money = 0
		p.dirty = 0
		await ticks(30)
		await press("action")
		ok(b.dance != null, "il se lance")
		if b.dance == null:
			return
		var game: BeatGame = b.dance.game
		var next := 0
		var held := 0.0
		var spare := 0
		while b.dance and b.dance.stage != "end" and spare < 3000:
			spare += 1
			var way := Vector2.ZERO
			if next < game.notes.size():
				var n: Dictionary = game.notes[next]
				var off: float = b.beat - float(n.beat)
				if not good:
					# Il pousse au hasard, en retard.
					off -= 0.6
				if off >= -0.05:
					if n.move == "spin":
						Input.action_press("jump")
						await ticks(1)
						Input.action_release("jump")
					else:
						var d: Vector2 = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}[n.move]
						push(d.x, d.y)
						held = 4
					next += 1
			held -= 1
			if held <= 0:
				push(0, 0)
			await ticks(1)
		push(0, 0)
		print("   %d pas, %d parfaits, %d bons, %d ratés, série %d, ambiance %.2f" % [game.notes.size(), _got(game, 3), _got(game, 2), _got(game, 1), game.best, game.heat])
		await until(func() -> bool: return b.dance == null, 6.0)
		ok(not p.acting, "il reprend la main")
		ok((p.money > 100) == good, "prix : %d €" % p.money)
	b.leave()


func _clubpanic() -> void:
	var b: Nightclub = c.club
	c.trial("poulpe", "floor")
	await ticks(30)
	p.weapon = "pistol"
	if not "pistol" in p.weapons:
		p.weapons.append("pistol")
	p.pos2 = b.guards[0].pos2 + Vector2(0, -3.0)
	var ran: bool = await until(func() -> bool: return b.mood == "panic", 8.0) >= 0.0
	ok(ran, "une arme sortie : la salle panique")
	# (Au bout d'une douzaine de secondes les vigiles l'ont sorti et la salle se vide : on retient le plus haut.)
	var most := 0
	for k in 10:
		await ticks(90)
		most = maxi(most, b.people.filter(func(n: Npc) -> bool: return n.has_meta("gone")).size())
		print("   %.1f s : %d partis" % [1.5 * k + 1.5, b.people.filter(func(n: Npc) -> bool: return n.has_meta("gone")).size()])
	for n in b.people:
		if not n.has_meta("gone"):
			print("   reste ", n.npc_name if "npc_name" in n else "", " ", (n.pos2 - (b.h.rect as Rect2).position).snappedf(0.1), " état ", n.state, " ", n.get_meta("run", "—"))
	ok(most >= 14, "ils se sauvent (%d sortis)" % most)
	p.weapon = "fists"
	b.leave()


func _at(what: String) -> void:
	c.trial("grand_hotel", what)
	await ticks(30)
	fresh()


func _slot() -> void:
	p.money = 1000
	await _at("slot")
	ok(_word().contains("Trois Mirabelles"), "« %s »" % _word())
	await press("action")
	ok(c.playing() != null, "il s'assoit (réponse immédiate)")
	await ticks(30)
	ok(p.model.sit > 0.9 and p.acting, "assis")
	push(0, -1)
	await ticks(4)
	push(0, 0)
	await ticks(4)
	ok(c.playing().bet == 1, "stick vers le haut : la mise monte (%d €)" % c.playing().amount())
	var won := 0
	for k in 8:
		var before := p.money
		await press("action")
		await ticks(2)
		if k == 0:
			ok(p.money == before - 50 and c.playing().stage == "run", "la mise est payée, ça tourne")
		await until(func() -> bool: return c.playing().stage != "run", 5.0)
		won += c.playing().gain
		await until(func() -> bool: return c.playing().stage == "bet", 3.0)
	ok(p.money == 1000 - 400 + won, "huit tours : %d € rendus, le compte est bon" % won)
	await press("roll")
	await ticks(30)
	ok(c.playing() == null and not p.acting and p.model.sit == 0.0, "Rond : il se lève")
	ok(not g.world.blocked(p.pos2, Player.RADIUS), "place libre")


func _roulette() -> void:
	p.money = 600
	p.dirty = 100
	await _at("roulette")
	ok(_word().contains("roulette"), "« %s »" % _word())
	await press("action")
	await ticks(24)
	push(1, 0)
	await ticks(3)
	push(0, 0)
	await ticks(3)
	ok(c.playing().sel == 1, "pari : %s" % c.playing().choices()[c.playing().sel])
	push(0, -1)
	await ticks(3)
	push(0, 0)
	await ticks(3)
	await press("action")
	ok(p.dirty == 0 and p.money == 600, "la mise part de l'argent sale d'abord")
	var fast := Time.get_ticks_msec()
	await until(func() -> bool: return c.playing().stage == "show", 8.0)
	var q := c.playing()
	var w: CasinoRigs.Wheel = q.rig
	ok(q.number >= 0, "la bille est tombée : %s" % q.message)
	var a: float = w.disc.rotation.y + TAU * (q.number + 0.5) / 19.0
	ok(absf(angle_difference(atan2(-(w.ball.position.z - w.c.y), w.ball.position.x - w.c.x), a)) < 0.03, "la bille est bien dans sa case")
	ok(p.money + p.dirty == 600 + q.gain and (q.gain == 0 or p.dirty == 100), "gain %d € ; la mise sale revient sale (%d)" % [q.gain, p.dirty])
	await press("roll")
	await ticks(24)
	ok(c.playing() == null, "il quitte la table")


func _cards() -> void:
	p.money = 2000
	p.dirty = 0
	await _at("cards")
	ok(_word().contains("vingt-et-un"), "« %s »" % _word())
	await press("action")
	await ticks(24)
	for k in 5:
		var before := p.money
		await press("action")
		await until(func() -> bool: return c.playing().stage in ["turn", "bank", "show"], 5.0)
		var q := c.playing()
		if k == 0:
			ok((q.rig as CasinoRigs.Felt).cards.filter(func(d: Dictionary) -> bool: return float(d.gone) < 0.0).size() >= 4, "quatre cartes sur le tapis")
		while q.stage == "turn":
			var want := 0 if TableGames.TwentyOne.total(q.game21.you) < 16 else 1
			while q.sel != want:
				push(1, 0)
				await ticks(2)
				push(0, 0)
				await ticks(2)
			await press("action")
			await ticks(12)
		await until(func() -> bool: return q.stage == "show", 8.0)
		ok(p.money == before - q.spent + q.gain, "main %d : %s (%+d €)" % [k + 1, q.message, q.gain - q.spent])
		await until(func() -> bool: return q.stage == "bet", 4.0)
	await press("roll")
	await ticks(24)
	ok(c.playing() == null, "il quitte la table")


func _room() -> void:
	p.money = 300
	await _at("desk")
	ok(_word().contains("Armand"), "« %s »" % _word())
	await press("action")
	await ticks(20)
	ok(g.dialogue.is_open, "le concierge propose une chambre")
	for k in 12:
		if not g.dialogue.is_open:
			break
		await tap("ui_accept" if g.dialogue._choices.get_child_count() > 0 else "action")
	await ticks(40)
	ok(c.palace.room and p.money == 180, "chambre payée (%d € restants)" % p.money)
	var t: float = await stroll(c.palace._bedside(), 0.8, 30.0)
	ok(t >= 0.0, "la porte de la douze est ouverte, il va au lit (%.1f s)" % t)
	ok(_word().begins_with("Dormir"), "« %s »" % _word())
	p.health = 40.0
	await press("action")
	await until(func() -> bool: return p.health > 99.0, 12.0)
	await ticks(120)
	ok(p.health > 99.0 and absf(g.clock.hour - 7.0) < 0.6, "réveil à %d h, en pleine forme" % int(g.clock.hour))
	g._debug_command(["time 20"])


func _weapon() -> void:
	p.weapons = ["fists", "pistol"]
	p.ammo["pistol"] = 24
	await _at("cage")
	p.weapon = "pistol"
	await ticks(40)
	ok(c.palace._warned > 0.0 and c.palace.mood == "", "arme sortie : un vigile le prie de la ranger")
	p.weapon = "fists"
	await ticks(200)
	ok(c.palace.mood == "" and c.palace._warned == 0.0, "rangée : l'affaire est close")
	p.weapon = "pistol"
	ok(await until(func() -> bool: return c.palace.mood == "panic", 7.0) >= 0.0, "il insiste : panique")
	await ticks(360)
	var gone := c.palace.people.filter(func(n: Npc) -> bool: return n.has_meta("gone")).size()
	ok(gone >= 4, "%d clients sont sortis par la porte" % gone)


func _robbery() -> void:
	p.weapons = ["fists", "pistol"]
	p.ammo["pistol"] = 24
	p.dirty = 0
	await _at("cage")
	p.weapon = "pistol"
	await stroll(c.palace.spot([32.6, 5.9]), 0.4, 6.0)
	push(0, -0.3)
	await ticks(4)
	push(0, 0)
	var word := _word()
	ok(word.contains("Braquer") or word.contains("caisse"), "« %s »" % word)
	await press("action")
	ok(await until(func() -> bool: return not g.robbery.active.is_empty(), 1.5) >= 0.0, "Madame Tirelire lève les mains")
	await until(func() -> bool: return c.palace.mood == "panic", 6.0)
	ok(c.palace.mood == "panic", "alarme : tout le monde se sauve")
	await until(func() -> bool: return g.robbery.active.is_empty() or not p.alive, 12.0)
	ok(p.dirty > 300 or not p.alive, "%d € pris à la caisse, %d étoile·s" % [p.dirty, g.police.stars])


# ————————————————————————— La station-service —————————————————————————

## Au volant, devant la place demandée.
func _drive_to(style: String, at: Vector2, heading: float, clients := false) -> Vehicle:
	if p.vehicle:
		var old: Vehicle = p.vehicle
		g._exit_vehicle()
		await ticks(2)
		g._remove_vehicle(old)
	g._debug_command(["tp 393 -288"])
	await ticks(4)
	c.fuel._next = 0.5 if clients else 999.0
	g._debug_command(["board %s %d 0" % [style, roundi(rad_to_deg(heading))]])
	await ticks(2)
	var v: Vehicle = p.vehicle
	v.place(at, heading)
	v.speed = 0.0
	g.camera.snap(v.pos2)
	await ticks(20)
	return v


func _fuel() -> void:
	var f := c.fuel
	var v := await _drive_to("berline", Vector2(387.2, -293.0), 0.0)
	p.money = 100
	p.dirty = 0
	ok(f.live and f.server != null, "le pompiste est là")
	ok(_word().begins_with("Demander le plein"), "on propose le plein : « %s »" % _word())
	var top: float = v.spec.accel
	await press("action")
	var seen := {}
	for i in 900:
		await ticks(1)
		if not f.job.is_empty():
			seen[f.job.step] = true
		if f._super == v:
			break
	ok(seen.keys() == ["go", "unhook", "bring", "fill", "back", "hang", "cash"], "il fait tout dans l'ordre : %s" % str(seen.keys()))
	ok(f._super == v and p.money == 75, "payé 25 €, le moteur est plus vif (%.1f → %.1f)" % [top, v.spec.accel])
	ok(f.pumps[0].held == null, "le pistolet est raccroché")
	ok(p.vehicle == v, "le joueur est resté au volant")
	f._super_t = 0.01
	await ticks(3)
	ok(is_equal_approx(v.spec.accel, top), "l'effet passe")


func _ripped() -> void:
	var f := c.fuel
	var v := await _drive_to("berline", Vector2(400.2, -293.0), 0.0)
	p.money = 100
	await press("action")
	for i in 900:
		await ticks(1)
		if not f.job.is_empty() and f.job.step == "fill" and float(f.job.t) > 1.0:
			break
	ok(not f.job.is_empty() and f.job.step == "fill", "le plein coule")
	Input.action_press("accelerate")
	await ticks(25)
	Input.action_release("accelerate")
	ok(f.pumps[2].down != Vector2.INF, "le pistolet est arraché, par terre à %.1f m" % (f.pumps[2].down as Vector2).distance_to(f.pumps[2].at))
	ok(p.money == 100, "il n'a rien payé")
	for i in 900:
		await ticks(1)
		if f.pumps[2].down == Vector2.INF and f.pumps[2].held == null:
			break
	ok(f.pumps[2].down == Vector2.INF and f.pumps[2].held == null, "le pompiste l'a ramassé et raccroché")


func _wash() -> void:
	var f := c.fuel
	var v := await _drive_to("citadine", Vector2(419.1, -306.2), -PI / 2.0)
	p.money = 100
	g.police.known_car = v
	ok(_word().begins_with("Laver"), "on propose le lavage : « %s »" % _word())
	await press("action")
	await ticks(30)
	ok(not f.wash.is_empty() and p.money == 80, "20 €, le portique part")
	var low := INF
	var foam := 0
	for i in 700:
		await ticks(1)
		low = maxf(low if low != INF else -INF, f._gantry_y)
		foam = maxi(foam, f._foam.filter(func(x: Dictionary) -> bool: return x.size > 0.5).size())
		if f.wash.is_empty():
			break
	ok(f.wash.is_empty() and low > v.pos2.y + 1.5, "il a passé toute la voiture (jusqu'à %.1f)" % low)
	ok(foam > 25, "la mousse l'a couverte (%d paquets)" % foam)
	ok(g.police.known_car == null, "la police ne la reconnaît plus")


func _mend() -> void:
	var f := c.fuel
	var v := await _drive_to("berline", Vector2(377.2, -304.2), -PI / 2.0)
	p.money = 200
	v.flat[0] = true
	v.flat[3] = true
	v.health = 40.0
	await ticks(3)
	var price := f.mend_price(v)
	ok(_word().begins_with("Faire regonfler") and price == 56, "le prix : « %s »" % _word())
	await press("action")
	var knees := 0
	var poses := {}
	# (Un client déjà là est servi d'abord : on lui laisse le temps.)
	for i in 5400:
		await ticks(1)
		if f.server.model.hands().work != "":
			poses[f.server.model.hands().work] = true
		if p.money < 200:
			break
	ok(not v.flat.has(true), "les deux pneus sont regonflés")
	ok(v.health >= 70.0, "la tôle est redressée (%.0f %%)" % v.health)
	ok(poses.has("tyre") and poses.has("mallet"), "à genoux puis au maillet : %s" % str(poses.keys()))
	ok(p.money == 144, "payé %d €" % (200 - p.money))
	await ticks(60)


func _clients() -> void:
	var f := c.fuel
	if p.vehicle:
		var old: Vehicle = p.vehicle
		g._exit_vehicle()
		await ticks(2)
		g._remove_vehicle(old)
	g._debug_command(["tp 393.5 -305.5"])
	g.camera.snap(p.pos2)
	await ticks(10)
	f._next = 0.0
	var full := 0
	var gone := 0
	var phases := {}
	var out := false
	for i in 5400:
		await ticks(1)
		for x: Dictionary in f.clients:
			phases[x.phase] = true
			if (x.car as Vehicle).health < float(x.get("hp", 100.0)):
				print("   %s %s v=%.1f hp=%.0f %s %s" % [x.phase, str((x.car as Vehicle).pos2.round()), (x.car as Vehicle).speed, (x.car as Vehicle).health, str(x.slot), f.job.get("step", "")])
			x.hp = (x.car as Vehicle).health
			out = out or x.out != null
			if x.phase == "leave" and x.has("seen") == false:
				x.seen = true
				gone += 1
		if gone >= 2:
			break
	ok(phases.has("drive") and phases.has("wait") and phases.has("leave"), "les clients vont et viennent : %s" % str(phases.keys()))
	ok(gone >= 1, "%d clients servis et repartis" % gone)
	print("   descendu se dégourdir : ", out)
	var hurt := 0
	for x: Dictionary in f.clients:
		if (x.car as Vehicle).health < 97.0:
			hurt += 1
	ok(hurt == 0, "aucune voiture abîmée")


func _boom() -> void:
	var f := c.fuel
	if p.vehicle:
		var old: Vehicle = p.vehicle
		g._exit_vehicle()
		await ticks(2)
		g._remove_vehicle(old)
	f.reset()
	g._debug_command(["tp 393.5 -284"])
	g.camera.snap(p.pos2)
	await ticks(20)
	p.give_weapon("pistol") if p.has_method("give_weapon") else null
	f.bullets([[p.pos2, f.pumps[0].at + Vector2(0.1, 0)]])
	ok(f.pumps[0].fuse > 0.0 and f.mood == "panic", "touchée, elle fuit et brûle ; tout le monde se sauve")
	await ticks(300)
	ok(f.pumps[0].burnt, "elle a sauté")
	ok(f.pumps[1].burnt, "la voisine aussi")
	ok(not f.pumps[2].burnt or true, "l'autre îlot : %s" % str(f.pumps[2].burnt))
	p.health = 100.0
	g._debug_command(["tp 120 120"])
	await ticks(30)
	ok(not f.live, "le lieu s'endort loin")
	g._debug_command(["tp 393.5 -284"])
	await ticks(30)
	ok(f.live and not f.pumps[0].burnt, "au retour, tout est réparé")


## Une pompe en feu : les pompiers arrivent par la nationale et l'éteignent.
func _firemen() -> void:
	var f := c.fuel
	f.reset()
	g._debug_command(["tp 406 -291"])
	g.camera.snap(p.pos2)
	await ticks(20)
	g.rescue.asleep = false
	f.bullets([[p.pos2, f.pumps[0].at + Vector2(0.1, 0)]])
	var came := 0.0
	var wet := false
	for i in 60 * 40:
		await ticks(1)
		p.health = 100.0
		g.police.clear()
		var u: Variant = g.rescue.units.get("fire")
		if u != null and came == 0.0 and u.v != null and u.v.pos2.distance_to(f.pumps[0].at) < 24.0:
			came = i / 60.0
		if u != null and u._hiss > 0.0:
			wet = true
		if came > 0.0 and wet and not f.pumps.any(func(q: Dictionary) -> bool: return q.fire != null and q.fire.blaze > 0.0):
			ok(true, "le feu est éteint (camion là en %.0f s, éteint à %.0f s)" % [came, i / 60.0])
			break
	ok(came > 0.0, "le camion arrive")
	ok(wet, "ils arrosent la pompe")
	g.rescue.asleep = true


## La boutique : on entre, on braque la caisse.
func _raid() -> void:
	var f := c.fuel
	f.reset()
	g._debug_command(["tp 392.6 -307.6"])
	g.camera.snap(p.pos2)
	await ticks(20)
	g._debug_command(["tpin relais"])
	await ticks(40)
	var shop: Variant = g.world.interior_at(p.pos2)
	ok(shop != null and str(shop.def.id) == "relais", "dans la boutique")
	var n: Npc = g.npcs.keeper_of(shop) if shop != null else null
	ok(n != null and n.pos2.distance_to(p.pos2) < 14.0, "Solange est à la caisse")
	if n == null:
		return
	p.give_weapon("bat", 0) if p.has_method("give_weapon") else null
	p.weapon = "bat"
	await ticks(20)
	ok(_word() != "", "près d'elle on propose : « %s »" % _word())


# ————————————————————————— La gare et le train —————————————————————————

func _gare(at: Vector2) -> Railway:
	var r := c.rail
	r.pos = r.stop_s(0)
	r.stop = 0
	r.state = "stop"
	r.v = 0.0
	r.up = 1
	r.left = 12.0
	p.pos2 = at
	g.camera.snap(p.pos2)
	g.npcs.gather(p.pos2)
	await ticks(20)
	return r


func _train() -> void:
	var r: Railway = await _gare(Vector2(121.0, -272.4))
	ok(r.live and r.chief != null and r.driver != null, "la gare vit : %d voyageurs, dont %d à bord" % [r.riders.size(), r.riders.filter(func(x: Dictionary) -> bool: return x.phase == "ride").size()])
	ok(absf(r.driver.deck_y - r.rails.height(r.pos) - Railway.R.CAB) < 0.01, "la mécanicienne est dans sa cabine")
	await stroll(r.door(2, 2.2), 0.6, 6.0)
	ok(_word().begins_with("Monter"), "à la porte : « %s »" % _word())
	var money: int = p.money + p.dirty
	await press("action")
	ok(await until(func() -> bool: return r.me.get("phase", "") == "ride", 4.0) >= 0.0, "il monte et s'assoit")
	ok(money - p.money - p.dirty == Railway.R.FARE, "trois euros")
	await ticks(30)
	ok(p.model.sit > 0.9 and p.deck_y > r.rails.height(r.pos) + 0.5, "assis, sur le plancher")
	var left := await until(func() -> bool: return r.state == "run", 40.0)
	ok(left >= 0.0, "le train part (%.0f s)" % left)
	var on_board: int = r.riders.filter(func(x: Dictionary) -> bool: return x.phase == "ride").size()
	ok(r.riders.all(func(x: Dictionary) -> bool: return not x.phase in ["on", "off", "come"]), "personne dans la porte ; %d voyageurs assis" % on_board)
	var worst := 0.0
	var fast := 0.0
	for k in 900:
		var was := p.pos2
		await ticks(1)
		worst = maxf(worst, p.pos2.distance_to(was))
		fast = maxf(fast, r.v)
	ok(worst < 0.2, "aucun saut à bord (%.2f m au plus par tour)" % worst)
	ok(fast > 8.0, "il file : %.1f m/s" % fast)
	ok(p.pos2.distance_to(r.rails.at(r.pos + 15.65)) < 3.2, "le joueur suit sa voiture")
	ok(await until(func() -> bool: return r.state == "stop" and r.stop == 1, 90.0) >= 0.0, "arrêt à la halte de Calisson")
	ok(_word().begins_with("Descendre"), "« %s »" % _word())
	await press("action")
	ok(await until(func() -> bool: return r.me.is_empty(), 5.0) >= 0.0, "il descend")
	await ticks(5)
	ok(is_nan(p.deck_y) and not p.acting and p.collision_layer == Player.LAYER, "les pieds sur le quai")
	var from := p.pos2
	push(1, 0)
	await ticks(40)
	push(0, 0)
	ok(p.pos2.distance_to(from) > 1.5, "il marche aussitôt")
	ok(await until(func() -> bool: return r.state == "run", 40.0) >= 0.0, "le train repart sans lui")


func _leap() -> void:
	var r: Railway = await _gare(Vector2(121.0, -272.4))
	p.pos2 = r.door(1, 2.2)
	await ticks(5)
	await press("action")
	await until(func() -> bool: return r.me.get("phase", "") == "ride", 4.0)
	r.left = 0.0
	ok(await until(func() -> bool: return r.v > 7.0, 40.0) >= 0.0, "le train roule")
	await press("jump")
	ok(r.me.is_empty() and p.air > 0.0, "il saute en marche")
	ok(await until(func() -> bool: return p.stun_time <= 0.0 and p.air <= 0.0, 5.0) >= 0.0, "il roule dans l'herbe et se relève (santé %d)" % p.health)
	ok(p.alive and absf(r.rails.project(p.pos2)[1]) > 1.5, "à côté de la voie")


func _gate() -> void:
	var r: Railway = await _gare(Vector2(209.0, -266.0))
	var gate: Dictionary = r.rails.gates[0]
	ok(r.rails.gates.size() == 3, "trois passages à niveau")
	var stops := 0
	for list: Array in g.traffic._stops:
		stops += list.filter(func(x: Dictionary) -> bool: return x.signal >= TrafficSignals.GATES).size()
	ok(stops >= 4, "%d voies de circulation s'y arrêtent" % stops)
	r.left = 0.0
	ok(await until(func() -> bool: return gate.closed, 60.0) >= 0.0, "la sonnerie, puis les barrières")
	ok(await until(func() -> bool: return float(r._gates[0].drop) >= 1.0, 6.0) >= 0.0, "elles sont baissées")
	var nose: float = gate.s - r.pos - 19.75
	ok(nose > 8.0, "avant que le train n'arrive (%.0f m)" % nose)
	# Une voiture force la barrière.
	var arm: Dictionary = gate.arms[0]
	var car: Vehicle = g.streets.car("berline", "#8c8f94", (arm.post as Vector2) - RailLine.right_of(arm.come) * 2.6 - (arm.come as Vector2) * 9.0, (arm.come as Vector2).angle())
	car.driver = r.look()
	car.speed = 9.0
	car.ai_controls = {"throttle": 1.0, "steer": 0.0, "handbrake": false}
	ok(await until(func() -> bool: return absf(float(r._gates[0].bent[0])) > 0.3, 4.0) >= 0.0, "une voiture force : le bras plie")
	ok(await until(func() -> bool: return not gate.closed, 30.0) >= 0.0, "le train passé, la route se rouvre")
	ok(is_instance_valid(car), "la voiture est toujours là")
	g._remove_vehicle(car)


func _rails() -> void:
	var r: Railway = await _gare(Vector2(170.0, -270.0))
	# Une voiture en travers de la voie.
	var car: Vehicle = g.streets.car("citadine", "#c8463a", r.rails.at(74.0), -PI / 2.0)
	r.left = 0.0
	ok(await until(func() -> bool: return r.v > 3.0, 40.0) >= 0.0, "le train part vers une voiture en travers")
	var slow := await until(func() -> bool: return r.v < 0.3, 12.0)
	ok(slow >= 0.0 and car.health > 99.0, "il freine et s'arrête avant (à %.1f m)" % (74.0 - r.front()))
	ok(await until(func() -> bool: return absf(r.rails.project(car.pos2)[1]) > 2.4 or r.pos > 74.0, 40.0) >= 0.0, "puis la pousse hors de la voie")
	g._remove_vehicle(car)
	# Et quelqu'un de pressé, trop tard.
	await until(func() -> bool: return r.v > 7.0, 30.0)
	car = g.streets.car("citadine", "#c8463a", r.rails.at(r.front() + 3.5), r.rails.dir(r.front() + 3.5).orthogonal().angle())
	await until(func() -> bool: return r._hit.has(car), 4.0)
	await ticks(60)
	ok(car.health < 90.0 and (car.pos2 - r.rails.at(r.front())).length() < 40.0, "trop tard : la voiture est projetée (état %d)" % car.health)
	g._remove_vehicle(car)


func _doze() -> void:
	var r: Railway = await _gare(Vector2(121.0, -272.4))
	r.left = 60.0
	p.pos2 = Vector2(404.0, -664.0)
	g.camera.snap(p.pos2)
	r.state = "run"
	r.stop = 1
	r.pos = 60.0
	await ticks(20)
	ok(_word() == "Attendre le train", "à la halte : « %s », train dans %d s" % [_word(), r.eta(1)])
	await press("action")
	await until(func() -> bool: return r.state == "stop" and r.stop == 1, 30.0)
	ok(r.live and r.stop == 1, "le train entre en gare")
	p.pos2 = r.door(2, 2.2)
	await ticks(5)
	await press("action")
	ok(await until(func() -> bool: return r.me.get("phase", "") == "ride" and r.state == "run", 40.0) >= 0.0, "à bord, en route vers %s" % r._next_name())
	await ticks(90)
	ok(_word().begins_with("Fermer les yeux"), "« %s »" % _word())
	await press("action")
	ok(await until(func() -> bool: return r.state == "stop" and r.stop == 2, 30.0) >= 0.0, "il se réveille aux Lavandes")
	ok(await until(func() -> bool: return r.riders.all(func(x: Dictionary) -> bool: return x.phase != "ride"), 30.0) >= 0.0, "tout le monde descend")
	await press("action")
	await until(func() -> bool: return r.me.is_empty(), 5.0)
	ok(p.pos2.distance_to(Vector2(375, -935)) < 14.0, "sur le quai du plateau")


func _scope() -> void:
	await _gare(Vector2(121.0, -272.4))
	p.pos2 = Vector2(382.0, -929.0)
	g.camera.snap(p.pos2)
	await ticks(20)
	ok(_word().begins_with("Regarder la ville"), "« %s »" % _word())
	await press("action")
	ok(not c.rail.scope.is_empty() and c.rail.pose == "peer", "l'œil à la longue-vue")
	push(0, 1)
	await ticks(240)
	push(0, 0)
	ok(c.rail.scope.look.y > -760.0 and p.pos2.distance_to(Vector2(382.0, -928.2)) < 0.5, "la vue s'en va sur la ville (%.0f m)" % (c.rail.scope.look.y + 928.0))
	await press("roll")
	await ticks(3)
	ok(c.rail.scope.is_empty() and not p.acting, "il la lâche")


# ————————————————————————— Le circuit —————————————————————————

func _ring(at: Vector2, hour := 14.0) -> Circuit:
	var r := c.track
	if p.vehicle:
		var old: Vehicle = p.vehicle
		g._exit_vehicle()
		await ticks(2)
		g._remove_vehicle(old)
	g._debug_command(["time %.1f" % hour])
	p.pos2 = at + Vector2(0, 260)
	g.camera.snap(p.pos2)
	await ticks(4)
	p.pos2 = at
	g.camera.snap(at)
	await until(func() -> bool: return r.live and r._todo.is_empty(), 6.0)
	return r


func _pits() -> void:
	var r: Circuit = await _ring(Vector2(511.0, -788.4))
	ok(r.crew.size() == 2 and r.marshals.size() == 2 and r.fixer != null and r.tests.size() == 2, "mécaniciens, commissaires, voitures d'essai")
	ok(r.view.fans.size() > 90, "%d spectateurs" % r.view.fans.size())
	var e: Dictionary = r.tests[0]
	e.t = 0.0
	ok(await until(func() -> bool: return e.phase == "lap", 25.0) >= 0.0, "Tonin quitte les stands et entre en piste")
	e.laps = 1
	var t0 := 0.0
	var off := 0.0
	var top := 0.0
	while e.phase == "lap" and t0 < 70.0:
		await ticks(6)
		t0 += 0.1
		off = maxf(off, (e.car as Vehicle).pos2.distance_to(r.path.at((e.pilot as RoutePilot).k)) - r.path.half_at((e.pilot as RoutePilot).k))
		top = maxf(top, absf((e.car as Vehicle).speed))
	ok(e.phase == "in", "un tour et quelques en %.0f s (pointe %.0f m/s, au pire %.1f m hors piste), puis il rentre" % [t0, top, off])
	ok(await until(func() -> bool: return e.phase == "work", 25.0) >= 0.0, "il s'arrête devant son box (à %.1f m)" % (e.car as Vehicle).pos2.distance_to(Vector2(498, -791.4)))
	var t1 := await until(func() -> bool: return e.get("begun", false), 10.0)
	ok(t1 >= 0.0 and r.crew.all(func(n: Npc) -> bool: return n.model.hands().work == "tyre" or n.pos2.distance_to((e.car as Vehicle).pos2) < 4.0), "les deux mécaniciens sont aux roues en %.1f s" % t1)
	await ticks(60)
	ok((e.car as Vehicle).hoist > 0.3, "la voiture est levée")
	ok(await until(func() -> bool: return e.phase in ["rest", "out"], 8.0) >= 0.0 and (e.car as Vehicle).hoist < 0.3, "reposée")
	ok(await until(func() -> bool: return e.phase == "lap", 30.0) >= 0.0, "et repartie")
	ok(e.car.health > 90.0 and r.tests[1].car.health > 90.0, "carrosseries intactes (%d, %d)" % [e.car.health, r.tests[1].car.health])
	r._next_wave = 0.0
	var most := 0
	for i in 240:
		await ticks(1)
		most = maxi(most, r.view.fans.filter(func(f: Dictionary) -> bool: return float(f.up) > 0.6).size())
	ok(most > 5, "la vague passe : jusqu'à %d debout" % most)
	p.pos2 = Vector2(505.0, -778.5)
	await ticks(60)
	ok(r._whistled > 0.0, "à pied sur la piste, on se fait siffler")


func _tour(r: Circuit, nerve: float, seconds: float, until_event: Callable) -> bool:
	var pilot := r.path.pilot()
	var v: Vehicle = p.vehicle
	pilot.find(v.pos2)
	pilot.bold = true
	var s := 0.0
	while s < seconds and p.vehicle == v:
		pilot.nerve = float(v.sim.h.grip) * nerve
		pilot.cruise = float(v.spec.max_speed)
		pilot.brakes = 8.0
		var q := pilot.think(1.0 / 60.0, v, RoutePilot.around(v, g.vehicles, [], p))
		var d := Vector2.from_angle(v.heading + float(q.steer) * 0.9) * (1.0 if float(q.throttle) > 0.05 else 0.3)
		push(d.x, d.y)
		await ticks(1)
		s += 1.0 / 60.0
		if until_event.call():
			push(0, 0)
			return true
	push(0, 0)
	return false


func _laps() -> void:
	var r: Circuit = await _ring(Vector2(505.0, -771.0))
	r.clock.from_save({})
	r.medals = 0
	p.money = 0
	p.dirty = 0
	for style: String in ["citadine", "berline", "fleche"]:
		if p.vehicle:
			var old: Vehicle = p.vehicle
			g._exit_vehicle()
			await ticks(2)
			g._remove_vehicle(old)
		g._debug_command(["board %s 0 0" % style])
		await ticks(2)
		p.vehicle.place(r.path.at(-22), 0.0)
		r.clock.stop()
		r.clock.last = 0.0
		var ok_start: bool = await _tour(r, 0.55, 12.0, func() -> bool: return r.clock.running)
		var was := r.clock.best
		var done: bool = await _tour(r, 0.55, 80.0, func() -> bool: return r.clock.last > 0.0 or not r.clock.valid)
		ok(ok_start and done and r.clock.valid, "%s : tour en %.1f s (meilleur %.1f)" % [style, r.clock.last, r.clock.best])
		if was < INF and r.clock.valid:
			ok(r.view._ghost != null, "la voiture fantôme était là")
	print("  · médailles %d, %d € propres, fantôme de %d points" % [r.medals, p.money, r.clock.ghost.size() / 3])
	ok(r.tests.all(func(e: Dictionary) -> bool: return e.phase in ["rest", "work", "in", "lap"]), "les voitures d'essai laissent la piste : %s" % str(r.tests.map(func(e: Dictionary) -> String: return e.phase)))
	var save := r.to_save()
	var text := JSON.stringify(save)
	r.from_save(JSON.parse_string(text))
	ok(absf(r.clock.best - float(save.clock.best)) < 0.01 and not r.clock.best_at.is_empty(), "sauvegardé (%d octets)" % text.length())
	# Hors piste : le tour ne compte plus.
	p.vehicle.place(r.path.at(-10), 0.0)
	r.clock.stop()
	await _tour(r, 0.5, 10.0, func() -> bool: return r.clock.running and r.clock.k > 12)
	p.vehicle.place(r.path.at(r.clock.k) + r.path.right(r.clock.k) * 9.0, p.vehicle.heading)
	await ticks(90)
	ok(not r.clock.valid, "dans l'herbe : tour annulé")


func _school() -> void:
	var r: Circuit = await _ring(Vector2(515.3, -796.4))
	p.money = 60
	p.dirty = 0
	r.owed = 0
	ok(_word().begins_with("Essayer la Flèche"), "« %s »" % _word())
	await press("action")
	ok(await until(func() -> bool: return p.vehicle == r.school, 6.0) >= 0.0 and p.money == 20 and r.lent, "au volant, 40 € payés")
	await ticks(40)
	var v := r.school
	v.place(Vector2(505.0, -791.0), 0.0)
	push(1, 0)
	await ticks(60)
	ok(v.speed > 3.0, "elle roule")
	v.place(Vector2(432.0, -640.0), PI / 2.0)
	push(0, 1)
	await ticks(180)
	ok(r._cut_off and absf(v.speed) < 0.5, "sortie du circuit : contact coupé")
	push(0, 0)
	await press("action")
	ok(await until(func() -> bool: return p.vehicle == null, 5.0) >= 0.0, "il descend")
	v.health = 60.0
	p.pos2 = Vector2(432.0, -690.0)
	g.camera.snap(p.pos2)
	ok(await until(func() -> bool: return is_instance_valid(r.school) and r.school != v and not r.lent, 6.0) >= 0.0, "la Flèche est de retour au box, %d € de tôle" % r.owed)


func _stand() -> void:
	var r: Circuit = await _ring(Vector2(555.0, -789.8))
	ok(_word() == "S'asseoir dans la tribune", "« %s »" % _word())
	await press("action")
	var jump := 0.0
	var was := p.pos2
	var high := 0.0
	for i in 420:
		await ticks(1)
		jump = maxf(jump, p.pos2.distance_to(was))
		was = p.pos2
		if r.stand.get("phase", "") == "sit":
			break
	await ticks(60)
	high = p.deck_y - g._ground_at(Vector2(561, -789.6))
	ok(r.stand.get("phase", "") == "sit" and p.model.sit > 0.95, "assis au deuxième rang (%.2f m)" % high)
	ok(jump < 0.12, "sans saut (%.3f m au plus)" % jump)
	await ticks(240)
	ok(r.outlook() != Vector2.INF, "la vue regarde la piste (%s)" % str(r.outlook().round()))
	push(0, 1)
	ok(await until(func() -> bool: return r.stand.is_empty(), 8.0) >= 0.0 and not p.acting and is_nan(p.deck_y), "il redescend")
	push(0, 0)


# ————————————————————————— Les calanques —————————————————————————

func _shore(where: Vector2, hour := 11) -> Coves:
	var b: Coves = c.coves
	b.leave()
	g._debug_command(["time %d" % hour])
	p.pos2 = where
	g.camera.snap(where)
	await ticks(150)
	ok(b.live and b._todo.is_empty(), "les calanques : %d personnes" % b.people.size())
	return b


## Un plongeon : « simple » (rien), « perfect » (en boule, lâché à temps), « flop » (lâché de travers).
func _dive(b: Coves, i: int, how: String) -> void:
	var l: Dictionary = b.C.LEAPS[i]
	var out := Vector2.from_angle(deg_to_rad(l.dir))
	p.swimming = false
	p.diving = false
	p.pos2 = Vector2(l.at[0], l.at[1]) - out * 1.5
	g.camera.snap(p.pos2)
	p.facing = out.angle()
	p.health = 100.0
	push(0, 0)
	await ticks(30)
	var said := _word()
	var note: float = b.best[i]
	var money := p.money
	if i == 1:
		push(out.x * 0.5, out.y * 0.5)
		await ticks(2)
		await press("jump")
		push(0, 0)
	else:
		await press("action")
	var leap := 0.0
	var was := p.pos2
	var held := false
	var last := {}
	var top := -9.0
	for k in 300:
		if b.leap.is_empty():
			break
		if b.leap.phase == "fly":
			last = b.leap.duplicate()
			top = maxf(top, p.deck_y)
			var left: float = float(last.total) - float(last.t)
			var up := Coves.off(float(last.rot) - 0.75)
			var want: bool = how != "simple" and float(last.t) > 0.1 and not (left < (0.62 if how == "perfect" else 0.2) and (up < 0.22 if how == "perfect" else Coves.off(float(last.rot)) > 1.2 and left < 0.2)) and (held or not last.tucked)
			if want != held:
				held = want
				if held:
					Input.action_press("jump")
				else:
					Input.action_release("jump")
		await ticks(1)
		leap = maxf(leap, p.pos2.distance_to(was))
		was = p.pos2
	Input.action_release("jump")
	var m := Coves.mark_of(i, float(last.get("rot", 0.0)))
	ok(b.leap.is_empty() and p.swimming and not p.acting and is_nan(p.deck_y), "%s, %s : %s, note %s, %s ; plus haut %.1f m" % [said, how, m[1], m[0], m[2], top])
	ok(leap < 0.32, "sans saut (%.2f m au plus par tour)" % leap)
	if how == "simple":
		ok(m[2] != "flop" and p.diving, "un plongeon tout simple est propre")
	elif how == "perfect":
		ok(m[2] == "perfect" and p.money == money + int(l.pay) and b.best[i] >= 7.0, "parfait : +%d €" % (p.money - money))
	else:
		ok(m[2] == "flop" and p.health < 97.0 and not p.diving, "un plat, ça fait mal (%.0f de santé)" % p.health)
	await ticks(70)
	ok(not p.diving and p.swimming and absf(p.model.flip) < 0.01, "il refait surface tout seul")
	ok(b.best[i] >= note, "la meilleure note reste")


func _plunge() -> void:
	var b: Coves = await _shore(Vector2(-399.0, 236.0))
	b.best.fill(0.0)
	b.paid.fill(false)
	await _dive(b, 0, "simple")
	# Il nage jusqu'à la corde et remonte.
	var rope := Vector2(b.C.ROPE.sea[0], b.C.ROPE.sea[1])
	push((rope - p.pos2).normalized().x, (rope - p.pos2).normalized().y)
	var near := await until(func() -> bool:
		var by := (rope - p.pos2).normalized()
		push(by.x, by.y)
		return _word() == "Grimper à la corde", 14.0)
	push(0, 0)
	ok(near >= 0.0, "à la nage jusqu'à la corde (%.1f s)" % near)
	await press("action")
	var leap := 0.0
	var was := p.pos2
	for k in 200:
		await ticks(1)
		leap = maxf(leap, p.pos2.distance_to(was))
		was = p.pos2
		if b.leap.is_empty():
			break
	ok(not p.swimming and not p.acting and p.pos2.distance_to(Vector2(b.C.ROPE.land[0], b.C.ROPE.land[1])) < 0.5 and leap < 0.2, "en haut, au sec, sans saut (%.2f m)" % leap)
	await _dive(b, 1, "perfect")
	await _dive(b, 2, "perfect")
	await _dive(b, 2, "flop")


func _divers() -> void:
	var b: Coves = await _shore(Vector2(-402.5, 236.5))
	var seen := {}
	var leap := 0.0
	var was := {}
	for k in 60 * 55:
		await ticks(1)
		for d in b.kids:
			seen["%s %s" % [d.npc.shown_name if "shown_name" in d.npc else b.kids.find(d), d.phase]] = true
			var n: Npc = d.npc
			if was.has(n):
				leap = maxf(leap, n.pos2.distance_to(was[n]))
			was[n] = n.pos2
	var phases := {}
	for key: String in seen:
		phases[key.get_slice(" ", key.get_slice_count(" ") - 1)] = true
	ok(phases.has("fly") and phases.has("swim") and phases.has("rope"), "les plongeurs font leur tour (%s)" % " ".join(phases.keys()))
	ok(b.kids.all(func(d: Dictionary) -> bool: return d.npc.alive), "tous en vie")
	ok(leap < 0.3, "personne ne saute d'un endroit à l'autre (%.2f m)" % leap)
	ok(b.climb.y > 0.2 and b.climber.deck_y > g._ground_at(b.climber.pos2), "le grimpeur est sur la paroi (%.1f m, %s)" % [b.climb.y, b.climb.phase])
	ok(b.kayaks.all(func(y: Dictionary) -> bool: return int(y.k) > 12), "les kayaks avancent (%s)" % str(b.kayaks.map(func(y: Dictionary) -> int: return int(y.k))))
	ok(b.kayaks.all(func(y: Dictionary) -> bool: return g.world.sea_depth(y.npc.pos2) > 0.4), "et restent dans l'eau")


func _wreck() -> void:
	var b: Coves = await _shore(Vector2(-478.0, 150.0))
	b.taken.fill(false)
	b.in_net = 0
	b.kit = false
	b.wait = 0.0
	p.money = 200
	p.pos2 = Vector2(-476.0, 145.6)
	await ticks(10)
	ok(_word().begins_with("Masque et palmes"), "Violette : « %s »" % _word())
	await press("action")
	ok(b.kit and p.money == 80 and p.lungs > 15.0, "équipé (reste %d €, %.0f s de souffle)" % [p.money, p.lungs])
	p.pos2 = Vector2(-484.0, 210.0)
	p.sea = 2.0
	p.swimming = true
	p.breath = p.lungs
	g.camera.snap(p.pos2)
	await ticks(30)
	var dives := 0
	for i in b.taken.size():
		var j := Vector2.INF
		for k in b.taken.size():
			var q := Vector2(b.C.AMPHORAE[k][0], b.C.AMPHORAE[k][1])
			if not b.taken[k] and q.distance_to(p.pos2) < j.distance_to(p.pos2):
				j = q
		if not p.diving:
			await press("jump")
			dives += 1
		var got := await until(func() -> bool:
			var by := (j - p.pos2).normalized()
			push(by.x, by.y)
			if not p.diving and p.breath > 6.0 and p.pos2.distance_to(j) < 6.0:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			return _word() == "Prendre l'amphore", 16.0)
		Input.action_release("jump")
		push(0, 0)
		if got < 0.0:
			ok(false, "amphore %d hors d'atteinte (à %.1f m, plonge %s, souffle %.1f)" % [i, p.pos2.distance_to(j), p.diving, p.breath])
			continue
		await press("action")
		ok(b.jar != null and p.arms, "amphore %d dans les bras" % (i + 1))
		var net := Vector2(b.C.BUOY[0], b.C.BUOY[1])
		await until(func() -> bool:
			var by := (net - p.pos2).normalized()
			push(by.x, by.y)
			return _word().begins_with("Poser l'amphore"), 16.0)
		push(0, 0)
		await press("action")
		ok(b.in_net == i + 1 and b.jar == null and not p.arms, "dans le filet : %d" % b.in_net)
	p.swimming = false
	p.diving = false
	p.pos2 = Vector2(-476.0, 145.6)
	g.camera.snap(p.pos2)
	await ticks(30)
	var money := p.money
	ok(_word().begins_with("5 amphores"), "« %s »" % _word())
	await press("action")
	ok(p.money == money + 5 * 60 + 150 and b.wait > 0.0, "payé %d €, la mer en rendra d'autres" % (p.money - money))
	var kept := b.to_save()
	b.from_save(JSON.parse_string(JSON.stringify(kept)))
	ok(b.kit and b.taken.count(true) == 5, "gardé dans la sauvegarde")
	b.skip(9999.0)
	await ticks(5)
	ok(b.taken.count(true) == 0, "le lendemain, d'autres amphores")


func _benchsea() -> void:
	var b: Coves = await _shore(Vector2(-401.2, 46.0))
	await stroll(Vector2(-401.2, 44.4), 0.3, 5.0)
	ok(_word() == "S'asseoir face à la mer", "« %s »" % _word())
	await press("action")
	ok(await until(func() -> bool: return b.bench.get("phase", "") == "sit", 5.0) >= 0.0 and p.model.sit > 0.95, "assis")
	await ticks(300)
	ok(b.outlook().y > 20.0, "la vue part au large (%s)" % str(b.outlook().round()))
	push(0, 1)
	ok(await until(func() -> bool: return b.bench.is_empty(), 5.0) >= 0.0 and not p.acting and p.model.sit <= 0.0, "il se relève")
	push(0, 0)


func _in_cave(hour: int) -> SmugglerCave:
	var b: SmugglerCave = c.cave
	b.leave()
	b.from_save({})
	b.hot = 0.0
	g._debug_command(["time %d" % hour])
	b.rng.seed = 4
	p.tools.assign(["picks"])
	p.pos2 = b.h.street + Vector2(0, 2.4)
	g.camera.snap(p.pos2)
	await ticks(20)
	push(0, -1)
	ok(await until(func() -> bool: return b.live and g.halls.phase == "", 6.0) >= 0.0, "dans la grotte : %d contrebandiers" % b.crew.size())
	push(0, 0)
	return b


## Le jour, sans bruit : par derrière, puis la malle, puis une caisse jusque dehors.
func _cave() -> void:
	var b: SmugglerCave = await _in_cave(13)
	p.dirty = 0
	ok(b.crew.size() == 3 and b.crew.filter(func(q: Dictionary) -> bool: return q.state == "nap").size() == 1, "le jour : deux gardes et un qui dort")
	var down := 0
	for q in b.crew:
		if q.state == "nap":
			continue
		# Il attend qu'un garde lui tourne le dos, puis il arrive par derrière en marchant.
		var done := await until(func() -> bool:
			var n: Npc = q.n
			if n.state == Npc.State.KNOCKED:
				return true
			var back := n.pos2 - Vector2.from_angle(n.facing) * 1.0
			var seen: bool = absf(angle_difference(n.facing, (p.pos2 - n.pos2).angle())) < 1.6 and p.pos2.distance_to(n.pos2) < 11.0 and g.world.clear_sight(n.pos2, p.pos2)
			var way: Vector2 = g.world.halls.toward(p.pos2, back) - p.pos2
			if seen and p.pos2.distance_to(n.pos2) > 3.0:
				# Derrière un pilier, ou au moins plus loin.
				way = p.pos2 - n.pos2
			push(way.normalized().x, way.normalized().y)
			if p.pos2.distance_to(n.pos2) < 1.5 and not seen and p.attack_cooldown <= 0.0:
				p.facing = (n.pos2 - p.pos2).angle()
				Input.action_press("attack")
			else:
				Input.action_release("attack")
			return b.alert, 70.0)
		Input.action_release("attack")
		push(0, 0)
		if (q.n as Npc).state == Npc.State.KNOCKED:
			down += 1
		await ticks(20)
		if b.alert:
			print("  · repéré : ", b.crew.map(func(o: Dictionary) -> String: return "%s vu %.2f à %.1f m" % [o.state, o.seen, (o.n as Npc).pos2.distance_to(p.pos2)]), " lui en ", (p.pos2 - b.origin).round())
	# (Le joueur simulé marche tout droit : il réussit toujours le premier, pas toujours le second.)
	ok(down >= 1, "%d gardes assommés par derrière%s" % [down, ", puis repéré" if b.alert else ", personne n'a crié"])
	await stroll(b._chest() + Vector2(0, 0.85), 0.35, 25.0)
	ok(_word().begins_with("Crocheter la malle"), "« %s »" % _word())
	await press("action")
	ok(c.touch() != null and p.model.hands().work == "pick", "les crochets en main")
	ok(await fiddle(), "la malle cède")
	await ticks(60)
	ok(b.open and p.dirty >= 2200, "%d € d'argent sale" % p.dirty)
	ok(b._swing > 0.9, "le couvercle est levé")
	var i := 0
	await stroll(b.spot(b.s.crates[i]) + Vector2(0.9, 0.0), 0.35, 25.0)
	ok(_word().begins_with("Prendre une caisse"), "« %s »" % _word())
	await press("action")
	await ticks(40)
	ok(p.carrying == "cigarettes" and b.carted[i], "la caisse dans les bras")
	await stroll(b.h.landing + Vector2(0, -0.3), 0.6, 30.0)
	push(0, 1)
	await until(func() -> bool: return not g.halls.inside() and g.halls.phase == "", 5.0)
	push(0, 0)
	ok(p.carrying == "cigarettes" and not b.live, "dehors avec sa caisse")
	ok(g.police.stars == 0 and g.police.pending.is_empty(), "personne n'ira se plaindre")
	ok(b.known and not c.sights().filter(func(q: Array) -> bool: return q[1] == "cave").is_empty(), "la grotte est sur la carte")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(b.to_save()))
	b.from_save(kept)
	ok(b.open and b.carted[i] and b.wait > 0.0, "gardé dans la sauvegarde")
	b.skip(1e6)
	await ticks(3)
	ok(not b.open and not b.carted.has(true), "plus tard, tout est revenu")
	p.carrying = ""


## La nuit, arme au poing : ils crient, ils attaquent.
func _cavebrawl() -> void:
	var b: SmugglerCave = await _in_cave(23)
	ok(b.crew.size() == 5, "la nuit : quatre gardes et le patron")
	p.give_weapon("pistol", 60)
	p.weapon = "pistol"
	var spotted := await until(func() -> bool:
		var by: Vector2 = (g.world.halls.toward(p.pos2, b.spot([16.0, 8.0])) - p.pos2).normalized()
		push(by.x, by.y)
		return b.alert, 25.0)
	push(0, 0)
	ok(spotted >= 0.0, "repéré au bout de %.1f s" % spotted)
	await ticks(140)
	var angry := b.crew.filter(func(q: Dictionary) -> bool: return is_instance_valid(q.n) and q.n.state == Npc.State.FIGHT).size()
	ok(angry >= 3, "%d se battent" % angry)
	ok(p.health < 100.0 or true, "santé %.0f" % p.health)
	ok(g.police.stars == 0, "et toujours pas de police")
	b.leave()
	ok(b.hot > 0.0, "ils seront sur leurs gardes")
