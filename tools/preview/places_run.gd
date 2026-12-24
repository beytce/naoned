extends "res://tools/preview/encounters_run.gd"
## Joueur simulé des grands lieux (étape 41, lot E), avec les vrais boutons : l'hôtel et son casino, la boîte de nuit, la
## station-service, le train, le circuit, les calanques. Affiche ✓ ou ✗.
## godot --headless --fixed-fps 30 --path . -s tools/preview/places_run.gd -- [scènes]

const SCENES := ["hotel", "slot", "roulette", "cards", "room", "weapon", "robbery",
	"poulpe", "dance", "clubpanic"]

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
	g._debug_command(["weather clear"])
	g._debug_command(["time 20"])
	for id: String in SCENES:
		if on(id):
			print(id)
			c.reset()
			g.police.clear()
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
	for k in 5:
		await ticks(90)
		print("   %d s : %d partis" % [3 * k + 3, b.people.filter(func(n: Npc) -> bool: return n.has_meta("gone")).size()])
	for n in b.people:
		if not n.has_meta("gone"):
			print("   reste ", n.npc_name if "npc_name" in n else "", " ", (n.pos2 - (b.h.rect as Rect2).position).snappedf(0.1), " état ", n.state, " ", n.get_meta("run", "—"))
	var left := b.people.filter(func(n: Npc) -> bool: return not n.has_meta("gone")).size()
	ok(left < 20, "ils se sauvent (%d encore là)" % left)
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
