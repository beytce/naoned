class_name HandWork
extends RefCounted
## Les mains au travail (étape 40, parcours témoin) : ce que le jeu fait déjà — payer, prendre, poser, forcer, mettre
## un masque, encaisser, fuir, appeler à la radio — devient un geste à l'écran. On lit l'état du jeu, on n'y change
## rien : argent, étoiles, butin et caisses sont comptés avant que la main ne bouge. Durées : data/gestures.gd.

const DATA := preload("res://data/gestures.gd")
const FLOOR := HeistView.FLOOR
## Au-delà, personne ne voit une main bouger.
const NEAR := 34.0

var g: Node
var p: Player
## Le marchand à qui l'on parle, et ce qu'on lui a acheté (le geste vient en sortant du menu).
var keeper: Npc
var _bought := false
## Petites scènes : [{who: [Node…], t, steps: [[seconde, Callable], …]}].
var _scenes: Array[Dictionary] = []
## Objets qui volent jusqu'au sac : {node, from, t}.
var _flying: Array[Dictionary] = []
var _next_bill := 0.0
## Course : la vitesse d'il y a un instant, pour les arrêts nets.
var _fast := 0.0
var _health := 100.0
var _bag := -1.0
## Agents qui sortent de leur voiture : agent → {from, t}.
var _exits := {}
## État vu à l'image d'avant : passant → état.
var _was := {}
## Passants qui ont remarqué le héros : numéro → secondes depuis (au-delà de NOTICE_EVERY, ils peuvent le revoir).
var _noticed := {}
var _meshes := {}


func _init(game: Node) -> void:
	g = game
	p = game.player


# ————————————————————————— Le joueur —————————————————————————

var _halt_t := 0.0


func update(delta: float) -> void:
	_halt_t -= delta
	_play(delta)
	_fly(delta)
	var h := p.model.hands()
	if p.health < _health - 0.5 or not p.alive or p.stun_time > 0.0 or p.vehicle:
		h.stop()
	_health = p.health
	_bag_on_back()
	if p.vehicle or not p.alive:
		h.work = ""
		_fast = 0.0
		stand = Vector2.ZERO
		stride = 0.0
		h.slant = 0.0
		h.near = 0
		return
	_working(h, delta)
	_skid(h, delta)
	_beside(h, delta)
	# Il s'en va pendant qu'il paie : la main retombe.
	if h.what in ["pay", "receive", "stretch", "admire", "shake"] and Controls.move().length() > 0.5 and not p.acting:
		h.stop()


## Écart à l'écran du héros (m), et l'allure du pas qu'il fait pour y aller : derrière les poignées de la perceuse
## quand il s'en sert, à côté du trépied ou des caisses quand il passe. Comme _elbow_room : pour le jeu, il n'a pas bougé.
var stand := Vector2.ZERO
var stride := 0.0


## Travaux de face contre une porte au nord : sans un quart de tour, son dos cacherait ses mains et l'outil.
const FACING_IT := ["pry", "pick", "listen", "cut", "tap", "fill", "type"]


func _beside(h: FigureTasks, delta: float) -> void:
	var goal := Vector2.ZERO
	var turn := 0.0
	if h.work in FACING_IT and sin(p.facing) < -0.6 and h.crate == Vector3.INF:
		var side := 1.0 if not g.world.blocked(p.pos2 + Vector2(-DATA.WORK_STEP, 0), 0.25) else -1.0
		goal = Vector2(-DATA.WORK_STEP * side, 0)
		turn = -angle_difference(p.facing, -PI / 2.0 + side * DATA.WORK_TURN)
	for id: String in g.heists.order:
		var site: Dictionary = g.heists.sites[id]
		if site.drill.is_empty() or p.pos2.distance_to(g._heist_view.drill_spot(site)[0]) > 20.0:
			continue
		var d: Array = g._heist_view.drill_spot(site)
		var off: Vector2 = p.pos2 - d[0]
		if h.work == "drill":
			# Derrière ses poignées et un peu sur le côté : la mèche et la porte restent visibles.
			var way: Vector2 = d[1]
			var across := Vector2(absf(way.y), way.x)
			var here: Vector2 = d[0] + way * 0.5 + across * 0.66
			goal = here - p.pos2
			turn = -angle_difference(p.facing, (d[0] + way * 0.25 - here).angle())
		elif off.length() < HeistView.DRILL_ROOM:
			goal = (off.normalized() if off.length() > 0.02 else d[1]) * HeistView.DRILL_ROOM - off
	var furniture: String = g.days.at_furniture()
	if furniture != "" or h.what in ["safe", "wardrobe"]:
		# Devant son coffre ou son armoire : là où l'on voit le battant tourner.
		var kind := furniture if furniture != "" else h.what
		var here: Vector2 = g.days.stand_for(kind)
		goal = here - p.pos2
		turn = -angle_difference(p.facing, (g.home.spot(kind) + Vector2(0, 0.3) - here).angle())
	if goal == Vector2.ZERO:
		goal = g._smuggling_view.aside(p.pos2)
	if goal != Vector2.ZERO and g.world.blocked(p.pos2 + goal, 0.25):
		goal = Vector2.ZERO
	# À couvert : l'épaule contre l'abri, tourné vers l'extérieur. Dès qu'il vise ou tire, il reprend sa garde.
	var busy := p.model.aim > 0.0 or p.model.swing > 0.0 or Input.is_action_pressed("aim") or h.busy()
	if p.cover and not busy and goal == Vector2.ZERO:
		var back := (-p.cover_dir).angle()
		var side := signf(angle_difference(back, p.facing)) if absf(angle_difference(back, p.facing)) > 0.05 else 1.0
		goal = p.cover_dir * DATA.COVER_STEP
		turn = -angle_difference(p.facing, back + side * DATA.COVER_TURN)
	elif busy and turn == 0.0 and h.work == "":
		h.slant = move_toward(h.slant, 0.0, 18.0 * delta)
	# Quand il paie, de trois quarts lui aussi : le comptoir est au nord, sa tête cacherait sa main.
	if p.vehicle == null and p.speed() < 0.3 and sin(p.facing) < -0.3 and _scenes.any(func(s: Dictionary) -> bool: return s.has("deal") and s.who[0] == p.model):
		var side := -1 if p.weapon != "fists" or cos(p.facing) < -0.3 else 1
		h.near = side
		turn = -angle_difference(p.facing, -PI / 2.0 + side * DATA.COUNTER_TURN)
	# Le téléphone aussi : dos à la caméra, il pivote pour qu'on voie l'écran s'allumer dans sa main.
	var swift := 4.5
	if h.what == "phone" and p.speed() < 0.3 and sin(p.facing) < 0.2:
		turn = -angle_difference(p.facing, DATA.PHONE_TURN if cos(p.facing) >= 0.0 else PI - DATA.PHONE_TURN)
		swift = 10.0
	h.slant = move_toward(h.slant, turn, swift * delta)
	if h.slant == 0.0 or h.work != "":
		h.near = 0
	p.model.rotation.y += h.slant
	var was := stand
	stand = stand.move_toward(goal, 3.2 * delta)
	stride = was.distance_to(stand) / maxf(delta, 0.001)


## Le travail en cours : pied-de-biche, crochets, molette, perceuse, sac à remplir…
func _working(h: FigureTasks, delta: float) -> void:
	var was := h.work
	h.work = ""
	h.bar = true
	var w: Dictionary = g.heists.work
	if not w.is_empty():
		var site: Dictionary = g.heists.sites[w.site]
		var touch: HeistTouch = w.get("touch", null)
		var at := _spot(site, w)
		if touch:
			h.work = {"pick": "pick", "dial": "listen", "drill": "drill", "cut": "cut"}.get(touch.kind, "tap")
			h.turn = touch.value if touch.kind == "dial" else touch.progress * 1.0
		else:
			h.work = {"gate": "pry", "staff": "pry", "lift": "heave", "grab": "fill", "hatch": "heave", "plant": "fill", "copy": "type", "guise": "button", "badge": "pilfer",
				"screens": "tap", "mute": "cut", "combo": "tap"}.get(String(w.what), "tap")
			h.bar = p.tools.has("crowbar")
		h.work_at = Vector3(at.x, _floor(at) + FLOOR + 1.05, at.y)
		# Il se tourne vers ce qu'il trafique.
		if at.distance_to(p.pos2) > 0.2 and Controls.move().length() < 0.3:
			p.facing = rotate_toward(p.facing, (at - p.pos2).angle(), 12.0 * delta)
		if h.work == "fill":
			_bills(site, int(w.get("index", -1)), delta)
	elif not (g.harbor_side.smuggling.work as Dictionary).is_empty():
		h.work = "pry"
		h.work_at = Vector3.INF
	elif g.strangers and g.strangers.tale and g.strangers.tale.pose != "":
		# L'histoire d'un inconnu lui occupe les mains (plateau, jumelles, serrure…).
		h.work = g.strangers.tale.pose
		h.work_at = g.strangers.tale.pose_at
	elif g.viewfinder and g.viewfinder.is_open:
		h.work = "shoot"
	elif g.races and g.races.pose != "":
		h.work = g.races.pose
	elif g.coups and not (g.coups.hands() as Array).is_empty():
		# Distributeur arraché, fourgon, villa : forcer, percer, écouter le coffre, tourner le treuil.
		h.work = g.coups.hands()[0]
		h.work_at = g.coups.hands()[1]
		if g.coups.touch():
			h.turn = g.coups.touch().value if g.coups.touch().kind == "dial" else g.coups.touch().progress
	elif g.places and not (g.places.hands() as Array).is_empty():
		# Une table de casino, la piste de danse…
		h.work = g.places.hands()[0]
		h.work_at = g.places.hands()[1]
	if h.work == "pry":
		if fmod(h.m._time * 7.0, TAU) < 7.0 * delta:
			g.sound.play("port_forks", -20.0, 0.12)
	if was != "" and h.work == "":
		_next_bill = 0.0


## Où sont les mains : la porte, le coffre, la vitrine, le boîtier, les billets.
func _spot(site: Dictionary, w: Dictionary) -> Vector2:
	match String(w.what):
		"fuse": return site.fuse
		"backup": return site.origin + Heists._v(site.cfg.backup) + Vector2(0.5, 0)
		"code": return g.heists.door_rect(site, "staff_door").get_center()
		"lift": return g.heists.door_rect(site, "gate").get_center()
		"grab": return site.loot[int(w.index)].pos
	return g.heists._target(site, w)


## Les liasses quittent la pile une à une pendant qu'on remplit le sac.
func _bills(site: Dictionary, index: int, delta: float) -> void:
	_next_bill -= delta
	if _next_bill > 0.0 or index < 0 or index >= site.loot.size():
		return
	_next_bill = 0.24
	var l: Dictionary = site.loot[index]
	if l.kind == "crown":
		return
	fly(l.pos + Vector2(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2)), 0.45, String(l.kind))
	g.sound.play("draw_cloth", -22.0, 0.2)


## Course coupée net : il plante les talons.
func _skid(h: FigureTasks, delta: float) -> void:
	var v := p.speed()
	var stick := Controls.move()
	if _fast > Player.RUN * 0.86 and stick.length() < 0.25 and p.air <= 0.0 and not p.swimming and h.what == "" and not g.gestures.busy():
		h.begin("skid")
		var toe := p.pos2 + p.vel2.normalized() * 0.35
		g.effects.dust(toe, g._ground_at(toe))
		g.effects.dust(p.pos2, g._ground_at(p.pos2))
		g.sound.play("skid_shoe", -17.0, 0.08)
		_fast = 0.0
		return
	_fast = maxf(v, _fast - 60.0 * delta) if stick.length() > 0.25 else maxf(v, _fast - 90.0 * delta)
	if h.what == "skid" and stick.length() > 0.4:
		h.stop()


## Un objet pris file de sa place jusqu'au sac, en rapetissant.
func fly(from: Vector2, height: float, kind: String) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh({"gold": "gold_0", "jewels": "crown"}.get(kind, "notes"))
	mi.material_override = g._decor.decor_material() if kind == "gold" else null
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	var start := Vector3(from.x, _floor(from) + FLOOR + height, from.y)
	mi.position = start
	mi.rotation.y = randf() * TAU
	_flying.append({"node": mi, "from": start, "t": 0.0, "size": 0.45 if kind == "gold" else 1.0})


func _mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		match id:
			"gold_0":
				var kit := MeshKit.new()
				PlantKit.place_xf(kit, "gold_0", Transform3D(), 1.0, {})
				_meshes[id] = kit.build()
			"crown":
				var ball := SphereMesh.new()
				ball.radius = 0.07
				ball.height = 0.14
				ball.radial_segments = 8
				ball.rings = 4
				var m := StandardMaterial3D.new()
				m.albedo_color = Color("#f0c14b")
				m.metallic = 0.5
				m.roughness = 0.2
				ball.material = m
				_meshes[id] = ball
			_:
				var box := BoxMesh.new()
				box.size = Vector3(0.2, 0.06, 0.1)
				var m := StandardMaterial3D.new()
				m.albedo_color = Color("#7fa37a")
				box.material = m
				_meshes[id] = box
	return _meshes[id]


func _fly(delta: float) -> void:
	for f in _flying.duplicate():
		f.t += delta
		var k := clampf(float(f.t) / DATA.FLY, 0.0, 1.0)
		var node: MeshInstance3D = f.node
		var goal: Vector3 = p.model.body.global_transform * Vector3(-0.12, 0.5, 0.22)
		var e := smoothstep(0.0, 1.0, k)
		node.position = (f.from as Vector3).lerp(goal, e) + Vector3(0, 0.25 * sin(k * PI), 0)
		node.scale = Vector3.ONE * float(f.size) * lerpf(1.0, 0.25, e)
		if k >= 1.0:
			_flying.erase(f)
			node.queue_free()


## Le butin tombe dans le sac (événement « loot » des casses).
func loot(e: Dictionary) -> void:
	if not e.has("pos"):
		return
	var kind := String(e.get("what", "cash"))
	for k in (1 if kind == "crown" else 3):
		fly(e.pos + Vector2(randf_range(-0.25, 0.25), randf_range(-0.15, 0.15)), 1.0 if kind in ["jewels", "crown"] else 0.4, "jewels" if kind == "crown" else kind)
	var h := p.model.hands()
	if h._work_k <= 0.05:
		h.begin("grab", Vector3(e.pos.x, _floor(e.pos) + FLOOR + 0.9, e.pos.y))


## Le sac grossit avec ce qu'il y a dedans : petit, bien rempli, plein à craquer.
func _bag_on_back() -> void:
	var full := float(p.loot_total()) / float(Player.RULES.BAG_CAP)
	var size := 0.0 if full <= 0.0 else (0.78 if full < 0.34 else (0.96 if full < 0.8 else 1.16))
	if size != _bag or p.model.loot_size != size:
		_bag = size
		p.model.set_loot(size)


## Masque : la main monte au visage, il apparaît quand elle le quitte.
func mask() -> void:
	var on := p.mask_on
	if p.vehicle or p.swimming:
		return
	p.model.set_mask(not on)
	g.sound.play("draw_cloth", -14.0, 0.05)
	p.model.hands().begin("mask", Vector3.INF, func() -> void: p.model.set_mask(p.mask_on), 0.85)


# ————————————————————————— Acheter —————————————————————————

func meet(n: Npc) -> void:
	keeper = n
	_bought = false


func bought() -> void:
	_bought = true


## Le menu se ferme : on règle ce qu'on a pris. L'argent est déjà parti ; pousser le stick suffit pour s'en aller.
func settle_up() -> void:
	if not _bought or not is_instance_valid(keeper) or keeper.pos2.distance_to(p.pos2) > 3.6 or p.vehicle:
		_bought = false
		return
	_bought = false
	var over := keeper.pos2.lerp(p.pos2, 0.5)
	var desk := Vector3(over.x, _floor(over) + FLOOR + 1.12, over.y)
	_deal(p.model, keeper, desk, false, Callable())


## Payer au comptoir : lui pose les billets, le marchand les range au tiroir et tend l'achat.
func _deal(buyer: CharacterModel, n: Npc, desk: Vector3, keep: bool, bye: Callable) -> void:
	n.facing = (Vector2(buyer.global_position.x, buyer.global_position.z) - n.pos2).angle()
	var shop := String(n.get_meta("interior", ""))
	var till: Vector3 = g._decor.rooms.till_at(shop)
	_scenes.append({"who": [buyer, n], "deal": true, "t": 0.0, "steps": [
		[0.0, func() -> void: buyer.hands().begin("pay", desk, func() -> void: _at(n.pos2, "draw_cloth", -20.0), 0.8)],
		[0.34, func() -> void: n.model.hands().begin("cash", till, func() -> void:
			g._decor.rooms.ring(shop)
			_at(n.pos2, "till", -15.0), 0.55)],
		[1.0, func() -> void: n.model.hands().begin("hand", Vector3.INF, func() -> void: pass, 1.0)],
		[1.1, func() -> void:
			if keep or not buyer.hands().busy():
				buyer.keep_prop = keep
				buyer.hands().begin("receive", desk, func() -> void:
					if keep:
						buyer.hold_prop("paperbag_0")
					_at(n.pos2, "draw_cloth", -20.0), 0.35)],
		[1.75, func() -> void:
			if bye.is_valid():
				bye.call()]]})


## Dans un instant (un bruit de mécanique, une porte).
func later(seconds: float, what: Callable) -> void:
	_scenes.append({"who": [p.model], "t": 0.0, "steps": [[seconds, what]]})


func _at(where: Vector2, sound: String, db: float) -> void:
	var d := where.distance_to(p.pos2)
	if d < 22.0:
		g.sound.play(sound, db - d * 0.7, 0.06)


func _play(delta: float) -> void:
	for s in _scenes.duplicate():
		if (s.who as Array).any(func(o: Variant) -> bool: return not is_instance_valid(o)):
			_scenes.erase(s)
			continue
		s.t += delta
		while not (s.steps as Array).is_empty() and float(s.steps[0][0]) <= float(s.t):
			(s.steps.pop_front()[1] as Callable).call()
		if (s.steps as Array).is_empty():
			_scenes.erase(s)


func _floor(at: Vector2) -> float:
	var hall: Dictionary = g.world.halls.hall(at)
	if hall.has("it"):
		return g.world.base_at(hall.it.door_outside)
	for it: Dictionary in g.world.interiors:
		if (it.inner as Rect2).grow(0.6).has_point(at):
			return g.world.base_at(it.door_outside)
	return g.world.ground_at(at) - FLOOR


# ————————————————————————— Les autres —————————————————————————

## Après la mise en place des figurines : chacun réagit à ce qui vient de lui arriver.
func crowd(delta: float) -> void:
	for n: Npc in g.npcs.npcs:
		if not n.seen or not n.alive or n.pos2.distance_squared_to(p.pos2) > NEAR * NEAR:
			if _was.has(n.id_number()):
				_was.erase(n.id_number())
			if n.model.tasks and not n.seen:
				# Hors champ, on range tout : personne ne garde un bras en l'air.
				n.model.tasks.haste = 0.0
				n.model.tasks.wind = 0.0
				if n.model.keep_prop and n.state != Npc.State.SHOP:
					n.model.keep_prop = false
					n.model.hold_prop("paperbag_0", false)
			continue
		var key := n.id_number()
		var was: int = _was.get(key, n.state)
		_was[key] = n.state
		if was != n.state:
			_changed(n, was)
		if n.state == Npc.State.FIGHT or n.model.tasks and n.model.tasks.wind > 0.0 or n.model.acts and n.model.acts.brawl and n.model.acts.brawl.load > 0.0:
			_wind_up(n)
		if n.state == Npc.State.SHOP and n.has_meta("shopper"):
			_customer(n)
		_by_the_counter(n, delta)
		_on_the_bench(n, delta)
		if n.model.popped:
			n.model.popped = false
			_at(n.pos2, "umbrella_open", -17.0)
		if n.police:
			_officer(n, delta)
		if n.model.role != "":
			_notice(n, delta)
		if n.has_meta("curious"):
			n.remove_meta("curious")
			n.model.hands().begin("peek")
	for n: Variant in _exits.keys():
		if not is_instance_valid(n):
			_exits.erase(n)


## Où regardent les habitants refaits : celui qui poursuit, se bat, sert ou parle ne quitte pas le héros des yeux ;
## un passant qu'il croise lui jette un regard, puis passe son chemin.
func _notice(n: Npc, delta: float) -> void:
	var S := Npc.State
	var life := n.model.vital()
	var d := n.pos2.distance_to(p.pos2)
	var looks := false
	match n.state:
		S.CHASE, S.FIGHT, S.STARTLED, S.TALK:
			looks = true
		S.FIXED:
			looks = d < 5.0
		S.WALK, S.IDLE, S.SEEK, S.SIT:
			var key := n.id_number()
			if _noticed.has(key):
				_noticed[key] += delta
				looks = _noticed[key] < DATA.NOTICE_FOR
				if _noticed[key] > DATA.NOTICE_EVERY and d > DATA.NOTICE * 1.4:
					_noticed.erase(key)
			elif d < DATA.NOTICE and Vector2.from_angle(n.facing).dot(p.pos2 - n.pos2) > 0.0:
				_noticed[key] = 0.0
	life.look_at = _face_of_hero() if looks and not p.vehicle else Vector3.INF


func _face_of_hero() -> Vector3:
	return p.model.global_position + Vector3.UP * 1.6


func _changed(n: Npc, was: int) -> void:
	var S := Npc.State
	if n.state in [S.FLEE, S.STARTLED] and was != S.KNOCKED and was != S.FIGHT:
		var h := n.model.hands()
		h.begin("startle")
		h.haste = 1.0 if n.state == S.FLEE else 0.0
		n.model.vital().feel("fear")
	elif n.state == S.FLEE:
		n.model.hands().haste = 1.0
	elif was == S.FLEE and n.state in [S.WALK, S.IDLE]:
		var h := n.model.hands()
		h.haste = 0.0
		h.relief = DATA.CALM_DOWN
		h.behind = -signf(angle_difference(n.facing, (n.threat - n.pos2).angle()))
	elif n.model.tasks:
		n.model.tasks.haste = 0.0
	if n.state in [S.KNOCKED, S.FLEE] and n.model.keep_prop:
		# Le sachet tombe.
		n.model.keep_prop = false
		n.model.hold_prop("paperbag_0", false)
		g.effects.dropped(n.model.global_position + Vector3(0, 0.8, 0), Color("#d9b98a"), g._ground_at(n.pos2))


## Le coup s'annonce : même cadence, mêmes dégâts, mais on le voit venir.
func _wind_up(n: Npc) -> void:
	var h := n.model.hands()
	var arm := String(n.get_meta("arm", "fists"))
	var d := n.pos2.distance_to(p.pos2)
	var soon := n.state == Npc.State.FIGHT and not arm in ["pistol", "taser"] and p.vehicle == null and d < DATA.WIND_FROM and n.punch_cooldown < DATA.WIND
	h.wind = 1.0 if soon and arm != "fists" else 0.0
	if arm == "fists" and n.model.role != "":
		# À mains nues : la garde dès qu'il est tout près, puis le prochain coup qu'il arme.
		var fists := n.model.gestures().fists()
		fists.load = 1.0 if soon else 0.0
		if n.state == Npc.State.FIGHT and p.vehicle == null and d < FigureBrawl.DATA.NEAR:
			fists.ready = maxf(fists.ready, 0.3)


## Au comptoir, le client se tient de trois quarts, un pas de côté : on voit sa main, le tiroir et le marchand au lieu
## de sa nuque. À l'écran seulement, sa place dans la file ne change pas. Npc → pas fait (0 à 1), côté.
var _turned := {}


func _by_the_counter(n: Npc, delta: float) -> void:
	var v: Dictionary = n.get_meta("shopper", {})
	var there: bool = n.state == Npc.State.SHOP and v.get("stage", "") == "pay"
	if not there and not _turned.has(n):
		return
	if not _turned.has(n):
		var k = g.npcs.shop_life.shops[v.shop].keeper
		if not is_instance_valid(k):
			return
		var ahead: Vector2 = (k.pos2 - n.pos2).normalized()
		var side := Vector2(ahead.y, -ahead.x)
		if g.world.blocked(n.pos2 + side * DATA.COUNTER_STEP, 0.25):
			side = -side
		_turned[n] = {"k": 0.0, "side": side, "turn": angle_difference(n.facing, (k.pos2 - n.pos2 - side * DATA.COUNTER_STEP * 1.8).angle())}
	var t: Dictionary = _turned[n]
	t.k = move_toward(float(t.k), 1.0 if there else 0.0, delta / 0.35)
	var u := smoothstep(0.0, 1.0, float(t.k))
	n.model.position += Vector3(t.side.x, 0, t.side.y) * DATA.COUNTER_STEP * u
	n.model.rotation.y -= float(t.turn) * u
	var h := n.model.hands()
	h.slant = -float(t.turn) * u
	h.near = (1 if float(t.turn) > 0.0 else -1) if t.k > 0.0 else 0
	if t.k <= 0.0:
		_turned.erase(n)


## S'asseoir sur un banc, s'en relever : deux pas jusqu'au bord, il se tourne, s'assoit. Pour le jeu, il y est déjà.
func _on_the_bench(n: Npc, delta: float) -> void:
	if n.slip_t >= 1.0:
		return
	# De plus loin, il prend le temps de deux vrais pas au lieu de glisser jusqu'au banc.
	var far := maxf(1.0, Vector2(n.slip.x, n.slip.y).length() / DATA.SEAT_STEP)
	n.slip_t = minf(1.0, n.slip_t + delta / ((DATA.SEAT[0] + DATA.SEAT[1] + DATA.SEAT[2]) * far))
	var left := 1.0 - smoothstep(0.0, 0.72, n.slip_t)
	n.model.position += Vector3(n.slip.x, 0, n.slip.y) * left
	n.model.rotation.y -= n.slip.z * (1.0 - smoothstep(0.35, 0.8, n.slip_t))


func _customer(n: Npc) -> void:
	var v: Dictionary = n.get_meta("shopper")
	if v.stage != "pay" or n.has_meta("paid"):
		return
	n.set_meta("paid", true)
	var shop: Dictionary = g.npcs.shop_life.shops[v.shop]
	var k: Npc = shop.keeper
	if not is_instance_valid(k) or k.has_meta("hands_up"):
		return
	var over := n.pos2.lerp(k.pos2, 0.5)
	var desk := Vector3(over.x, _floor(over) + FLOOR + 1.12, over.y)
	_scenes.append({"who": [n, k], "t": 0.0, "steps": [[0.7, func() -> void:
		if n.state == Npc.State.SHOP and not k.has_meta("hands_up"):
			_deal(n.model, k, desk, true, func() -> void: n.model.gestures().bye())]]})


## Un agent : il sort de sa voiture par la portière, parle à la radio quand il voit ou perd le suspect.
func _officer(n: Npc, delta: float) -> void:
	if n.has_meta("out_of"):
		var car: Variant = n.get_meta("out_of")
		n.remove_meta("out_of")
		if is_instance_valid(car):
			var v: Vehicle = car
			n.model.hands().begin("emerge")
			# Il vient de naître : ses pieds sont au sol tout de suite.
			n.model.position.y = n.ground(g.world) + 0.05
			_exits[n] = {"from": v.pos2 + (n.pos2 - v.pos2) * 0.25, "t": 0.0}
			_at(n.pos2, "car_door_open", -9.0)
	if _exits.has(n):
		var x: Dictionary = _exits[n]
		x.t += delta
		var u := clampf(float(x.t) / 0.55, 0.0, 1.0)
		var back: Vector2 = (x.from - n.pos2) * (1.0 - smoothstep(0.15, 1.0, u))
		n.model.position += Vector3(back.x, 0, back.y)
		if u >= 1.0:
			_exits.erase(n)
	if n.has_meta("radio"):
		n.remove_meta("radio")
		var h := n.model.hands()
		if h.what == "" and n.model.swing <= 0.0:
			if _halt_t <= 0.0 and n.pos2.distance_to(p.pos2) < DATA.HALT_NEAR:
				# Le premier qui le voit d'assez près : « Halte ! », le bras tendu et le sifflet. Les autres préviennent.
				_halt_t = DATA.HALT_EVERY
				h.begin("halt")
				_at(n.pos2, "whistle", -9.0)
			else:
				h.begin("radio")
				_at(n.pos2, "radio", -13.0)
