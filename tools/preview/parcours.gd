extends "res://tools/preview/gestes.gd"
## Le parcours témoin (étape 40, morceau 2) : six scènes jouées avec les vrais boutons, les mêmes avant et après.
## Marche aussi sur une version plus ancienne du jeu.
## xvfb-run … -s tools/preview/parcours.gd -- dossier rue|nougat|accroc|casse|fuite|quai [une image sur N] [zoom × celui de la scène] [qualité]

const BANK := "banque_carillon"
var box := 1
## Où se tient la scène, l'heure, et la distance de la caméra (1 : celle du jeu).
const PLACES := {"rue": [Vector2(98.0, 97.0), 11.0, 0.5], "nougat": [Vector2(102.0, 84.0), 11.0, 0.7], "accroc": [Vector2(98.0, 94.0), 11.0, 0.55],
	"casse": [Vector2(239.8, 30.4), 21.0, 0.9], "fuite": [Vector2(239.8, 31.0), 18.6, 0.7], "quai": [Vector2(658.6, 176.7), 21.2, 0.6]}


func _run() -> void:
	seed(40)
	var args := OS.get_cmdline_user_args()
	out = args[0]
	every = int(args[2]) if args.size() > 2 else 1
	DirAccess.make_dir_recursive_absolute(out)
	# Rien à dessiner avant la prise.
	RenderingServer.render_loop_enabled = false
	load("res://scripts/game/game.gd").skip_creator = true
	Settings.boot = "play"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 12:
		await process_frame
	p = g.player
	g.saves = SaveManager.new("user://parcours_%s.json" % args[1])
	g._debug_command(["weather clear"])
	g._on_quality(int(args[4]) if args.size() > 4 else 2)
	var place: Array = PLACES[args[1]]
	g._debug_command(["time %f" % place[1]])
	put(place[0], PI / 2.0)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	for i in 110:
		await process_frame
	g.traffic.near_count = 0
	for v: Vehicle in g.vehicles.duplicate():
		if not v is Boat and v.kind != "parked" and v.kind != "port" and v.pos2.distance_to(p.pos2) < 45.0:
			g.traffic.release(v)
			g._remove_vehicle(v)
	for q: Npc in g.npcs.npcs:
		if q.state in [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT] and q.pos2.distance_to(p.pos2) < 60.0:
			q.pos2 += Vector2(0, -70)
			q.state = Npc.State.WALK
	# De plus près que le jeu, sous le même angle, pour bien voir les gestes.
	Settings.cam_zoom = float(place[2]) * (float(args[3]) if args.size() > 3 else 1.0)
	g.hud.visible = false
	put(place[0], PI / 2.0)
	match args[1]:
		"rue": await _street()
		"nougat": await _shop()
		"accroc": await _brawl()
		"casse": await _heist()
		"fuite": await _escape()
		"quai": await _dock()
	print("fini ", n)
	quit()


## Le vrai stick (la course et les arrêts nets le lisent).
func push(x: float, y: float) -> void:
	for a: Array in [["move_right", x], ["move_left", -x], ["move_down", y], ["move_up", -y]]:
		if a[1] > 0.01:
			Input.action_press(a[0], minf(1.0, a[1]))
		else:
			Input.action_release(a[0])


var only: Array[Dictionary] = []

## DRY=1 (sans écran) : la scène se joue sans image et dit où en est chacun, pour la mettre au point en une minute.
var dry := OS.get_environment("DRY") != ""


func shoot(frames: int) -> void:
	if not dry:
		await super(frames)
		return
	for i in frames:
		_hold_traffic()
		await process_frame
		if n % every == 0:
			var q: Npc = null
			for o: Npc in g.npcs.npcs:
				if o.get_meta("gang", "") == "melon" and o.pos2.distance_to(p.pos2) < 12.0:
					q = o
			print("%3d  héros %s %.1f swing %.2f roule %.2f œuvre %s geste %s | %s" % [n / every, p.pos2, p.facing, p.model.swing, p.roll_time if "roll_time" in p else 0.0,
				p.model.hands().work, p.model.hands().what, ("voiture " + str(p.vehicle != null) + " étoiles " + str(g.police.stars)) if q == null else "melon %s état %d vie %d attente %.2f à terre %.2f" % [q.pos2 - p.pos2, q.state, q.health, q.punch_cooldown, q.stun_time if "stun_time" in q else -1.0]])
		n += 1


## Un point de la rue à cette distance du joueur, à l'ouest, et le cap pour venir vers lui.
func _on_road(d: float) -> Array:
	var roads: Object = g.police.roads
	var best := [p.pos2 + Vector2(-d, 0), 0.0]
	var gap := INF
	for e: Array in roads.edges:
		var a: Vector2 = roads.nodes[e[0]].pos
		var b: Vector2 = roads.nodes[e[1]].pos
		for i in 21:
			var q := a.lerp(b, i / 20.0)
			var off := absf(q.distance_to(p.pos2) - d)
			if q.x < p.pos2.x - d * 0.6 and off < gap and not g.world.blocked(q, 1.3):
				gap = off
				best = [q, (p.pos2 - q).angle()]
	return best


## Les douaniers restent à l'autre bout du port pendant la prise.
func _hold_traffic() -> void:
	super()
	# La fuite : une seule patrouille à l'image, celle de la scène.
	if only.size() > 0:
		for u: Dictionary in g.police.units.duplicate():
			if not only.has(u):
				for o: Npc in u.crew:
					if is_instance_valid(o):
						o.pos2 += Vector2(0, 160)
				g.police.units.erase(u)
				g._remove_vehicle(u.v)
	if p.pos2.x > 520.0:
		_send_away_customs()


func _send_away_customs() -> void:
	for q: Dictionary in g.harbor_side.smuggling.guards:
		if is_instance_valid(q.n):
			(q.n as Npc).pos2 = Vector2(553.0, 246.0)


func _settle(frames := 40) -> void:
	RenderingServer.render_loop_enabled = false
	for i in frames:
		if p.pos2.x > 520.0:
			_send_away_customs()
		await process_frame
	n = 0


func go(to: Vector2, limit := 90, near := 0.35) -> void:
	for i in limit:
		var d := to - p.pos2
		if d.length() < near:
			break
		push(d.normalized().x, d.normalized().y)
		await shoot(1)


## Le figurant prend l'allure d'un des passants refaits (rien à faire sur une version plus ancienne).
func dress(q: Npc, i: int) -> void:
	var walkers: Array = (Npc.LOOKS as GDScript).get_script_constant_map().get("WALKERS", [])
	if walkers.is_empty():
		return
	q.remove_child(q.model)
	q.model.queue_free()
	q.model = CharacterModel.new(walkers[i % walkers.size()])
	q.add_child(q.model)


func who(id: String) -> Npc:
	for k: Npc in g.npcs.npcs:
		if k.get_meta("interior", "") == id:
			return k
	return null


## 1. Il attend, un passant le croise et le regarde ; il marche, court, s'arrête net, saute un muret.
func _street() -> void:
	var at := p.pos2
	var lady := walker(4, at + Vector2(6.5, -1.6), PI)
	var other := walker(16, at + Vector2(-9.0, -4.0), 0.0)
	dress(lady, 0)
	dress(other, 2)
	await _settle()
	if p.model.has_method("vital"):
		p.model.vital().begin("scarf")
	# Elle traverse le cadre en marchant pour de bon.
	lady.state = Npc.State.WALK
	lady.target = ""
	other.state = Npc.State.WALK
	other.target = ""
	for i in 95:
		for q: Npc in [lady, other]:
			var way := -1.0 if q == lady else 1.0
			q.state = Npc.State.IDLE
			q.timer = 9.0
			q.vel2 = Vector2(way * 1.45, 0)
			q.pos2.x += q.vel2.x / 30.0
			q.facing = PI if q == lady else 0.0
		await shoot(1)
	push(0.95, 0.3)
	await shoot(30)
	push(0.6, 0.8)
	await shoot(7)
	push(-1.0, 0.0)
	await press("sprint", 3)
	await shoot(26)
	push(0, 0)
	await shoot(38)
	# Par-dessus le parterre de la place, face à nous.
	await go(Vector2(97.3, 102.8), 60)
	await go(Vector2(95.1, 105.9), 60, 0.3)
	push(0.0, 1.0)
	await until(func() -> bool: return p.pos2.y > 107.1, 30)
	await press("jump", 5)
	await until(func() -> bool: return p.pos2.y > 114.4, 40)
	push(0, 0)
	await shoot(26)


## 2. Chez Nougat : pousser la porte, un client paie et repart avec son sachet ; puis un achat à l'Armurerie Poivre.
func _shop() -> void:
	var keeper := who("nougat")
	var life: ShopLife = g.npcs.shop_life
	var shop: Dictionary = life.shops.filter(func(s: Dictionary) -> bool: return s.it.def.id == "nougat")[0]
	for q: Npc in shop.queue.duplicate():
		life._dismiss(shop, q)
	shop.active = true
	shop.wait = 60.0
	life._add(shop, float(shop.length) - 1.6)
	dress(shop.queue[0], 1)
	var gap: Vector2 = shop.it.door_outside
	put(gap + Vector2(0.0, 1.9), -PI / 2.0)
	await _settle(4)
	push(0.0, -1.0)
	await until(func() -> bool: return p.pos2.y < gap.y - 2.4, 50)
	await go(keeper.pos2 + Vector2(2.7, 2.2), 40)
	push(-0.6, -0.4)
	await shoot(2)
	push(0, 0)
	await shoot(88)
	await go(keeper.pos2 + Vector2(1.7, 1.9), 40)
	push(0, 0)
	await shoot(4)
	await press("action")
	await shoot(46)
	g._debug_command(["closemenu"])
	await go(gap + Vector2(0.0, -1.0), 60)
	push(0.0, 1.0)
	await until(func() -> bool: return p.pos2.y > gap.y + 1.4, 45)
	push(0, 0)
	await shoot(6)
	# L'achat, dans une boutique où l'on vend quelque chose au joueur.
	var poivre := who("poivre")
	p.money = 900
	put(poivre.pos2 + Vector2(1.5, 2.0), -2.2)
	g.camera.snap(p.pos2)
	g._decor.build_around(p.pos2)
	var was := n
	await _settle(30)
	n = was + (every - was % every) % every
	await shoot(10)
	g._open_shop(poivre)
	g.shop.visible = false
	g._buy("wrench", false)
	g._close_shop()
	await shoot(78)
	push(0.5, 0.86)
	await shoot(20)
	push(0, 0)
	await shoot(6)


## 3. Un Chapeau-Melon arme son coup ; roulade, trois coups, il tombe ; la foule sursaute, fuit, se calme.
func _brawl() -> void:
	var melon: Npc = g.npcs.npcs.filter(func(q: Npc) -> bool: return q.get_meta("gang", "") == "melon")[0]
	melon.pos2 = p.pos2 + Vector2(3.6, 0.2)
	melon.glide.snap(melon.pos2, PI)
	melon.set_meta("turf", Rect2(p.pos2 - Vector2(60, 60), Vector2(120, 120)))
	melon.set_meta("arm", "fists")
	melon.health = 120.0
	melon.state = Npc.State.IDLE
	melon.timer = 9.0
	var crowd: Array[Npc] = []
	for i in 4:
		var q := walker([0, 5, 9, 12][i], p.pos2 + [Vector2(-2.6, -4.2), Vector2(3.4, -4.6), Vector2(-5.6, -1.4), Vector2(6.4, -2.6)][i], [1.0, 2.0, 0.3, 2.8][i])
		q.brave = false
		dress(q, i)
		crowd.append(q)
	p.facing = 0.0
	await _settle()
	await shoot(20)
	melon.provoked = true
	melon.brave = true
	melon.state = Npc.State.FIGHT
	melon.timer = 30.0
	melon.punch_cooldown = 0.55
	await until(func() -> bool: return melon.pos2.distance_to(p.pos2) < 1.5, 40)
	await until(func() -> bool: return melon.punch_cooldown < 0.1, 40)
	push(-0.95, 0.3)
	await press("roll", 2)
	await shoot(16)
	# Il se retourne vers lui, de profil devant la caméra.
	melon.punch_cooldown = 1.6
	push(0.32, 0.02)
	await shoot(5)
	push(0, 0)
	await until(func() -> bool: return melon.pos2.distance_to(p.pos2) < 1.25, 40)
	melon.punch_cooldown = 2.5
	for i in 3:
		var way := (melon.pos2 - p.pos2).normalized() * 0.3
		push(way.x, way.y)
		await press("attack", 2)
		push(0, 0)
		await shoot(12)
	await shoot(52)
	# Relevé, il a compris : il s'en va.
	melon.provoked = false
	melon.state = Npc.State.FLEE
	melon.timer = 5.0
	melon.threat = p.pos2
	await shoot(60)


## 4. La nuit : masque, pied-de-biche, coffre qui s'ouvre, billets jusqu'au sac ; dehors, un agent appelle.
func _heist() -> void:
	g._debug_command(["tools"])
	g._debug_command(["maskon"])
	p.set_mask(false)
	p.tools.erase("picks")
	var site: Dictionary = g.heists.sites[BANK]
	site.power_off = 140.0
	for q: Npc in site.guards:
		if is_instance_valid(q):
			q.pos2 += Vector2(0, -90)
			q.set_meta("night", false)
			q.state = Npc.State.KNOCKED
			q.timer = 900.0
	var gate: Rect2 = g.heists.door_rect(site, "gate")
	put(gate.get_center() + Vector2(-1.9, 2.9), PI / 2.0)
	await _settle()
	await shoot(8)
	await press("mask")
	await shoot(22)
	await go(gate.get_center() + Vector2(0.0, 1.45), 40, 0.25)
	push(0, 0)
	await shoot(3)
	await press("action")
	await shoot(24)
	# (Le temps de forcer, raccourci pour le film.)
	if g.heists.work.has("t"):
		g.heists.work.t = float(g.heists.work.total) - 1.0
	await until(func() -> bool: return g.heists.door_open(site, "gate"), 60)
	await shoot(8)
	push(0.0, -1.0)
	await shoot(26)
	push(0, 0)
	# Devant le coffre : la perceuse finit son travail.
	g.heists._set_door(site, "staff_door", true)
	site.safe_left = ["drill"]
	site.drill = {"t": 27.6, "total": 30.0, "jams": [], "jammed": false}
	g.heists.version += 1
	g._debug_command(["tpsite %s vault" % BANK])
	put(p.pos2 + Vector2(0.5, 0.25), -PI / 2.0)
	var was := n
	await _settle(12)
	site.drill.t = 28.6
	n = was + (every - was % every) % every
	await press("action")
	Input.action_press("action")
	await until(func() -> bool: return g.heists.door_open(site, "vault_door"), 60)
	Input.action_release("action")
	await shoot(58)
	var pile: Dictionary = site.loot[2]
	await go(g.heists.door_rect(site, "vault_door").get_center() + Vector2(-0.2, 0.4), 40, 0.3)
	await go(pile.pos + Vector2(-0.95, -0.2), 60, 0.3)
	push(0, 0)
	await shoot(3)
	await press("action")
	await shoot(48)
	await go(g.heists.door_rect(site, "vault_door").get_center() + Vector2(0, 1.4), 50)
	push(0, 0)
	await shoot(6)


## 5. Un agent le voit et appelle ; il court à sa voiture, démarre, dérape ; une patrouille arrive, un agent en sort.
func _escape() -> void:
	p.add_loot("cash", 6000)
	g._debug_command(["maskon"])
	var road := p.pos2 + Vector2(0.0, 6.0)
	put(road + Vector2(-1.5, -2.2), 0.2)
	var v := car("berline", "#3f7f8c", road + Vector2(4.6, 0.0), 0.0)
	var cop: Npc = g.npcs.add_officer(p.pos2 + Vector2(-5.4, 1.0), 999, true)
	cop.glide.snap(cop.pos2, 0.0)
	for i in 24:
		cop.pos2 = p.pos2 + Vector2(-5.4, 1.0)
		cop.facing = 0.0
		cop.state = Npc.State.IDLE
		cop.punch_cooldown = 6.0
		g.police.points = 0.0
		await process_frame
	n = 0
	await shoot(6)
	g.police.points = 40.0
	cop.punch_cooldown = 6.0
	await shoot(20)
	push(0.6, 0.6)
	await press("sprint", 2)
	await go(v.pos2 + Vector2(0.2, -1.7), 60, 0.4)
	push(0, 0)
	await press("action")
	await until(func() -> bool: return p.vehicle == v and not p.get("acting"), 60)
	push(1.0, 0.0)
	await shoot(40)
	# L'agent à pied est hors de l'image depuis longtemps.
	cop.pos2 += Vector2(-70.0, 0.0)
	push(-0.4, 0.9)
	Input.action_press("handbrake")
	await shoot(26)
	Input.action_release("handbrake")
	push(-1.0, 0.0)
	await shoot(20)
	push(0, 0)
	Input.action_press("handbrake")
	await shoot(16)
	# La patrouille arrive pour de bon et s'arrête ; deux agents descendent ; il repart sous leur nez.
	var from := _on_road(18.0)
	var u := car("police", "#ffffff", from[0], rad_to_deg(from[1]), "police")
	u.police = true
	u.siren = true
	u.driver = Npc.LOOKS.officer(12, NpcManager.POLICE_LOOK)
	var unit := {"v": u, "state": "drive", "aboard": 2, "crew": [], "route": [], "repath": 0.0, "stuck": 0.0, "reverse": 0.0}
	g.police.units.append(unit)
	only.append(unit)
	g.police.points = 60.0
	if dry:
		print("   départ ", u.pos2 - p.pos2, " ", u.heading)
	await until(func() -> bool: return not (unit.crew as Array).is_empty(), 120)
	if dry:
		print("   patrouille ", u.pos2 - p.pos2, " ", unit.state, " ", unit.crew.size())
	await shoot(26)
	Input.action_release("handbrake")
	push(0.9, 0.1)
	await shoot(44)
	Input.action_release("handbrake")


## 6. Le port, la nuit : le conteneur forcé s'ouvre, une caisse, le coffre, la barrière qui se lève.
func _dock() -> void:
	g._debug_command(["tools"])
	var s: Smuggling = g.harbor_side.smuggling
	for b: Dictionary in s.boxes:
		b.state = ""
	var b: Dictionary = s.boxes[box]
	b.state = "shut"
	b.good = "cigarettes"
	var v := car("berline", "#e8b53a", b.pos + (b.dir as Vector2) * 4.4 + Vector2(-0.6, 3.6), PI)
	put(b.pos + b.dir * 0.35 + Vector2(0, 0.2), (-(b.dir as Vector2)).angle())
	await _settle(30)
	await shoot(6)
	await press("action")
	await shoot(24)
	if not s.work.is_empty():
		s.work.t = float(s.work.total) - 0.9
	await until(func() -> bool: return b.state == "open", 60)
	await shoot(56)
	await press("action")
	await shoot(22)
	var tail := v.pos2 - v.forward * (float(v.spec.length) / 2.0 + 0.75)
	await go(tail, 70, 0.3)
	push(v.forward.x * 0.5, v.forward.y * 0.5)
	await shoot(2)
	push(0, 0)
	await press("action")
	await shoot(46)
	# La sortie.
	g._remove_vehicle(v)
	v = car("berline", "#e8b53a", Vector2(650.0, 177.0), -90.0)
	put(Vector2(650.0, 175.0), -PI / 2.0)
	g._enter(v)
	g.camera.snap(p.pos2)
	var was := n
	await _settle(20)
	n = was + (every - was % every) % every
	push(0.0, -0.8)
	await until(func() -> bool: return p.pos2.y < 152.0, 110)
	await shoot(30)
