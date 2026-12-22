extends Node3D
## Chef d'orchestre : relie la carte, les entités, l'affichage, l'interface et la sauvegarde.

## La ville entière, assemblée à partir des quartiers (data/city.gd).
const CITY := preload("res://data/city.gd")
var ZONE: Dictionary = CITY.MAP
const RULES := preload("res://data/rules.gd")
const WEAPONS := preload("res://data/weapons.gd").WEAPONS
const TILT_SHIFT := preload("res://scripts/render/tilt_shift.gdshader")
const CURB := WorldBuilder.CURB
const ENTER_RANGE := 2.6
## On peut sortir un conducteur de sa voiture si elle roule moins vite que ça (m/s).
const JACK_SPEED := 4.0
## Voitures abandonnées gardées au plus (les plus lointaines disparaissent hors de la vue).
const MAX_EXTRA := 4

var world: ZoneWorld
var player: Player
var vehicles: Array[Vehicle] = []
var rentals: Rentals
var npcs: NpcManager
var traffic: Traffic
var police: Police
var combat: Combat
var effects: Effects
## Objets physiques : débris de voitures, objets de rue renversés.
var props: PhysicsProps
var street: StreetProps
var _street_view: StreetPropsView
## Le port de commerce : grues, palettes, chariots, dockers (étape 21).
var port: PortLife
var _port_view: PortView
## Le port côté joueur (étape 22) : grues, navires, bateaux, contrebande.
var harbor_side: PortGame
## La campagne : ferme, truffes, bêtes (étape 23).
var farm_side: FarmGame
var _country_view: CountryView
var _smuggling_view: SmugglingView
var birds: Birds
var _birds_view: BirdsView
var _skids: SkidMarks
## Essais : accélérateur tenu (commande « gas 1 »).
var _debug_gas := 0.0
## Secousse de la caméra (explosions), qui retombe toute seule.
var _shake := 0.0
var _fire_told: Vehicle = null
var shop: ShopMenu
var clothes: ClothesMenu
## Essais et photos : pas d'écran de création au début d'une partie neuve.
static var skip_creator := false
## La consigne du commissariat : armes confisquées rachetables {weapons, ammo, time}, {} si vide.
var impound := {}
## Tenue changée pendant cette visite au magasin (pour semer la police en sortant).
var _new_outfit := false
var camera: CameraRig
var hud: Hud
var touch: TouchControls
var menu: PauseMenu
var saves := SaveManager.new()
var robbery := Robbery.new()
## Casses : bijouteries et banques (étape 17).
var heists: Heists
## Le studio du joueur (étape 19).
var home: Home
## La ligne de bus (étape 22).
var line: BusLine
var _for_sale: Label3D
var _heist_view: HeistView
var _shop_doors: ShopDoors
var chop := ChopShop.new(ZONE)
var jobs := Jobs.new(ZONE)
## Repères 3D : « ! » au-dessus des contacts qui ont du boulot, flèche sur le but du boulot.
var _job_marks := {}
var _job_arrow: MeshInstance3D
var _minimap: Minimap
var parked: ParkedCars
var clock := DayClock.new()
var _sky: SkyLight
## Météo (étape 18) : logique et affichage de la pluie.
var weather := Weather.new()
var _weather_view: WeatherView
const CLOTHES := preload("res://data/clothes.gd")
var _env: Environment
## Pour ne recalculer foule, circulation et horaires qu'au changement (jour ↔ nuit).
var _night_was := -1
var _district := ""
var _places := Minimap.places_of(ZONE)
var _in_garage := false
var sound := Sound.new()
## Sons de la ville (moteurs, pas, ambiances, pluie) : étape 18.
var city_audio: CityAudio

var _decor: WorldBuilder
var _sun: DirectionalLight3D
var _tilt: ColorRect
var _interior = null
var _horn_bubble := 0.0
var _save_timer := 0.0
var _time := 0.0
var _quality_auto := true
var _quality := 2
var _perf := {"warm": 2.0, "t": 0.0, "frames": 0}
## Compteur de tours (ce qui n'a pas besoin d'être recalculé à chaque tour).
var _tick := 0
var _upkeep := 0.0
var _wreck_told: Vehicle = null
var _debug_cb: JavaScriptObject
## Arrestation en cours (secondes écoulées), -1 sinon.
var _busted := -1.0


func _ready() -> void:
	_warm_models()
	Controls.setup()
	world = ZoneWorld.new(ZONE)
	_scale_ui()
	get_tree().root.size_changed.connect(_scale_ui)

	_setup_environment()
	_decor = WorldBuilder.new(world)
	add_child(_decor.build())
	world.build_physics(self)
	_sky = SkyLight.new(_env, _sun)
	_sky.glow_materials = _decor.glow_materials
	_sky.remember_base()
	_weather_view = WeatherView.new()
	add_child(_weather_view)

	player = Player.new()
	add_child(player)
	for def in ZONE.vehicles:
		_add_vehicle(def)
	npcs = NpcManager.new(world)
	add_child(npcs)
	rentals = Rentals.new(ZONE.get("rentals", []), _add_vehicle)
	parked = ParkedCars.new(ZONE.get("parking", []), _add_vehicle, _remove_vehicle)
	traffic = Traffic.new(world, _add_vehicle)
	add_child(traffic)
	traffic.remove_vehicle = _remove_vehicle
	line = BusLine.new(world, traffic, npcs)
	add_child(BusStopsView.new(world))
	police = Police.new(world, npcs, _add_vehicle, _remove_vehicle)
	add_child(police)
	heists = Heists.new(world, npcs)
	heists.is_open = clock.is_open
	home = Home.new(world)
	combat = Combat.new(world)
	effects = Effects.new()
	add_child(effects)
	_skids = SkidMarks.new(world)
	add_child(_skids)
	props = PhysicsProps.new(world)
	add_child(props)
	VehicleModel.debris_sink = props.add_debris
	street = StreetProps.new(world, props)
	add_child(street)
	street.use_engine_shapes(world.prop_shapes)
	street.on_knock = func(it: Dictionary, up: bool) -> void:
		if it.kind == "chair":
			if up:
				npcs.seat_restored(it.pos)
			else:
				npcs.seat_lost(it.pos)
	port = PortLife.new(world, npcs, _add_vehicle, _remove_vehicle)
	add_child(port)
	jobs.port = port
	_port_view = PortView.new(port, _decor.decor_material())
	add_child(_port_view)
	VehicleModel.boat_material = _decor.decor_material()
	harbor_side = PortGame.new(self)
	_smuggling_view = SmugglingView.new(harbor_side.smuggling, world, _decor.decor_material())
	add_child(_smuggling_view)
	farm_side = FarmGame.new(self)
	_country_view = CountryView.new(farm_side, world, _decor.decor_material(), props)
	add_child(_country_view)
	_port_view.on_break = _container_crash
	_port_view.on_splash = func(at: Vector2) -> void:
		city_audio.play_at("splash", at, 0.0, player.pos2, 120.0)
		effects.splash(at)
	birds = Birds.new(world)
	_birds_view = BirdsView.new(birds, world, _decor.decor_material())
	add_child(_birds_view)
	_street_view = StreetPropsView.new(street, world, _decor.decor_material())
	add_child(_street_view)
	_heist_view = HeistView.new(heists, _decor.decor_material())
	add_child(_heist_view)
	_shop_doors = ShopDoors.new(world, heists.order)
	add_child(_shop_doors)
	street.on_bend = func(it: Dictionary) -> void:
		if it.kind == "traffic_light":
			_decor.tilt_signal(it.prop, it.tilt)
	camera = CameraRig.new()
	add_child(camera)
	add_child(sound)
	city_audio = CityAudio.new(world)
	add_child(city_audio)

	# Effet maquette (couche sous l'interface)
	var post := CanvasLayer.new()
	post.layer = 0
	add_child(post)
	_tilt = ColorRect.new()
	_tilt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tilt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = TILT_SHIFT
	_tilt.material = m
	post.add_child(_tilt)

	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	touch = TouchControls.new()
	hud.add_child(touch)
	_minimap = Minimap.new(ZONE)
	hud.add_minimap(_minimap)
	menu = PauseMenu.new()
	add_child(menu)
	menu.resumed.connect(_close_menu)
	menu.open_requested.connect(_open_menu)
	menu.restart_confirmed.connect(_restart)
	menu.quality_chosen.connect(_on_quality)
	menu.outfit_requested.connect(func():
		_close_menu()
		_open_wardrobe("Ta tenue"))
	menu.face_requested.connect(func():
		_close_menu()
		_open_face(false))
	shop = ShopMenu.new()
	add_child(shop)
	shop.closed.connect(_close_shop)
	shop.buy.connect(_buy)
	shop.reclaim.connect(_reclaim)
	shop.sell_loot.connect(_sell_loot)
	shop.buy_tool.connect(_buy_tool)
	shop.stash.connect(_stash)
	shop.sell_crates.connect(_sell_crates)
	shop.sell_truffles.connect(func():
		farm_side.sell(FarmGame.DATA.TRUFFLES.fence)
		shop.truffles = {}
		shop.refresh(player))
	shop.ride.connect(_ride_to)
	clothes = ClothesMenu.new()
	add_child(clothes)
	clothes.preview.connect(func(l: Dictionary):
		player.set_look(l)
		# Dans la cabine, on voit le masque sur le visage.
		player.model.set_mask(l.has("mask") and not clothes.face_mode))
	clothes.bought.connect(_bought_clothes)
	clothes.closed.connect(_close_clothes)
	hud.menu_button.pressed.connect(func(): _close_menu() if menu.is_open else _open_menu())

	var restored := saves.load_game()
	_reset_positions()
	# Les parties d'avant les Quais portent l'id du Vieux-Carillon : même carte, mêmes coordonnées.
	if not restored.is_empty() and restored.zone in [ZONE.id, "carillon"]:
		_apply_save(restored)
	_sync_home()
	port.harbor.jump(clock.hour)
	harbor_side.loaded()
	# Le décor détaillé autour du joueur, tout de suite ; le reste se construit en jouant.
	_decor.build_around(player.pos2)
	npcs.gather(player.pos2)
	traffic.reserve_ids(vehicles.map(func(v): return v.id))
	_set_district_life()
	line.settle(player.pos2)
	traffic.fill(vehicles, player.pos2, true)
	rentals.refill(vehicles, player.pos2, true)
	parked.update(0.0, player.pos2, vehicles, true)
	camera.snap(player.pos2)
	camera.current = true
	if restored.is_empty() and not skip_creator and DisplayServer.get_name() != "headless":
		# Un instant de jeu d'abord : la caméra et la ville sont en place derrière l'écran de création.
		get_tree().create_timer(0.6).timeout.connect(_open_face.bind(true))
	hud.toast("Partie reprise" if not restored.is_empty() else "%s · %s" % [ZONE.name, CITY.district_at(ZONE, player.pos2)], 3.0)
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		_set_quality(1)
		Controls.last_device = "touch"
	# Essais navigateur : ?q=0, ?q=1 ou ?q=2 fixe la qualité (désactive l'auto).
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(location.search).get('q')")
		if q is String and q.is_valid_int():
			_quality_auto = false
			_set_quality(clampi(int(q), 0, 2))
		# Essais automatiques : ?debug expose window.pmDebug("tp x y" | "act" | "state" | "restart").
		if JavaScriptBridge.eval("new URLSearchParams(location.search).has('debug')"):
			_debug_cb = JavaScriptBridge.create_callback(_debug_command)
			JavaScriptBridge.get_interface("window").pmDebug = _debug_cb


## Prépare d'avance les formes des véhicules et des passants (et leurs versions allégées) : pas d'à-coup
## quand ils apparaissent dans la rue.
func _warm_models() -> void:
	for style: String in VehicleModel.VEHICLES.STYLES:
		VehicleModel.new(Color.WHITE, style).free()
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 30:
		CharacterModel.new(Npc.random_look(r)).free()


func _add_vehicle(def: Dictionary) -> Vehicle:
	var v := Vehicle.new(def)
	vehicles.append(v)
	add_child(v)
	return v


func _remove_vehicle(v: Vehicle) -> void:
	vehicles.erase(v)
	v.queue_free()


## Commandes d'essai (navigateur, ?debug). L'état est écrit dans window.pmState (JSON).
func _debug_command(args: Array) -> void:
	var parts := str(args[0]).split(" ", false)
	match parts[0]:
		"tp":
			if player.vehicle:
				_exit_vehicle()
			player.pos2 = Vector2(float(parts[1]), float(parts[2]))
			_decor.build_around(player.pos2)
		"act":
			_do_action()
		"carto":
			if player.vehicle:
				player.vehicle.place(Vector2(float(parts[1]), float(parts[2])), 0.0)
		"face":
			player.facing = deg_to_rad(float(parts[1]))
		"hurt":
			player.hurt(float(parts[1]))
		"give":
			player.give_weapon(parts[1], 24)
			player.weapon = parts[1]
		"crime":
			police.crime(parts[1], player.pos2)
		"wanted":
			police.points = 0.0 if int(parts[1]) <= 0 else float(RULES.WANTED_STEPS[int(parts[1]) - 1])
			police.last_known = player.pos2
			police.unseen_time = 0.0
		"jobwait":
			jobs.waits.clear()
		"time":
			clock.hour = fposmod(float(parts[1]), 24.0)
		"zoom":
			camera.zoom = float(parts[1])
		"weather":
			weather.force(parts[1] if parts.size() > 1 else "rain", true)
		"yaw":
			camera.turn_by(deg_to_rad(float(parts[1])) - camera.yaw)
		# Étape 19 : « home » devant la porte du studio ; « home buy » l'offre ; « home in|bed|safe|wardrobe|bay ».
		"home":
			var where: String = parts[1] if parts.size() > 1 else ""
			if where == "buy":
				home.owned = true
				_sync_home()
				return
			var p2: Vector2 = home.it.door_outside + ShopLife.outward(home.def) * 1.2
			match where:
				"in":
					p2 = (home.it.inner as Rect2).get_center()
				"bed", "safe", "wardrobe":
					var f: Vector2 = home.spot(where)
					p2 = f + ((home.it.inner as Rect2).get_center() - f).normalized() * 1.0
				"bay":
					p2 = home.bay().get_center()
			if player.vehicle and where == "bay":
				player.vehicle.place(p2, ShopLife.outward(home.def).angle() + PI)
			elif player.vehicle == null:
				player.pos2 = p2
		"gas":
			_debug_gas = float(parts[1])
		"spawnhere":
			# « spawnhere berline 6 » : pose un véhicule à 6 m devant le joueur (essais).
			var at := player.pos2 - Vector2.from_angle(player.facing) * float(parts[2])
			var nv := _add_vehicle({"id": "d%d" % vehicles.size(), "kind": "extra", "style": parts[1], "color": "#3f6fb0",
				"x": at.x, "y": at.y, "heading": rad_to_deg(player.facing)})
			if parts.size() > 3 and parts[3] == "in":
				_enter(nv, false)
		"spawn":
			# « spawn berline 40 24 » : pose un véhicule (essais).
			_add_vehicle({"id": "d%d" % vehicles.size(), "kind": "extra", "style": parts[1], "color": "#ffb38a",
				"x": float(parts[2]), "y": float(parts[3]), "heading": 0.0})
		"bump", "shoot", "ignite":
			# « bump front 9 » / « shoot 1.2 -0.9 » / « ignite » : abîme la voiture la plus proche (essais).
			var near: Vehicle = null
			for v in vehicles:
				if near == null or v.pos2.distance_to(player.pos2) < near.pos2.distance_to(player.pos2):
					near = v
			if near:
				if parts[0] == "ignite":
					near.health = 0.0
					near._check_fire()
				elif parts[0] == "shoot":
					near.shot(10.0, near.pos2 + Vector2(float(parts[1]), float(parts[2])).rotated(near.heading), true)
				else:
					var off := {"front": Vector2(3, 0), "rear": Vector2(-3, 0), "left": Vector2(0, -2), "right": Vector2(0, 2)}
					near.damage(float(parts[2]), near.pos2 + (off.get(parts[1], Vector2(3, 0)) as Vector2).rotated(near.heading))
		"tpprop":
			# « tpprop cafe_table » : va près du plus proche objet de ce type (essais).
			var best := Vector2.INF
			for pr: Dictionary in world.zone.props:
				var q := Vector2(pr.x, pr.y)
				if pr.type == parts[1] and q.distance_to(player.pos2) < best.distance_to(player.pos2):
					best = q
			if best != Vector2.INF:
				if player.vehicle:
					_exit_vehicle()
				# Côté rue : le point libre le plus loin des maisons.
				var spot := best + Vector2(0, 3)
				for k in 8:
					var q := best + Vector2.from_angle(k * TAU / 8.0) * 3.0
					if not world.blocked(q, 0.4) and not world.blocked(best + Vector2.from_angle(k * TAU / 8.0) * 8.0, 0.4):
						spot = q
						break
				player.pos2 = spot
				player.facing = (best - spot).angle()
				_decor.build_around(player.pos2)
		"bus":
			# « bus stop corso [0|1] » : à cet arrêt ; « bus come » : le prochain bus arrive ; « bus in » : monter ;
			# « bus go 3 » : trajet rapide vers le 3e arrêt.
			match parts[1]:
				"stop":
					if player.vehicle:
						_exit_vehicle()
					for st: Dictionary in line.stops[int(parts[3]) if parts.size() > 3 else 0]:
						if st.id == parts[2]:
							player.pos2 = BusLine.door_point(st, 0.8, 1.3)
							player.facing = (-(st.right as Vector2)).angle()
							camera.snap(player.pos2)
							_decor.build_around(player.pos2)
							npcs.gather(player.pos2)
							line.settle(player.pos2)
				"come":
					_skip(line.wait_at(line.stop_at(player.pos2), player.pos2))
				"in":
					if not line.boardable(player.pos2).is_empty():
						_board_bus(line.boardable(player.pos2))
				"go":
					var plan := line.ahead_of(line.player_bus())
					_ride_to(int(plan[int(parts[2]) - 1].index))
		"door":
			for v in vehicles:
				if v.pos2.distance_to(player.pos2) < 8.0:
					v.open_door(int(parts[1]))
		"wear":
			# « wear top 2 3 » : enfile un vêtement (essais).
			player.set_look(preload("res://data/clothes.gd").apply(player.look, parts[1], int(parts[2]), int(parts[3])))
		# « salon » : devant le coiffeur ; « salon menu » ; « tenue » ; « visage [neuf] » (essais).
		"salon":
			for n in npcs.npcs:
				if String(n.get_meta("shop", "")) == "salon":
					player.pos2 = n.pos2 + Vector2(0, 1.7)
					if parts.size() > 1:
						_open_shop(n)
		"tenue":
			_open_wardrobe("Ta tenue")
		"visage":
			_open_face(parts.size() > 1)
		"cclose":
			clothes.closed.emit()
		"cstep":
			if parts[2] == "c":
				clothes._tint(parts[1])
			else:
				clothes._step(parts[1], int(parts[2]))
		# Étape 17 : « tools » (tous les outils), « maskon balaclava », « loot 3000 »,
		# « tpsite banque_carillon [in|fuse|vault] ».
		"tools":
			player.tools = RULES.TOOLS.keys()
		"maskon":
			var l := player.look.duplicate(true)
			l.mask = parts[1] if parts.size() > 1 else "balaclava"
			l.mask_color = "#2e2f35"
			player.set_look(l)
			player.set_mask(true)
		"loot":
			player.add_loot("jewels", int(parts[1]))
		"tpsite":
			var site: Dictionary = heists.sites.get(parts[1], {})
			if not site.is_empty():
				if player.vehicle:
					_exit_vehicle()
				var where: String = parts[2] if parts.size() > 2 else ""
				var p2: Vector2 = site.it.door_outside
				match where:
					"in":
						p2 = site.it.door_outside + ((site.it.inner as Rect2).get_center() - site.it.door_outside).normalized() * 2.5
					"fuse":
						p2 = site.fuse
					"vault":
						var vr := heists.door_rect(site, "vault_door")
						p2 = vr.get_center() + (site.center - vr.get_center()).normalized() * 1.1
				player.pos2 = p2
				player.facing = (site.center - p2).angle()
				camera.snap(player.pos2)
				_decor.build_around(player.pos2)
		"closemenu":
			if clothes.visible:
				clothes.closed.emit()
			elif shop.visible:
				shop.closed.emit()
		"restart":
			_restart()
			return
	var cars := []
	for v in vehicles:
		cars.append({"id": v.id, "kind": v.kind, "x": v.pos2.x, "y": v.pos2.y, "speed": v.speed,
			"health": v.health, "driver": not v.driver.is_empty()})
	var state := {"x": player.pos2.x, "y": player.pos2.y, "driving": player.vehicle.id if player.vehicle and not player.vehicle.kind in ["port", "boat", "mission", "farm"] else "",
		"context": _context(), "npcs": npcs.npcs.size(), "cars": cars,
		"health": player.health, "money": player.money, "weapons": player.weapons, "weapon": player.weapon,
		"ammo": player.ammo, "shop": shop.visible, "clothes": clothes.visible, "menu": menu.is_open, "pad": Controls.pad_family, "joy": Input.get_joy_name(0) if Input.get_connected_joypads().size() > 0 else "", "device": Controls.last_device, "impound": impound, "dead": npcs.npcs.filter(func(n): return not n.alive).size(),
		"bodies": npcs.npcs.filter(func(n): return not n.alive).map(func(n): return [snappedf(n.pos2.x, 0.1), snappedf(n.pos2.y, 0.1)]),
		"stars": police.stars, "seen": police.seen, "points": police.points, "arrest": police.arrest,
		"unseen": police.unseen_time, "garage_wait": chop.wait, "job": _job_title(), "hour": clock.hour, "night": clock.is_night(),
		"traffic": traffic.drivers.size(), "crowd": npcs._regulars().size(), "job_time": jobs.active.get("time_left", 0.0),
		"job_target": [jobs.target().x, jobs.target().y] if jobs.target() != Vector2.INF else [], "pending": police.pending.size(), "stun": player.stun_time,
		"officers": police.officers().map(func(n): return [snappedf(n.pos2.x, 0.1), snappedf(n.pos2.y, 0.1), n.state, n.extra]),
		"units": police.units.map(func(u): return [u.state, snappedf(u.v.pos2.x, 0.1), snappedf(u.v.pos2.y, 0.1), u.aboard, u.crew.size()]),
		"people": npcs.npcs.filter(func(n): return n.alive and n.state != Npc.State.FIXED).map(func(n): return [snappedf(n.pos2.x, 0.1), snappedf(n.pos2.y, 0.1), n.state])}
	if OS.has_feature("web"):
		JavaScriptBridge.get_interface("window").pmState = JSON.stringify(state)


## Taille de l'interface : lisible sur un téléphone comme sur un grand écran.
func _scale_ui() -> void:
	var s := Vector2(get_tree().root.size)
	get_tree().root.content_scale_factor = clampf(minf(s.x, s.y) / 560.0, 1.0, 4.0)


func _setup_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f4eefb")
	env.ambient_light_energy = 0.74
	# Rendu filmique : hautes lumières douces, halo sur ce qui brille (soleil, réverbères, fenêtres).
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color("#d9ecf6")
	env.fog_density = 0.0012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("#fff0dc")
	_sun.light_energy = 0.5
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 2.0
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 90.0
	# Soleil du sud-ouest, haut dans le ciel : les ombres tombent vers le nord-est, derrière les objets.
	_sun.rotation = Vector3(deg_to_rad(-58), deg_to_rad(-20), 0)
	add_child(_sun)


func _input(event: InputEvent) -> void:
	Controls.note_event(event)
	# Clic droit maintenu + souris : la vue tourne autour du joueur.
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) and camera:
		camera.turn_by(-event.relative.x * 0.006)


# ————————————————————————— Logique —————————————————————————

func _physics_process(delta: float) -> void:
	if menu.is_open or shop.is_open:
		return
	_time += delta
	clock.advance(delta)
	match weather.advance(delta):
		"start_rain":
			hud.toast("Il commence à pleuvoir. Les routes glissent.", 3.0)
		"stop_rain":
			hud.toast("La pluie s'arrête.", 2.5)
	Vehicle.road_wet = weather.wet
	npcs.rain = weather.rain
	world.signals.advance(delta)
	_daytime()
	player.recover(delta)
	if _busted >= 0:
		_arrested(delta)
	elif not player.alive:
		_knocked_out(delta)
	elif Controls.just("action") and player.stun_time <= 0:
		_do_action()
	if player.alive and player.vehicle == null and _busted < 0 and player.stun_time <= 0 and not harbor_side.busy() and player.carrying == "":
		_weapons_input()
		if Controls.just("mask"):
			_toggle_mask()
	if Controls.just("outfit") and _busted < 0:
		_open_wardrobe("Ta tenue")
	police.masked = player.mask_on
	var horn := false
	if Controls.just("horn") and player.driven:
		horn = true
		_horn_bubble = 1.0
		sound.honk()

	# La circulation décide, puis toutes les voitures roulent avec la même physique.
	for e in traffic.update(delta, player, vehicles, npcs.npcs):
		var ev: Vehicle = e.v
		if e.kind == "honk" and ev.pos2.distance_to(player.pos2) < 25:
			sound.honk()
		elif e.kind == "wreck":
			# En panne : le conducteur descend et s'en va, furieux.
			npcs.add_driver(_door_spot(ev), ev.driver, ev.pos2, NpcManager.LINES.wreck, false)
			ev.open_door(0)
			traffic.release(ev)
	port.overtime = jobs.active.get("kind", "") == "pallets"
	port.update(delta, player, vehicles, clock.hour)
	for s: Dictionary in port.noises:
		city_audio.play_at(s.sound, s.pos, s.volume, player.pos2)
	city_audio.port_busy = 1.0 if port.working else 0.0
	jobs.rider = player.vehicle
	harbor_side.physics(delta)
	var move := Controls.move()
	street.before_vehicles(vehicles, delta)
	for v in vehicles:
		var controls := {}
		if player.driven == v:
			controls = {"throttle": Controls.throttle() + _debug_gas, "steer": move.x, "handbrake": Controls.handbrake()}
		elif not v.driver.is_empty():
			controls = v.ai_controls
		if absf(v.speed) > 1.0 and (_tick + v.get_instance_id()) % 12 == 0:
			v.rough = _roughness(v.pos2) if v == player.vehicle else 0.0
		v.drive(delta, controls)
	_tick += 1
	farm_side.physics(delta)
	_vehicle_damage()
	_thrown_off()
	if not harbor_side.busy():
		_run_over_player()
	street.update(player.pos2)
	# À pied, « haut » veut dire « vers le haut de l'écran », quelle que soit l'orientation de la vue.
	player.walk(delta, camera.to_map(move), Controls.running())
	if player.vehicle == null and not harbor_side.busy():
		street.player_bump(player.pos2, player.vel2)
	for e in npcs.update(delta, player, vehicles, horn):
		# Un passant frappe le joueur.
		player.hurt(RULES.NPC_PUNCH)
		hud.flash_hurt()
		sound.play("punch", -10.0)
		effects.star(player.pos2)
		player.vel2 += (player.pos2 - (e.npc as Npc).pos2).normalized() * 3.0
	for e in line.update(delta, player):
		_bus_event(e)
	if player.riding and player.alive and Controls.just("attack"):
		_open_bus_map()
	# Police : les crimes du tour (vus ou non), puis les agents et les voitures.
	for c in npcs.crimes:
		police.crime(c.kind, c.pos, c.npc)
	npcs.crimes.clear()
	for e in police.update(delta, player, vehicles):
		_police_event(e)
	for e in robbery.update(delta, player, _interior):
		_robbery_event(e)
	for e in heists.update(delta, player, _interior):
		_heist_event(e)
	_garage(delta)
	for e in jobs.update(delta, player.pos2):
		_job_event(e)
	var car := player.vehicle
	if player.driven and car.wrecked and _wreck_told != car and not (car is Boat):
		_wreck_told = car
		hud.toast("En panne ! Cette voiture ne roulera plus.", 3.0)
	if car:
		if car.last_hit > PALLET_BREAK and not port.carried(car).is_empty():
			_break_pallet(car)
		if car.last_hit > 5.0:
			sound.play("crash", lerpf(-14.0, -2.0, clampf((car.last_hit - 5.0) / 12.0, 0.0, 1.0)))
		car.last_hit = 0.0

	parked.update(delta, player.pos2, vehicles)
	# Entretien, une fois par seconde : nouveaux habitants hors de la vue, passants partis, épaves en trop.
	_upkeep += delta
	if _upkeep > 1.0:
		_upkeep = 0.0
		_set_district_life()
		traffic.fill(vehicles, player.pos2)
		rentals.refill(vehicles, player.pos2)
		var gone := traffic.thin(player.pos2)
		if gone:
			_remove_vehicle(gone)
		traffic.unstick(player.pos2, vehicles)
		npcs.cull(player.pos2)
		var here := CITY.district_at(ZONE, player.pos2)
		if here != _district:
			if _district != "" and here != "":
				hud.toast(here, 2.5)
			_district = here
		_trim_extras()

	var inside = world.interior_at(player.pos2)
	# En voiture, on n'est « dedans » que dans les hangars du port.
	if inside != null and player.vehicle and not inside.def.has("hangar"):
		inside = null
	if inside != _interior:
		_interior = inside
		if inside and inside.def.has("hangar"):
			hud.toast(inside.def.name, 1.5)
		elif inside and not clock.is_open(inside.def.get("hours", [])):
			hud.toast("%s : fermé. Ouvre à %d h." % [inside.def.name, int(inside.def.hours[0])], 2.5)
		elif inside and inside.def.id == "commissariat" and police.stars > 0 and _busted < 0 and player.alive:
			# Recherché, on entre au commissariat : c'est se rendre.
			hud.toast("Tu es recherché : la brigadière t'arrête au guichet.", 3.0)
			_busted = 0.0
		elif inside:
			hud.toast(inside.def.name, 2.0)
			var keeper := npcs.keeper_of(inside)
			if keeper:
				keeper.say(inside.def.keeper.greeting, 2.5, true)
	_horn_bubble = maxf(0.0, _horn_bubble - delta)

	if not impound.is_empty():
		impound.time = float(impound.time) - delta
		if impound.time <= 0.0:
			impound = {}
			hud.toast("La consigne a détruit tes armes confisquées.", 3.0)
	_save_timer += delta
	if _save_timer > 4.0:
		_save_timer = 0.0
		_save()


# ————————————————————————— Combat —————————————————————————

func _weapons_input() -> void:
	var before := player.weapon
	if Controls.just("weapon_next"):
		player.cycle_weapon(1)
	if Controls.just("weapon_prev"):
		player.cycle_weapon(-1)
	for i in 6:
		if Controls.just("weapon_%d" % (i + 1)):
			var id: String = preload("res://data/weapons.gd").ORDER[i]
			if player.owns(id):
				player.weapon = id
	if player.weapon != before:
		hud.toast(_weapon_text(), 1.2)
		# Sortir une arme chez l'armurière : elle n'apprécie pas.
		if _interior != null and _interior.def.has("no_robbery") and player.weapon != "fists":
			var k := npcs.keeper_of(_interior)
			if k:
				k.say(_interior.def.no_robbery, 2.5, true)
	if Controls.attacking() and player.attack_cooldown <= 0:
		_attack()


func _weapon_text() -> String:
	var w: Dictionary = WEAPONS[player.weapon]
	if w.kind == "gun":
		return "%s · %d" % [w.name, player.ammo.get(player.weapon, 0)]
	return w.name


func _attack() -> void:
	var id := player.weapon
	var w: Dictionary = WEAPONS[id]
	player.attack_cooldown = w.cooldown
	if w.kind == "gun":
		if int(player.ammo.get(id, 0)) <= 0:
			hud.toast("Plus de munitions : l'armurerie en vend.", 1.5)
			return
		player.ammo[id] = int(player.ammo[id]) - 1
	var res := combat.strike(player.pos2, player.facing, id, npcs.npcs, vehicles)
	player.facing = res.facing
	farm_side.strike(player.pos2, player.facing, res.traces if w.kind == "gun" else [])
	for e in heists.strike(player, _interior, res.traces if w.kind == "gun" else []):
		_heist_event(e)
	player.model.rotation.y = -player.facing
	player.model.attack(w.kind)
	match w.kind:
		"gun":
			sound.play(id, -6.0)
			effects.muzzle(player.pos2 + Vector2.from_angle(player.facing) * 0.6)
			for t in res.traces:
				effects.tracer(t[0], t[1])
				effects.puff(t[1])
				street.shot(t[0], t[1])
			birds.scare(player.pos2, 60.0)
			npcs.alarm(player.pos2, 30.0, NpcManager.LINES.gunfire)
			police.crime("gunfire", player.pos2)
		"stun":
			sound.play("taser")
			for t in res.traces:
				effects.zap(t[0], t[1])
		_:
			if not res.hits.is_empty():
				sound.play("punch")
				effects.star(res.hits[0].point)
				npcs.alarm(res.hits[0].point, 8.0, NpcManager.LINES.brawl)
	for h in res.hits:
		if h.npc and w.kind != "gun" and heists.takedown(h.npc, player.pos2):
			# Garde assommé par derrière : il ne donne pas l'alerte.
			sound.play("punch")
			hud.toast("Garde assommé.", 1.5)
			continue
		if h.npc:
			npcs.hurt(h.npc, h.damage, player.pos2, w.get("knock", false), w.get("stun", 0.0))
		elif h.vehicle:
			(h.vehicle as Vehicle).shot(h.damage, h.point, true)


## Choc violent à vélo ou à trottinette : le joueur passe par-dessus le guidon.
func _thrown_off() -> void:
	var car := player.vehicle
	if car == null or car.thrown <= 0.0:
		return
	var strength := car.thrown
	var dir := car.forward
	car.thrown = 0.0
	_exit_vehicle()
	car.fallen = true
	Flight.launch(player, dir * strength * 0.7, 2.5 + strength * 0.2, strength * 1.2)
	player.facing = (-dir).angle()
	player.stun_time = maxf(player.stun_time, 1.4)
	player.stunned_by = "fall"
	player.hurt(strength * 3.0)
	hud.flash_hurt()
	sound.play("punch", -6.0)


## Une voiture lancée percute le joueur à pied : il est projeté.
func _run_over_player() -> void:
	if player.vehicle or not player.alive or player.air > 0.0 or player.stun_time > 0.3:
		return
	for v in vehicles:
		if absf(v.speed) < 5.0 or v.two_wheels:
			continue
		for c in v.contact_circles():
			var d := player.pos2 - c
			if d.length() > v.spec.width / 2.0 + Player.RADIUS + 0.15:
				continue
			var speed := absf(v.speed)
			var nrm := d.normalized() if d.length() > 0.01 else v.left_side()
			Flight.launch(player, nrm * speed * 0.4 + v.forward * signf(v.speed) * speed * 0.6, clampf((speed - 4.0) * 0.55, 1.0, 8.0), speed)
			player.facing = (v.pos2 - player.pos2).angle()
			player.stun_time = 1.6
			player.stunned_by = "fall"
			player.hurt((speed - 3.0) * RULES.RUN_OVER_DAMAGE * 0.6)
			hud.flash_hurt()
			sound.play("punch", -4.0)
			v.speed *= 0.85
			return


## Voitures en feu et explosions.
## Un quartier calme (campagne, village) a moins de passants et de voitures que la ville.
func _set_district_life() -> void:
	var d := world.district(player.pos2)
	npcs.density = float(d.get("people", 1.0))
	traffic.near_count = int(round(Traffic.NEAR_COUNT * float(d.get("cars_near", 1.0))))


## Hors des routes de campagne : l'herbe freine un peu les voitures, les champs beaucoup.
func _roughness(p: Vector2) -> float:
	if not world.is_rural(p):
		return 0.0
	match world.surface_at(p):
		"field": return 1.0
		"grass": return 0.55
		"dirt": return 0.12
	return 0.0


func _vehicle_damage() -> void:
	var car := player.vehicle
	if player.driven and car.burning and _fire_told != car:
		_fire_told = car
		hud.toast("Le moteur prend feu ! Descends vite, elle va exploser.", 4.0)
		hud.flash_hurt()
	for v in vehicles.duplicate():
		if v.exploded:
			v.exploded = false
			_explode(v)


## Une voiture explose : boule de feu, souffle qui blesse, renverse et abîme tout autour.
func _explode(v: Vehicle) -> void:
	var at := v.pos2
	var by_player := v.blame > 0.0 or v == player.driven
	var radius: float = RULES.EXPLOSION_RADIUS
	effects.explosion(at, _ground_at(at))
	sound.play("boom", 0.0)
	_shake = 1.0 if player.pos2.distance_to(at) < 40.0 else 0.4
	props.blast(at, radius * 1.4, 9.0)
	street.blast(at, radius * 1.4, 9.0)
	v.speed = 0.0
	if player.vehicle == v:
		_exit_vehicle()
		player.hurt(999.0)
	var d := player.pos2.distance_to(at)
	if d < radius and player.alive:
		player.hurt(RULES.EXPLOSION_DAMAGE * (1.0 - d / radius))
		var k := 1.0 - d / radius
		Flight.launch(player, (player.pos2 - at).normalized() * 9.0 * k, 6.0 * k, 8.0 * k)
		player.stun_time = maxf(player.stun_time, 1.2 * (1.0 - d / radius))
		player.stunned_by = "fall"
		hud.flash_hurt()
	for n: Npc in npcs.npcs.duplicate():
		if not n.alive or n.state == Npc.State.FIXED:
			continue
		var dn := n.pos2.distance_to(at)
		if dn < radius:
			npcs.hurt(n, RULES.EXPLOSION_DAMAGE * 1.2 * (1.0 - dn / radius), at, true, 0.0, by_player)
			npcs.knock_flight(n, (n.pos2 - at).normalized() * 10.0 * (1.0 - dn / radius), 8.0 * (1.0 - dn / radius))
	for o in vehicles:
		if o == v:
			continue
		var dv := o.pos2.distance_to(at)
		if dv < radius * 1.3:
			o.blast(at, 1.0 - dv / (radius * 1.3))
			if by_player:
				o.blame = 30.0
	birds.scare(at, 80.0)
	npcs.alarm(at, 45.0, NpcManager.LINES.gunfire)
	if by_player:
		police.crime("explosion", at)


## K.-O. : la figurine tombe, fondu au blanc, réveil au dispensaire (frais payés sur l'argent).
func _knocked_out(delta: float) -> void:
	player.down_time += delta
	if player.down_time > 1.6:
		hud.blackout(true)
	if player.down_time > 3.4:
		var h: Dictionary = ZONE.hospital
		var fee := int(floor(player.money * RULES.HOSPITAL_FEE))
		player.money -= fee
		player.health = RULES.PLAYER_HEALTH
		player.down_time = -1.0
		player.since_hurt = 99.0
		_wake_at(h)
		var lost := player.drop_loot()
		hud.toast("Réveil au %s. Frais : %d €%s" % [h.name, fee, " · butin perdu (%d €)" % lost if lost > 0 else ""], 4.0)
		_save()


var _busted_with_goods := false


## Réveil quelque part (dispensaire, commissariat) : la poursuite est finie.
func _wake_at(spot: Dictionary) -> void:
	if player.vehicle:
		_exit_vehicle()
	harbor_side.reset(_busted_with_goods)
	farm_side.reset()
	_busted_with_goods = false
	player.pos2 = Vector2(spot.x, spot.y)
	player.facing = deg_to_rad(spot.facing)
	player.vel2 = Vector2.ZERO
	player.stun_time = 0.0
	police.clear()
	harbor_side.last_land = player.pos2
	camera.snap(player.pos2)
	# Écran noir : on en profite pour construire le décor autour du réveil.
	_decor.build_around(player.pos2)
	hud.blackout(false)


# ————————————————————————— Braquage —————————————————————————

## Arme en main dans un commerce qui a une caisse : on peut le braquer.
func _robbable_keeper() -> Npc:
	if _interior == null or player.vehicle or player.weapon == "fists" or not robbery.robbable(_interior):
		return null
	var k := npcs.keeper_of(_interior)
	return k if k and k.visible else null


func _robbery_event(e: Dictionary) -> void:
	match e.kind:
		"cash":
			player.money += int(e.amount)
		"alarm":
			police.alarm(String(e.get("crime", "robbery")), e.pos)
			for he in heists.robbery_alarm(_interior, player):
				_heist_event(he)
			if String(e.get("guards", "")) != "":
				npcs.gang_alert(e.guards, e.pos, player.pos2)
				hud.toast("L'alarme a sonné ! Les vigiles et la police arrivent.", 2.5)
			else:
				hud.toast("L'alarme a sonné ! La police arrive.", 2.5)
		"done":
			sound.play("buy")
			if heists.robbery_done(_interior, npcs.keeper_of(_interior)):
				hud.toast("Caisse vidée : %d €. Le guichetier t'a lancé son badge : la porte du personnel est ouverte." % e.taken, 4.0)
			else:
				hud.toast("Caisse vidée : %d €. File !" % e.taken, 2.5)
			_save()
		"left":
			if e.taken > 0:
				sound.play("buy", -12.0)
				hud.toast("Tu pars avec %d €." % e.taken, 2.0)
			_save()


# ————————————————————————— Casses (étape 17) —————————————————————————

func _heist_event(e: Dictionary) -> void:
	match String(e.kind):
		"toast":
			hud.toast(e.text, float(e.get("time", 2.5)))
		"sound":
			sound.play(String(e.name), float(e.get("db", 0.0)))
		"shards":
			effects.puff(e.pos)
			effects.star(e.pos)
		"loot":
			hud.toast("+%d € de butin dans le sac (%d €)" % [int(e.value), player.loot_total()], 2.0)
			if not _fence_told:
				_fence_told = true
				hud.toast("Le butin se revend la nuit, à La Fouine, derrière les conteneurs des docks.", 4.5)
		"crime":
			police.crime(String(e.crime), e.pos)
		"face":
			if police.stars > 0:
				police.identified = true
		"shot":
			_police_event(e)
		"alarm":
			police.alarm(String(e.crime), e.pos, bool(e.face))
			sound.honk()
			var guards := String(e.get("gang", ""))
			if guards != "":
				npcs.gang_alert(guards, e.pos, player.pos2)
			var text := String(e.get("text", ""))
			hud.toast(text if text != "" else "L'alarme a sonné ! La police arrive.", 2.5)
			if bool(e.face):
				hud.toast("Ton visage a été vu : la police te reconnaîtra.", 3.0)


var _fence_told := false


## Ce qui presse pendant un casse (perceuse, directeur, courant coupé), pour la ligne d'état.
func _heist_status() -> String:
	var site := heists.site_of(_interior)
	if site.is_empty():
		for id: String in heists.order:
			var s2: Dictionary = heists.sites[id]
			if s2.power_off > 0.0 and player.pos2.distance_to(s2.center) < 30.0:
				site = s2
		if site.is_empty():
			return ""
	var parts := []
	if not site.drill.is_empty():
		parts.append("Perceuse %d %%%s" % [int(heists.drill_progress(site) * 100.0), " · coincée !" if site.drill.jammed else ""])
	if float(site.director_t) >= 0.0:
		parts.append("Le directeur ouvre le coffre… %d s" % ceili(RULES.DIRECTOR_TIME - float(site.director_t)))
	if site.power_off > 0.0:
		parts.append("Courant coupé : %d s" % ceili(site.power_off))
	if site.alarm:
		parts.append("ALARME")
	return "  ·  ".join(parts)


## Mettre ou retirer le masque. Retiré hors de vue sans avoir été reconnu : la police perd ta trace.
func _toggle_mask() -> void:
	if not player.has_mask():
		hud.toast("Tu n'as pas de masque. La Maison Bobine en vend.", 2.5)
		return
	player.set_mask(not player.mask_on)
	if player.mask_on:
		hud.toast("Masque mis.", 1.2)
		return
	var lost := police.unmasked()
	if lost > 0:
		hud.toast("Masque retiré hors de vue : la police cherche quelqu'un d'autre (%d étoile%s de moins)." % [lost, "s" if lost > 1 else ""], 3.5)
	elif police.stars > 0 and police.identified:
		hud.toast("Masque retiré… mais ton visage est connu.", 2.5)
	else:
		hud.toast("Masque retiré.", 1.2)


func _open_fence(n: Npc) -> void:
	n.facing = (player.pos2 - n.pos2).angle()
	if police.stars > 0:
		n.say("T'as les flics aux fesses ! Dégage, je te connais pas.", 3.0, true)
		return
	n.say("Fais voir ce que t'as…", 2.0, true)
	shop.crates = harbor_side.offer()
	shop.truffles = {"grams": player.truffles, "pay": FarmGame.price(player.truffles, FarmGame.DATA.TRUFFLES.fence)}
	shop.open(n.person_name + " · receleur", player, "fence")
	get_tree().paused = true


func _sell_loot() -> void:
	var pay := ShopMenu.fence_price(player)
	if pay <= 0:
		return
	player.money += pay
	player.drop_loot()
	sound.play("buy")
	hud.toast("Butin écoulé : +%d €." % pay, 2.5)
	shop.refresh(player)
	_save()


## Caisses de contrebande : dans les bras, dans un véhicule ou un bateau tout proche.
func _sell_crates() -> void:
	var pay := harbor_side.sell()
	if pay <= 0:
		return
	player.money += pay
	sound.play("buy")
	hud.toast("Marchandise écoulée : +%d €." % pay, 2.5)
	shop.crates = harbor_side.offer()
	shop.refresh(player)
	_save()


func _buy_tool(id: String) -> void:
	var price := int(RULES.TOOLS[id][1])
	if player.money < price or player.tools.has(id):
		return
	player.money -= price
	player.tools.append(id)
	sound.play("buy")
	shop.refresh(player)
	_save()


# ————————————————————————— Garage clandestin —————————————————————————

## On arrive sur l'aire du garage : le garagiste fait son offre (ou refuse).
func _garage(delta: float) -> void:
	chop.update(delta)
	var car := player.vehicle
	var inside := car != null and chop.in_area(car)
	if inside == _in_garage:
		return
	_in_garage = inside
	var gege := npcs.garage_keeper()
	if not inside or gege == null:
		return
	var ordered := jobs.order_matches(car.color)
	var no := chop.refusal(car, police.stars, ordered)
	if no != "":
		gege.say(no, 3.0, true)
	elif ordered:
		gege.say("C'est elle ! %d €, plus %d € pour la commande." % [chop.price(car), jobs.active.pay], 3.0, true)
	else:
		gege.say(gege.pick_line(ChopShop.LINES.offer) % chop.price(car), 3.0, true)


func _can_sell() -> bool:
	var car := player.vehicle
	return car != null and chop.in_area(car) and absf(car.speed) < 2.0 \
		and chop.refusal(car, police.stars, jobs.order_matches(car.color)) == ""


func _sell_car() -> void:
	var v := player.vehicle
	var bonus := jobs.complete_order() if jobs.order_matches(v.color) else 0
	var paid := chop.sell(v) + bonus
	_exit_vehicle()
	police.vehicle_taken(v)
	_remove_vehicle(v)
	_in_garage = false
	player.money += paid
	sound.play("buy")
	hud.toast("Voiture vendue : %d €%s" % [paid, " (commande livrée)" if bonus > 0 else ""], 2.5)
	var gege := npcs.garage_keeper()
	if gege:
		gege.say(gege.pick_line(ChopShop.LINES.thanks), 2.5, true)
	_save()


# ————————————————————————— Petits boulots —————————————————————————

func _talk_contact(n: Npc) -> void:
	n.facing = (player.pos2 - n.pos2).angle()
	var r := jobs.talk(n.get_meta("contact"), n.pos2,
		func(from: Vector2, who: String): return npcs.add_debtor(player.pos2, who, Jobs.DATA.DEBT.talk))
	n.say(r.line, 4.5, true)
	if not r.job.is_empty():
		sound.play("buy", -14.0)
		hud.toast("Nouveau boulot : %s" % _job_title(), 3.0)


## Choc (m/s) au-delà duquel la palette portée tombe des fourches et casse.
const PALLET_BREAK := 3.4


func _break_pallet(v: Vehicle) -> void:
	var p := port.smash(v)
	for node in _port_view.wreckage(p.pos):
		props.add_debris(node, Vector3(v.forward.x, 0, v.forward.y) * 1.5 + Vector3(randf_range(-2, 2), randf_range(1, 3), randf_range(-2, 2)), Vector3.ONE)
	sound.play("crash", -10.0)
	var e := jobs.pallet_broken()
	if e.is_empty():
		hud.toast("La palette est en miettes.", 2.5)
	else:
		_job_event(e)


## Un conteneur (ou une palette) lâché de trop haut éclate au sol.
func _container_crash(e: Dictionary) -> void:
	var at: Vector2 = e.pos
	for node in _port_view.wreckage(at):
		props.add_debris(node, Vector3(randf_range(-4, 4), randf_range(2, 5), randf_range(-4, 4)), Vector3.ONE)
	effects.puff(at)
	sound.play("crash", 0.0 if not e.get("pallet", false) else -8.0)
	_shake = maxf(_shake, 0.5)
	npcs.alarm(at, 25.0, NpcManager.LINES.witness)


func _job_event_if(e: Dictionary) -> void:
	if not e.is_empty():
		_job_event(e)


## Au volant d'un chariot élévateur : ce que ferait le bouton d'action ([] : rien, on descend).
func _fork_context() -> Array:
	var v := player.vehicle
	if v == null or port.fork_of(v).is_empty():
		return []
	if not port.carried(v).is_empty():
		if port.job_slot_ahead(v) != "":
			return ["Poser", "Poser la palette sous la grue"]
		return ["Poser", "Poser la palette ici"] if port.can_put(v) else ["Poser", "Pas la place de poser la palette"]
	return ["Lever", "Lever la palette"] if not port.pallet_ahead(v).is_empty() else []


func _fork_action() -> void:
	var v := player.vehicle
	var f := port.fork_of(v)
	if port.carried(v).is_empty():
		v.speed *= 0.3
		port.lift(f, port.pallet_ahead(v))
		return
	var slot := port.job_slot_ahead(v)
	if slot == "" and not port.can_put(v):
		hud.toast("Pas la place ici.", 1.5)
		return
	v.speed *= 0.2
	port.put(f, slot)
	if slot != "":
		var e := jobs.pallet_done()
		if not e.is_empty():
			_job_event(e)


func _job_title() -> String:
	if jobs.active.is_empty():
		return ""
	match jobs.active.kind:
		"pallets":
			return "palettes %d/%d" % [jobs.active.done, jobs.active.total]
		"containers":
			return "conteneurs %d/%d" % [jobs.active.done, jobs.active.total]
		"plough":
			return "labour %d %%" % int(100.0 * minf(1.0, farm_side.farm.done_share() / FarmGame.DATA.PLOUGH.enough))
		"bales":
			return "bottes %d/%d" % [jobs.active.done, jobs.active.total]
		"market":
			return "%d cageots à livrer %s" % [farm_side.farm.crates, jobs.active.place]
		"smuggle":
			return "marchandise à livrer %s" % jobs.active.place
		"delivery":
			return "paquet à livrer %s" % jobs.active.place
		"debt":
			return "secouer %s" % jobs.active.place
		"order":
			return "voiture %s pour Gégé" % jobs.active.place
	return ""


func _job_event(e: Dictionary) -> void:
	match e.kind:
		"pallet":
			player.money += int(e.pay) + int(e.bonus)
			sound.play("buy", -8.0)
			if e.bonus > 0:
				hud.toast("Tout est à bord : +%d € et %d € de prime" % [e.pay, e.bonus], 3.5)
				var boss := npcs.contact(e.contact)
				if boss:
					boss.say(boss.pick_line(Jobs.DATA.PALLETS.thanks), 4.0, true)
			else:
				hud.toast("Palette %d sur %d : +%d €" % [e.done, e.total, e.pay], 2.0)
			_save()
		"container":
			player.money += int(e.pay) + int(e.bonus)
			sound.play("buy", -8.0)
			if e.bonus > 0:
				hud.toast("Dernier conteneur : +%d € et %d € de prime" % [e.pay, e.bonus], 3.5)
				var chief := npcs.contact(e.contact)
				if chief:
					chief.say(chief.pick_line(Jobs.DATA.CONTAINERS.thanks), 4.0, true)
			else:
				hud.toast("Conteneur %d sur %d : +%d €" % [e.done, e.total, e.pay], 2.0)
			_save()
		"bale":
			player.money += int(e.pay) + int(e.bonus)
			sound.play("buy", -8.0)
			if e.bonus > 0:
				hud.toast("Tout est à l'abri : +%d € et %d € de prime" % [e.pay, e.bonus], 3.5)
				var farmer := npcs.contact(e.contact)
				if farmer:
					farmer.say(farmer.pick_line(Farm.DATA.BALES.thanks), 4.0, true)
			else:
				hud.toast("Botte %d sur %d : +%d €" % [e.done, e.total, e.pay], 2.0)
			_save()
		"container_broken":
			player.money = maxi(0, player.money - int(e.cost))
			hud.toast("Conteneur perdu : −%d €. Encore un et Marius te renvoie." % e.cost, 3.0)
		"broken":
			player.money = maxi(0, player.money - int(e.cost))
			hud.toast("Palette cassée : −%d €. Encore %d et Marius te renvoie." % [e.cost, e.left], 3.0)
		"paid":
			player.money += int(e.pay)
			sound.play("buy")
			if e.has("npc") and is_instance_valid(e.npc):
				(e.npc as Npc).say(e.line, 2.5, true)
			if e.has("boss") and npcs.contact(e.contact):
				npcs.contact(e.contact).say(npcs.contact(e.contact).pick_line(e.boss), 4.0, true)
			hud.toast("Boulot fait : +%d €" % e.pay, 2.5)
			_save()
		"failed":
			sound.play("punch", -16.0)
			hud.toast(e.reason, 3.0)


## Repères du boulot : « ! » au-dessus des contacts libres, flèche qui flotte sur le but.
func _job_markers() -> void:
	for c: String in Jobs.DATA.CONTACTS:
		var who := npcs.contact(c)
		if who == null:
			continue
		if not _job_marks.has(c):
			var l := Label3D.new()
			l.text = "!"
			l.font_size = 140
			l.pixel_size = 0.011
			l.outline_size = 22
			l.modulate = Color("#ffcf5a")
			l.outline_modulate = Color("#5a3d66")
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			add_child(l)
			_job_marks[c] = l
		var mark: Label3D = _job_marks[c]
		mark.visible = jobs.available(c)
		mark.position = who.position + Vector3(0, 3.0 + sin(_time * 4.0) * 0.12, 0)
	if _job_arrow == null:
		_job_arrow = MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.7
		cone.bottom_radius = 0.0
		cone.height = 1.2
		_job_arrow.mesh = cone
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("#ffcf5a")
		m.no_depth_test = true
		_job_arrow.material_override = m
		add_child(_job_arrow)
	var t := jobs.target()
	_job_arrow.visible = t != Vector2.INF
	if _job_arrow.visible:
		var h := 3.0 if jobs.active.kind == "debt" else 1.6
		_job_arrow.position = Vector3(t.x, h + sin(_time * 3.0) * 0.2, t.y)
		_job_arrow.rotation.y = _time * 2.0


# ————————————————————————— Jour et nuit —————————————————————————

## Ce qui change avec l'heure : horaires des marchands et des contacts, foule, circulation, vue.
func _daytime() -> void:
	jobs.hour = clock.hour
	for it in world.interiors:
		var k := npcs.keeper_of(it)
		if k:
			npcs.set_present(k, clock.is_open(it.def.get("hours", [])))
	for c: String in Jobs.DATA.CONTACTS:
		var who := npcs.contact(c)
		# Gégé reste au garage (il achète à toute heure) ; Basile ne sort qu'à ses heures.
		if who and not who.has_meta("garage"):
			npcs.set_present(who, jobs.on_duty(c) or jobs.active.get("contact", "") == c)
	for n in npcs.npcs:
		if n.has_meta("hours"):
			npcs.set_present(n, clock.is_open(n.get_meta("hours", [])))
	VehicleModel.set_night(clock.darkness() > 0.4)
	var night := 1 if clock.is_night() else 0
	if night == _night_was:
		return
	_night_was = night
	npcs.crowd = (RULES.NIGHT_CROWD if night else 1.0) * weather.crowd()
	line.crowd = npcs.crowd
	traffic.density = RULES.NIGHT_CROWD if night else 1.0
	police.sight = RULES.NIGHT_SIGHT if night else 1.0


func _update_minimap() -> void:
	var car := player.vehicle
	var contacts := []
	for c: String in Jobs.DATA.CONTACTS:
		var who := npcs.contact(c)
		if who and jobs.available(c):
			contacts.append(who.pos2)
	_minimap.set_state({
		"player": player.pos2,
		"heading": car.heading if car else player.facing,
		"officers": police.officers().filter(func(n): return n.alive).map(func(n): return n.pos2),
		"units": police.units.filter(func(u): return is_instance_valid(u.v) and not (u.v as Vehicle).occupied).map(func(u): return (u.v as Vehicle).pos2),
		"contacts": contacts,
		"target": jobs.target(),
		"places": _places,
		"boats": harbor_side.boats.filter(func(b): return b != car and b.driver.is_empty() and b.sinking < 0.0).map(func(b): return b.pos2),
		"yaw": camera.yaw,
	})


# ————————————————————————— Police —————————————————————————

func _police_event(e: Dictionary) -> void:
	match e.kind:
		"called":
			hud.toast("Un témoin a appelé la police !", 2.5)
		"wanted":
			if e.stars >= 3 and not e.has("told"):
				hud.toast("La police tire à vue !", 2.0)
		"lost":
			hud.toast("Tu as semé la police.", 2.5)
		"car_known":
			hud.toast("La police a repéré ton bateau." if e.v is Boat else "La police a repéré ta voiture. Changes-en hors de sa vue.", 3.0)
		"masked":
			hud.toast("Un agent te trouve louche avec ce masque !", 2.5)
		"zap":
			sound.play("taser", -10.0)
			effects.zap(e.from, e.to)
			if e.hit:
				hud.flash_hurt()
		"shot":
			sound.play("pistol", -12.0)
			effects.muzzle(e.from + (e.to - e.from).normalized() * 0.6)
			effects.tracer(e.from, e.to)
			(e.npc as Npc).model.attack("gun")
			if e.hit:
				hud.flash_hurt()
				effects.star(player.pos2)
		"busted":
			if _busted < 0 and player.alive:
				_busted = 0.0
				_busted_with_goods = true
				harbor_side.note_car(player.vehicle)
				if player.vehicle:
					_exit_vehicle()


## Arrêté : fondu, puis on ressort du commissariat sans ses armes.
func _arrested(delta: float) -> void:
	_busted += delta
	player.stun_time = maxf(player.stun_time, 0.2)
	if _busted > 1.2:
		hud.blackout(true)
	if _busted > 3.0:
		_busted = -1.0
		var st: Dictionary = ZONE.police_station
		var had := player.weapons.size() > 1
		if had:
			# Les armes partent à la consigne (on peut les racheter un temps), avec les anciennes.
			var held: Array = impound.get("weapons", []).duplicate()
			var ammo: Dictionary = impound.get("ammo", {}).duplicate()
			for w: String in player.weapons:
				if w != "fists" and not held.has(w):
					held.append(w)
				if player.ammo.has(w):
					ammo[w] = int(ammo.get(w, 0)) + int(player.ammo[w])
			impound = {"weapons": held, "ammo": ammo, "time": RULES.IMPOUND_TIME}
		player.confiscate()
		# Le butin est saisi, le masque aussi.
		var lost := player.drop_loot()
		if lost > 0:
			hud.toast("La police a saisi ton butin (%d €)." % lost, 4.0)
		player.set_mask(false)
		_wake_at(st)
		hud.toast("Arrêté. %s%s" % [st.name, " : armes à la consigne (guichet)." if had else "."], 4.0)
		_save()


# ————————————————————————— Boutique —————————————————————————

func _open_shop(keeper: Npc) -> void:
	keeper.facing = (player.pos2 - keeper.pos2).angle()
	match String(keeper.get_meta("shop")):
		"impound":
			if impound.is_empty():
				keeper.say("Rien à la consigne à ton nom.", 2.5, true)
				return
			shop.open("Consigne du commissariat", player, "impound", impound)
		"clothes":
			player.keep_worn()
			clothes.open(keeper.get_meta("shop_name"), player)
			_fitting()
			return
		"salon":
			clothes.open_salon(keeper.get_meta("shop_name"), player)
			_fitting()
			return
		_:
			shop.open(keeper.get_meta("shop_name"), player)
	get_tree().paused = true


## Le menu d'essayage est ouvert : jeu en pause, rien par-dessus (on veut voir le personnage).
func _fitting() -> void:
	_new_outfit = false
	hud.set_help("")
	hud.set_prompt("")
	get_tree().paused = true


## Se changer n'importe où, avec les vêtements qu'on possède (étape 23). La police n'est pas trompée :
## seuls un achat ou un passage chez le coiffeur font perdre une étoile.
func _open_wardrobe(title: String) -> void:
	if not player.alive or player.stun_time > 0 or menu.is_open or shop.is_open or clothes.is_open:
		return
	if player.driven and absf(player.driven.speed) > 0.5:
		hud.toast("Arrête-toi d'abord pour te changer.", 2.0)
		return
	player.keep_worn()
	clothes.open(title, player, player.wardrobe)
	_fitting()


func _open_face(create: bool) -> void:
	if not player.alive or player.stun_time > 0:
		return
	clothes.open_face(player, create)
	_fitting()


## Racheter une arme confisquée (30 % du prix, munitions rendues).
func _reclaim(id: String) -> void:
	var price := ShopMenu.reclaim_price(id)
	if player.money < price or not impound.get("weapons", []).has(id):
		return
	player.money -= price
	player.give_weapon(id, int(impound.ammo.get(id, 0)))
	impound.weapons.erase(id)
	impound.ammo.erase(id)
	if impound.weapons.is_empty():
		impound = {}
		shop.impound = {}
	sound.play("buy")
	shop.refresh(player)
	_save()


func _bought_clothes(look: Dictionary, price: int) -> void:
	for item: Array in clothes.bought_items:
		if not player.wardrobe.has(item):
			player.wardrobe.append(item.duplicate())
	player.money -= price
	player.set_look(look)
	_new_outfit = true
	sound.play("buy")
	_save()


## Sortie de la cabine : on remet ce qu'on a payé. Recherché mais hors de vue de la police, une
## nouvelle tenue fait perdre une étoile (décision du porteur).
func _close_clothes() -> void:
	clothes.close()
	var had_mask := player.has_mask()
	player.set_look(clothes.result())
	player.set_mask(player.mask_on)
	if player.has_mask() and not had_mask:
		hud.toast("Masque dans la poche : %s pour le mettre ou l'enlever." % ("M" if Controls.last_device != "gamepad" else Controls.pad("horn")), 4.0)
	get_tree().paused = false
	if _new_outfit and police.stars > 0 and not police.seen:
		police.drop_star()
		hud.toast("Nouvelle allure : la police cherche quelqu'un d'autre. Une étoile de moins.", 3.5)
	_new_outfit = false
	_save()


# ————————————————————————— Le studio (étape 19) —————————————————————————

## Porte, pancarte « À vendre » et porte du garage selon que le studio est acheté.
func _sync_home() -> void:
	if not home.enabled():
		return
	world.set_door(home.key(), home.owned)
	_shop_doors.locked[home.def.id] = not home.owned
	if _for_sale == null:
		var it: Dictionary = home.it
		var out := ShopLife.outward(home.def)
		var along := out.orthogonal()
		var p: Vector2 = it.door_outside - out * 0.3 + along * 1.4
		_for_sale = Label3D.new()
		_for_sale.text = "À VENDRE\n%s €" % _thousands(int(home.def.price))
		_for_sale.font_size = 72
		_for_sale.pixel_size = 0.006
		_for_sale.modulate = Color("#c0392b")
		_for_sale.outline_size = 14
		_for_sale.outline_modulate = Color("#fbf6ec")
		# Toujours tourné vers la caméra (on la fait pivoter) : lisible de partout dans la rue.
		_for_sale.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_for_sale.position = Vector3(p.x, world.relief_at(it.door_outside) + 2.6, p.y)
		add_child(_for_sale)
	_for_sale.visible = not home.owned


static func _thousands(n: int) -> String:
	return ("%d %03d" % [n / 1000, n % 1000]) if n >= 1000 else str(n)


## L'action possible chez soi (ou devant la porte) : [mot, texte] ; [] si rien.
func _home_context() -> Array:
	if not home.enabled() or player.vehicle:
		return []
	if not home.owned:
		if player.pos2.distance_to(home.it.door_outside) < 2.2:
			return ["Acheter", "Acheter le studio (%s €)" % _thousands(int(home.def.price))]
		return []
	match home.furniture_at(player.pos2):
		"bed":
			return ["Dormir", "Dormir jusqu'à %d h" % int(fposmod(clock.hour + Home.sleep_hours(clock.hour), 24.0))]
		"wardrobe":
			return ["Se changer", "Ouvrir l'armoire (tes vêtements)"]
		"safe":
			return ["Coffre", "Ouvrir le coffre-fort (armes, butin)"]
	return []


func _home_action() -> void:
	if not home.owned:
		var why := home.buy(player)
		if why != "":
			hud.toast("Le studio coûte %s €. %s" % [_thousands(int(home.def.price)), why], 3.0)
			return
		sound.play("buy")
		_sync_home()
		hud.toast("Le studio est à toi : lit, armoire, coffre-fort et place de garage.", 4.0)
		_save()
		return
	match home.furniture_at(player.pos2):
		"bed":
			_sleep()
		"wardrobe":
			_open_wardrobe("Ton armoire")
		"safe":
			shop.open("Coffre-fort", player, "safe", home.stash)
			get_tree().paused = true


## Ranger ou reprendre une arme ou le butin (coffre-fort).
func _stash(id: String, store: bool) -> void:
	if id == "loot":
		if store:
			home.store_loot(player)
		else:
			var got := home.take_loot(player)
			if home.stash_loot() > 0 and got > 0:
				hud.toast("Ton sac est plein : le reste attend dans le coffre.", 2.5)
	elif store:
		home.store_weapon(player, id)
	else:
		home.take_weapon(player, id)
	shop.impound = home.stash
	shop.refresh(player)
	_save()


## Dormir : le temps passe jusqu'au matin (7 h) ou au soir (20 h), la santé revient, la police
## perd ta trace si elle ne te voit pas, la voiture du garage est réparée.
func _sleep() -> void:
	if police.stars > 0 and police.seen:
		hud.toast("Impossible de dormir : la police est sur tes talons.", 2.5)
		return
	var hours := Home.sleep_hours(clock.hour)
	hud.blackout(true)
	get_tree().paused = true
	await get_tree().create_timer(1.0, true).timeout
	clock.hour = fposmod(clock.hour + hours, 24.0)
	_pass_time(hours / 24.0 * RULES.DAY_LENGTH)
	player.health = RULES.PLAYER_HEALTH
	if police.stars > 0:
		police.clear()
	for v in vehicles.duplicate():
		if v.kind == "home" and home.bay().has_point(v.pos2):
			_repair(v)
	_daytime()
	get_tree().paused = false
	hud.blackout(false)
	hud.toast("Tu as dormi jusqu'à %d h. En pleine forme." % int(round(clock.hour)), 3.0)
	_save()


## Le temps passe d'un coup (sommeil) : caisses, coffres, garage, contacts et consigne.
func _pass_time(seconds: float) -> void:
	for waits: Dictionary in [robbery.cooldowns, heists.cooldowns, jobs.waits]:
		for id in waits.keys():
			waits[id] = float(waits[id]) - seconds
			if waits[id] <= 0.0:
				waits.erase(id)
	chop.update(seconds)
	if not impound.is_empty():
		impound.time = float(impound.time) - seconds
		if impound.time <= 0.0:
			impound = {}
			hud.toast("La consigne a détruit tes armes confisquées.", 3.0)


## Remet une voiture à neuf (au garage) : une voiture neuve, à la même place, de la même couleur.
func _repair(v: Vehicle) -> void:
	var def := {"id": v.id, "name": v.label, "kind": v.kind, "color": "#" + v.color.to_html(false),
		"x": v.pos2.x, "y": v.pos2.y, "heading": rad_to_deg(v.heading), "style": v.style}
	_remove_vehicle(v)
	_add_vehicle(def)


## Descendu de voiture : sur la place du studio, elle est gardée (une seule à la fois).
func _park_at_home(v: Vehicle) -> void:
	if home.in_bay(v):
		if v.kind != "home":
			for o in vehicles:
				if o != v and o.kind == "home":
					o.kind = "extra"
			v.kind = "home"
			if police.known_car == v:
				police.known_car = null
			hud.toast("%s est garée chez toi : elle t'attendra." % v.label.capitalize(), 3.0)
	elif v.kind == "home":
		v.kind = "extra"


func _close_shop() -> void:
	shop.close()
	if shop.mode == "safe":
		hud.toast(_weapon_text(), 1.2)
	get_tree().paused = false


func _buy(id: String, ammo: bool) -> void:
	var w: Dictionary = WEAPONS[id]
	var price: int = w.ammo_price if ammo else w.price
	if player.money < price:
		return
	player.money -= price
	if ammo:
		player.ammo[id] = int(player.ammo.get(id, 0)) + int(w.ammo_pack)
	else:
		player.give_weapon(id, int(w.get("ammo_start", 0)))
		player.weapon = id
	sound.play("buy")
	shop.refresh(player)
	_save()


func _nearest_free_vehicle() -> Vehicle:
	var best: Vehicle = null
	var bd := ENTER_RANGE
	for v in vehicles:
		if v.occupied or v.wrecked or not v.driver.is_empty() or v is Boat:
			continue
		var d := v.reach(player.pos2)
		if d < bd:
			bd = d
			best = v
	return best


## Une voiture conduite par un habitant, assez lente et assez proche pour en sortir le conducteur.
func _nearest_jackable() -> Vehicle:
	var best: Vehicle = null
	var bd := ENTER_RANGE
	for v in vehicles:
		if v.driver.is_empty() or v.police or v is Boat or absf(v.speed) > JACK_SPEED:
			continue
		var d := v.reach(player.pos2)
		if d < bd:
			bd = d
			best = v
	return best


## Ce que ferait le bouton d'action maintenant : [libellé court, phrase] ou [].
func _context() -> Array:
	if _can_sell():
		return ["Vendre", "Vendre %s (%d €)" % [player.vehicle.label, chop.price(player.vehicle)]]
	if player.riding:
		var aboard := _bus_context()
		return [aboard[0], aboard[1]] if not aboard.is_empty() else []
	var ours := harbor_side.context()
	if not ours.is_empty():
		return ours
	if harbor_side.busy():
		return []
	ours = farm_side.context()
	if not ours.is_empty():
		return ours
	if player.vehicle:
		var fork := _fork_context()
		if not fork.is_empty():
			return fork
		if home.in_bay(player.vehicle) and player.vehicle.kind != "home":
			return ["Garer", "Garer %s au garage" % player.vehicle.label]
		return ["Descendre", "Descendre " + player.vehicle.of_label()]
	var free := _nearest_free_vehicle()
	if free and free.kind == "rental":
		return ["Louer", "Louer %s (%d €)" % [free.label, rentals.price(free)]]
	if free:
		return ["Monter", ("Monter sur " if free.two_wheels or free.style in ["chariot", "tracteur"] else "Monter dans ") + free.label]
	var bus := _bus_context()
	if not bus.is_empty():
		return [bus[0], bus[1]]
	var jack := _nearest_jackable()
	if jack:
		return ["Voler", "Voler le " + ("bus" if jack.style == "bus" else "chariot") if jack.style in ["bus", "chariot"] else "Voler la voiture"]
	if not robbery.active.is_empty():
		return []
	var hm := _home_context()
	if not hm.is_empty():
		return hm
	var hc := heists.context(player, _interior)
	if not hc.is_empty():
		return [hc[0], hc[1]]
	var robbed := _robbable_keeper()
	if robbed:
		return ["Braquer", "Braquer " + robbed.person_name]
	var n := npcs.nearest_talkable(player.pos2)
	if n and n.has_meta("fence"):
		return ["Receleur", "Parler à %s (butin, outils)" % n.person_name]
	if n:
		if n.has_meta("shop"):
			match String(n.get_meta("shop")):
				"impound": return ["Consigne", "Consigne : reprendre tes armes"]
				"clothes": return ["Essayer", "Essayer des vêtements"]
				"salon": return ["Coiffeur", "S'asseoir dans le fauteuil (coupe, couleur, barbe)"]
			return ["Acheter", "Acheter chez " + n.person_name]
		var named := n.state == Npc.State.FIXED or n.has_meta("talk_lines")
		return ["Parler", "Parler à " + n.person_name if named else "Parler"]
	return []


func _do_action() -> void:
	if _can_sell():
		_sell_car()
		return
	if player.riding:
		_bus_action()
		return
	if harbor_side.action():
		return
	if farm_side.action():
		return
	if player.vehicle:
		if not _fork_context().is_empty():
			_fork_action()
			return
		_exit_vehicle()
		return
	var v := _nearest_free_vehicle()
	if v and v.kind == "rental":
		var cost := rentals.price(v)
		if player.money < cost:
			hud.toast("Il te faut %d € pour louer %s." % [cost, v.label])
			return
		player.money -= cost
		rentals.rent(v)
		sound.play("buy")
		_enter(v)
		return
	if v and v.kind == "parked":
		# Voiture garée : on force la portière (parfois l'alarme se déclenche).
		parked.release(v)
		police.crime("break_in", v.pos2)
		if randf() < RULES.CAR_ALARM_CHANCE:
			v.say("BIIP ! BIIP ! BIIP !", 3.0)
			sound.honk()
			npcs.alarm(v.pos2, 24.0, NpcManager.LINES.witness)
		_enter(v)
		return
	if v:
		_enter(v)
		return
	if not _bus_context().is_empty():
		_bus_action()
		return
	var j := _nearest_jackable()
	if j:
		# On ouvre la portière et on sort le conducteur : il tombe, puis s'enfuit en criant.
		j.speed = 0.0
		var victim := npcs.add_driver(_door_spot(j), j.driver, player.pos2, NpcManager.LINES.robbed, true)
		police.crime("carjack", j.pos2, victim)
		npcs.alarm(j.pos2, 18.0, NpcManager.LINES.witness)
		traffic.release(j)
		port.release(j)
		_enter(j)
		return
	if not robbery.active.is_empty():
		return
	if not _home_context().is_empty():
		_home_action()
		return
	if not heists.context(player, _interior).is_empty():
		for e in heists.act(player, _interior):
			_heist_event(e)
		return
	var robbed := _robbable_keeper()
	if robbed:
		robbed.facing = (player.pos2 - robbed.pos2).angle()
		robbery.start(_interior, robbed)
		return
	var n := npcs.nearest_talkable(player.pos2)
	if n and n.has_meta("fence"):
		_open_fence(n)
	elif n and n.has_meta("shop"):
		_open_shop(n)
	elif n and n.has_meta("contact"):
		_talk_contact(n)
	elif n:
		npcs.talk_to(n, player.pos2)


func _enter(v: Vehicle, save_now := true) -> void:
	if v.police and save_now and not v.has_meta("stolen"):
		v.set_meta("stolen", true)
		police.vehicle_taken(v)
		police.crime("steal_police", v.pos2)
	v.kind = "extra" if v.kind == "police" else v.kind
	harbor_side.smuggling.board(player, v)
	v.open_door(0, true)
	player.vehicle = v
	v.occupied = true
	v.fallen = false
	player.collision_layer = 0
	player.collision_mask = 0
	if save_now:
		_save()


## Où descendre d'une voiture : côté conducteur si possible.
func _door_spot(v: Vehicle) -> Vector2:
	if v is Boat:
		var shore := harbor_side.shore_spot(v)
		return shore if shore != Vector2.INF else harbor_side.last_land
	var left := v.left_side()
	var side: float = v.spec.width / 2.0 + 0.85
	var ends: float = v.spec.length / 2.0 + 1.1
	# Un bus : à hauteur de la portière, tout devant.
	var door := v.pos2 + v.forward * maxf(0.0, v.spec.length / 2.0 - 2.35) * 1.4
	var spots := [door + left * side, door - left * side, v.pos2 + v.forward * ends, v.pos2 - v.forward * ends]
	for s: Vector2 in spots:
		if not world.blocked(s, 0.4):
			return s
	return spots[0]


## Garde peu de voitures abandonnées : les plus lointaines, hors de la vue, disparaissent.
func _trim_extras() -> void:
	var extras := vehicles.filter(func(v): return v.kind == "extra" and v != player.vehicle)
	if extras.size() <= MAX_EXTRA:
		return
	extras.sort_custom(func(a, b): return a.pos2.distance_to(player.pos2) > b.pos2.distance_to(player.pos2))
	if extras[0].pos2.distance_to(player.pos2) > Traffic.SPAWN_AWAY:
		_remove_vehicle(extras[0])


func _exit_vehicle() -> void:
	if player.riding:
		_leave_bus()
		return
	var v := player.vehicle
	var free := _door_spot(v)
	player.vehicle = null
	v.occupied = false
	# On laisse la portière ouverte derrière soi.
	v.open_door(0)
	if v.two_wheels:
		# Pas de béquille en libre-service : rangé à une station il reste debout, sinon il tombe.
		if rentals.dock(v, vehicles).is_empty():
			v.fallen = true
		else:
			hud.toast("Tu as rendu %s à la station." % v.label)
	player.pos2 = free
	player.facing = (free - v.pos2).angle()
	player.collision_layer = Player.LAYER
	player.collision_mask = 1 | Vehicle.LAYER | StreetProps.STATIC_LAYER
	_park_at_home(v)
	_save()


# ————————————————————————— Le bus (étape 22) —————————————————————————

## Ce qu'on peut faire avec le bus : [libellé court, phrase, quoi] ou [].
func _bus_context() -> Array:
	if player.riding:
		var b := line.player_bus()
		if b.is_empty():
			return []
		var name: String = line.next_stop(b).name
		if b.phase == "stop":
			return ["Descendre", "Descendre : %s" % name, "off"]
		var pick := ""
		if Controls.last_device != "touch":
			pick = "   ·   %s Choisir un arrêt" % ("(%s)" % Controls.pad("attack") if Controls.last_device == "gamepad" else "F ·")
		return ["Arrêt", ("Arrêt demandé : %s" if b.asked else "Demander l'arrêt : %s") % name + pick, "ask"]
	if player.vehicle or _interior != null:
		return []
	# Une arme en main, ce n'est plus pour prendre le bus.
	if not line.boardable(player.pos2).is_empty() and player.weapon == "fists" and police.stars == 0:
		return ["Bus", "Prendre le bus (%d €)" % RULES.BUS_FARE, "board"]
	var st := line.stop_at(player.pos2, 3.4)
	if not st.is_empty() and player.weapon == "fists" and police.stars == 0 and float(line.next_bus(st).time) > 14.0:
		return ["Attendre", "Attendre le bus", "wait"]
	return []


func _bus_status() -> String:
	if player.riding:
		var b := line.player_bus()
		return "" if b.is_empty() else "Ligne 7 · %s : %s" % ["arrêt" if b.phase == "stop" else "prochain arrêt", line.next_stop(b).name]
	if _interior != null or player.loot_total() > 0 or player.mask_on:
		return ""
	var st := line.stop_at(player.pos2)
	if st.is_empty():
		return ""
	var t: float = line.next_bus(st).time
	return "%s · bus 7 %s" % [st.name, "à l'arrêt" if t < 1.0 else ("dans %d s" % ceili(t))]


func _bus_action() -> void:
	var ctx := _bus_context()
	if ctx.is_empty():
		return
	match String(ctx[2]):
		"off":
			_leave_bus()
		"ask":
			var b := line.player_bus()
			b.asked = not b.asked
			if b.asked:
				city_audio.play("bus_bell", -8.0)
		"board":
			_board_bus(line.boardable(player.pos2))
		"wait":
			_wait_bus()


func _board_bus(b: Dictionary) -> void:
	if player.money < RULES.BUS_FARE:
		hud.toast("Il te faut %d € pour le ticket." % RULES.BUS_FARE)
		return
	if not line.board(b, player.look):
		hud.toast("Le bus est plein.")
		return
	player.money -= RULES.BUS_FARE
	sound.play("buy")
	_sit_in(b.v)
	_save()


func _sit_in(v: Vehicle) -> void:
	player.vehicle = v
	player.riding = true
	player.vel2 = Vector2.ZERO
	player.collision_layer = 0
	player.collision_mask = 0


## Descend du bus côté trottoir (où qu'il soit : arrêt, panne, vol).
func _leave_bus() -> void:
	var v := player.vehicle
	var side := -v.left_side() * (float(v.spec.width) / 2.0 + 0.85)
	var spot := v.pos2 + v.forward * BusLine.MID_DOOR + side
	for along: float in [BusLine.MID_DOOR, BusLine.FRONT_DOOR, -1.5]:
		if not world.blocked(v.pos2 + v.forward * along + side, 0.4):
			spot = v.pos2 + v.forward * along + side
			break
	line.leave()
	player.vehicle = null
	player.pos2 = spot
	player.facing = side.angle()
	player.collision_layer = Player.LAYER
	player.collision_mask = 1 | Vehicle.LAYER | StreetProps.STATIC_LAYER
	_save()


func _bus_event(e: Dictionary) -> void:
	var v: Vehicle = e.v
	match e.kind:
		"doors":
			var d := v.pos2.distance_to(player.pos2)
			if d < 40.0:
				city_audio.play("bus_door", -8.0 - d * 0.5)
		"stop":
			hud.toast(line.next_stop(e.bus).name, 2.0)
		"off":
			_leave_bus()
		"lost":
			_leave_bus()
			hud.toast("Terminus : le bus ne va pas plus loin.", 2.5)


func _open_bus_map() -> void:
	var b := line.player_bus()
	if b.is_empty():
		return
	shop.open("Ligne 7", player, "bus", {"stops": line.ahead_of(b)})
	get_tree().paused = true


## Trajet rapide : écran noir, le temps du trajet passe, on arrive juste avant l'arrêt choisi.
func _ride_to(index: int) -> void:
	_close_shop()
	var b := line.player_bus()
	if b.is_empty() or not player.riding:
		return
	hud.blackout(true)
	get_tree().paused = true
	await get_tree().create_timer(1.0, true).timeout
	var st: Dictionary = line.stops[b.way][index]
	var before := line.wait_time(b, index)
	if line.ride_to(b, index):
		_sit_in(b.v)
		player.pos2 = b.v.pos2
	else:
		# Pas la place de poser le bus : on se retrouve à l'arrêt.
		line.leave()
		player.vehicle = null
		player.pos2 = BusLine.door_point(st, 0.8, 1.2)
		player.collision_layer = Player.LAYER
		player.collision_mask = 1 | Vehicle.LAYER | StreetProps.STATIC_LAYER
	_skip(before)
	_decor.build_around(player.pos2)
	npcs.gather(player.pos2)
	line.settle(player.pos2)
	traffic.fill(vehicles, player.pos2, true)
	camera.snap(player.pos2)
	get_tree().paused = false
	hud.blackout(false)
	_save()


## À l'arrêt : on laisse passer le temps jusqu'au prochain bus.
func _wait_bus() -> void:
	var st := line.stop_at(player.pos2)
	if st.is_empty():
		return
	hud.blackout(true)
	get_tree().paused = true
	await get_tree().create_timer(0.9, true).timeout
	_skip(line.wait_at(st, player.pos2))
	get_tree().paused = false
	hud.blackout(false)


## Des secondes de jeu passent d'un coup : heure, attentes des commerces, boulot en cours.
func _skip(seconds: float) -> void:
	clock.advance(seconds)
	_pass_time(seconds)
	for e in jobs.update(seconds, player.pos2):
		_job_event(e)
	_daytime()


func _ground_at(p: Vector2) -> float:
	return world.ground_at(p)


# ————————————————————————— Affichage —————————————————————————

## Temps de construction du décor par image (microsecondes) : le détail des carreaux proches.
const DECOR_BUDGET := 5000


func _process(delta: float) -> void:
	var car := player.vehicle
	# On construit d'abord là où l'on va (un peu devant le joueur).
	var ahead := (car.forward * car.speed if car else player.vel2) * 2.0
	_decor.update(player.pos2 + ahead, DECOR_BUDGET)
	_decor.update_signals(world.signals)
	_street_view.update(player.pos2)
	birds.update(get_process_delta_time(), player.pos2, vehicles, clock.darkness() < 0.5 and weather.rain < 0.3)
	_birds_view.update()
	_heist_view.update(player.pos2, delta)
	_smuggling_view.update(player)
	_country_view.update(delta, player)
	_port_view.update(delta, player.pos2)
	var walkers: Array[Vector2] = []
	for n in npcs.npcs:
		if n.visible and n.alive and n.state != Npc.State.FIXED and n.pos2.distance_to(player.pos2) < ShopDoors.NEAR:
			walkers.append(n.pos2)
	_shop_doors.update(delta, player.pos2, player.vehicle == null, walkers)
	if _shop_doors.sound != "":
		city_audio.play(_shop_doors.sound, -8.0, randf_range(0.95, 1.05))
	_skids.update(vehicles)
	player.model.visible = car == null and port.cab.is_empty()
	if not is_nan(player.deck_y):
		player.model.position.y = player.deck_y + 0.05
	else:
		player.model.position.y = lerpf(player.model.position.y, _ground_at(player.pos2) + 0.05, minf(1.0, delta * 20)) if player.air <= 0.0 else _ground_at(player.pos2) + 0.05 + player.air
	player.model.set_weapon(player.weapon)
	if not menu.is_open and not shop.is_open:
		var fall := 0.0 if player.alive else minf(1.0, player.down_time * 4.0)
		if player.stun_time > 0 and _busted < 0:
			fall = maxf(fall, 0.85)
		if player.air > 0.0 or absf(player.tumble) > 0.01:
			fall = maxf(fall, 0.85)
		player.model.animate(player.speed(), delta, fall, 0.0, false, player.tumble)
	var police_gun := "pistol" if police.stars >= Police.RULES.POLICE_GUN_FROM else "taser"
	for n in npcs.npcs:
		n.model.position.y = n.ground(world) + 0.05 + n.air
		if n.police:
			n.model.set_weapon(police_gun if n.state == Npc.State.CHASE else "")
	for v in vehicles:
		v.model.set_driver(v.driver if not v.driver.is_empty() else (player.look if v == player.driven else {}))
		v.model.sync(v, delta)
		if v is Boat:
			v.model.position.y = Terrain.WATER
			continue
		# Une voiture immobile garde le sol et la pente déjà calculés.
		if v.pos2.distance_squared_to(v.get_meta("ground_pos", Vector2.INF)) > 0.0009:
			v.set_meta("ground_pos", v.pos2)
			v.set_meta("ground_y", _ground_at(v.pos2))
			v.set_meta("slope", world.terrain.slope(v.pos2) if world.is_curved(v.pos2) else Vector2.ZERO)
		var g: float = v.get_meta("ground_y")
		var last_g: float = v.get_meta("ground", g)
		v.set_meta("ground", g)
		v.model.kick(g - last_g, v.speed)
		# Sur une pente, la voiture penche avec la rue (avant/arrière, et un peu de côté).
		var sl: Vector2 = v.get_meta("slope")
		var fwd: Vector2 = v.forward
		var pitch := atan(sl.dot(fwd))
		var roll := atan(sl.dot(Vector2(-fwd.y, fwd.x)))
		var slope_roll: float = lerpf(v.get_meta("slope_roll", 0.0), -roll, minf(1.0, delta * 10))
		v.set_meta("slope_roll", slope_roll)
		v.model.rotation.z = lerpf(v.model.rotation.z, pitch, minf(1.0, delta * 10))
		v.model.rotation.x = slope_roll + v.roll
		# Tonneau : la caisse pivote sur son bord qui touche le sol (puis sur son toit).
		var lift := 0.0
		var side := 0.0
		if v.roll != 0.0:
			var ze: float = signf(v.roll) * v.spec.width / 2.0
			var a := absf(v.roll)
			lift = absf(ze) * sin(a) + smoothstep(PI / 2.0, PI, a) * 1.45
			side = ze * (1.0 - cos(a))
		v.model.position.y = lerpf(v.model.position.y - float(v.get_meta("lift", 0.0)), g, minf(1.0, delta * 12)) + lift
		v.set_meta("lift", lift)
		v.model.position.z = side

	# Intérieurs : le toit et la façade s'effacent quand on est dedans.
	# Ils s'effacent aussi quand la boutique cache la rue du joueur (les maisons, elles, s'abaissent).
	for k in _decor.interiors.size():
		var iv: Dictionary = _decor.interiors[k]
		var aside: bool = _interior != iv.interior and _decor.sink.shop_hides(k)
		var target := 0.0 if aside or (_interior != null and _interior == iv.interior) else 1.0
		iv.opacity = lerpf(iv.opacity, target, minf(1.0, delta * 8))
		for m: StandardMaterial3D in iv.mats:
			m.albedo_color.a = iv.opacity
		var label: Label3D = iv.fade.get_meta("label") if iv.fade.has_meta("label") else null
		if label:
			label.modulate.a = iv.opacity
		iv.fade.visible = iv.opacity > 0.03
		# Murs qui cachent la salle à la caméra : presque transparents quand on est dedans.
		var back := -camera.forward2()
		for w: Dictionary in iv.walls:
			var wt := 0.12 if target == 0.0 and (aside or (w.out as Vector2).dot(back) > 0.3) else 1.0
			w.opacity = lerpf(w.opacity, wt, minf(1.0, delta * 8))
			(w.mat as StandardMaterial3D).albedo_color.a = w.opacity

	_sky.apply(clock.darkness(), clock.hour)
	var flash := _weather_view.update(delta, camera.focus, world.relief_at(camera.focus), weather, _interior != null)
	_sky.weather(weather.clouds, weather.rain, weather.wet, weather.wind, flash)
	# Reflets de la carrosserie et des yeux : le ciel du moment.
	CharacterModel.set_sky(_env.background_color)
	VehicleModel.set_sky(_env.background_color)
	if _weather_view.struck:
		city_audio.thunder_after(randf_range(0.5, 2.5))
	city_audio.rain = weather.rain
	city_audio.wind = weather.wind
	city_audio.wet = weather.wet
	hud.set_clock(clock.text() + ("" if weather.kind == "clear" else " · " + String(Weather.NAMES[weather.kind])), clock.is_night())
	for wm in _decor.waters:
		wm.position.y = -0.55 + sin(_time * 1.2) * 0.04

	var vel := car.forward * car.speed if car else player.vel2
	var mode := "car" if car else ("inside" if _interior != null else "foot")
	if _interior != null and _interior.def.has("hangar"):
		mode = "hall"
	var eye := player.pos2
	var eye_h := world.relief_at(player.pos2)
	if car is Boat:
		mode = "boat"
		vel = (car as Boat).drift
		eye_h = Terrain.WATER
	elif not port.cab.is_empty():
		mode = "crane"
		eye = port.cab_hook()
		vel = Vector2.ZERO
		eye_h = 1.5
	elif not is_nan(player.deck_y):
		eye_h = player.deck_y
	_shake = maxf(0.0, _shake - delta * 1.5)
	if not (menu.is_open or shop.is_open or clothes.is_open):
		# Vers la droite : on regarde plus à droite (la vue pivote dans le sens des aiguilles d'une montre).
		camera.turn(-Controls.cam_turn(), delta)
		if Controls.just("cam_reset"):
			camera.recenter()
	camera.follow(eye, vel, mode, maxf(car.impact if car else 0.0, _shake), delta, eye_h)
	_decor.update_cutaway(eye, eye_h, vel, camera.position, mode, delta)

	# Interface
	var ctx := [] if (menu.is_open or shop.is_open or clothes.is_open or not player.alive) else _context()
	var prompt := ""
	if not ctx.is_empty() and Controls.last_device != "touch":
		prompt = ("(%s) " % Controls.pad("action") if Controls.last_device == "gamepad" else "E · ") + ctx[1]
	hud.set_prompt(prompt)
	touch.action_label = ctx[0] if not ctx.is_empty() else ""
	touch.driving = player.driven != null
	_update_help()
	hud.begin_bubbles()
	for n in npcs.npcs:
		if n.bubble_text == "":
			continue
		var h := (1.0 if n.fall > 0.5 else 1.75) * float(n.look.get("scale", 1.0)) * CharacterModel.SCALE + 0.25
		hud.bubble(camera, n.position + Vector3(0, h, 0), n.bubble_text, n.bubble_text.ends_with("!"))
	if car and _horn_bubble > 0:
		hud.bubble(camera, car.position + Vector3(0, 2.6, 0), "Tuut tuut !", true)
	for v in vehicles:
		if v.bubble_text != "":
			hud.bubble(camera, v.position + Vector3(0, 2.6, 0), v.bubble_text, true)
	hud.end_bubbles()
	hud.set_stats(player.health, player.money, _weapon_text())
	touch.weapon_label = WEAPONS[player.weapon].name
	if _busted >= 0:
		hud.set_status("Arrêté !", true)
	elif police.arrest > 0:
		hud.set_status("La police t'arrête ! Fuis !", true)
	elif not heists.progress().is_empty():
		var pr := heists.progress()
		hud.set_status("%s %d %%" % [pr[0], int(pr[1] * 100.0)])
	elif farm_side.truffles.progress() >= 0.0 or not farm_side.truffles.dog.is_empty() and farm_side.truffles.dog.state == "chase":
		hud.set_status(farm_side.status()[0], farm_side.status()[1])
	elif not harbor_side.smuggling.work.is_empty():
		hud.set_status(harbor_side.status()[0])
	elif _heist_status() != "":
		hud.set_status(_heist_status(), true)
	elif not robbery.active.is_empty():
		hud.set_status("Braquage : %d €%s" % [robbery.active.taken, "  ·  alarme !" if robbery.active.alarm else ""], robbery.active.alarm)
	elif player.stun_time > 0 and _busted < 0:
		hud.set_status("Paralysé par le taser !" if player.stunned_by == "taser" else "À terre…", true)
	elif not jobs.active.is_empty() and not (car and car.health < Vehicle.SMOKE_AT):
		hud.set_status("Boulot : %s · %d s" % [_job_title(), ceili(jobs.active.time_left)], jobs.active.time_left < 10)
	elif not harbor_side.status().is_empty():
		var hs := harbor_side.status()
		hud.set_status(hs[0], hs[1])
	elif not farm_side.status().is_empty():
		hud.set_status(farm_side.status()[0], farm_side.status()[1])
	elif player.riding or (car == null and _bus_status() != ""):
		hud.set_status(_bus_status())
	elif car:
		hud.set_status("En panne" if car.wrecked else "État %s : %d %%" % [car.of_label(), ceili(car.health)], car.health < Vehicle.SMOKE_AT)
	elif player.loot_total() > 0:
		hud.set_status("Sac : %d € à écouler%s" % [player.loot_total(), " · masqué" if player.mask_on else ""])
	elif player.mask_on:
		hud.set_status("Masqué")
	else:
		hud.set_status("")
	hud.set_wanted(police.stars, police.stars > 0 and not police.seen)
	_job_markers()
	_update_minimap()
	var siren_d := INF
	for u in police.units:
		if is_instance_valid(u.v) and (u.v as Vehicle).siren:
			siren_d = minf(siren_d, (u.v as Vehicle).pos2.distance_to(player.pos2))
	sound.siren(siren_d)
	city_audio.update(delta, player, camera.yaw, vehicles, clock.darkness(), _interior != null)
	_auto_quality(delta)


func _update_help() -> void:
	var special := harbor_side.help(Controls.last_device == "gamepad") if harbor_side and Controls.last_device != "touch" else ""
	if special == "" and farm_side and Controls.last_device != "touch":
		special = farm_side.help(Controls.last_device == "gamepad")
	if special != "":
		hud.set_help(special)
		return
	match Controls.last_device:
		"touch":
			hud.set_help("")
		"gamepad":
			var p := func(k: String) -> String: return Controls.pad(k)
			hud.set_help("Stick gauche : marcher / diriger · %s : courir · %s : action · %s ou %s : frapper / tirer · %s / %s : arme · %s : masque · %s : tenue\nStick droit : tourner la vue (clic : nord) · En voiture : %s accélérer · %s freiner · %s frein à main · %s klaxon · %s : menu" % [
				p.call("run"), p.call("action"), p.call("attack"), p.call("rt"), p.call("lb"), p.call("rb"), p.call("horn"), p.call("outfit"),
				p.call("rt"), p.call("lt"), p.call("handbrake"), p.call("horn"), p.call("menu")])
		_:
			hud.set_help("ZQSD / WASD / flèches : marcher · Maj : courir · E : action · Espace ou F : frapper / tirer · Tab ou 1-6 : arme · M : masque · V : tenue\nJ / L ou clic droit : tourner la vue · K : nord · En voiture : Espace frein à main · H klaxon · Échap : menu")


# ————————————————————————— Qualité graphique —————————————————————————

func _on_quality(level: int) -> void:
	_quality_auto = level < 0
	if level >= 0:
		_set_quality(level)


func _set_quality(level: int) -> void:
	_quality = level
	# Qualité basse : on retire l'herbe en touffes (beaucoup de petits triangles).
	_decor.grass_visible = level > 0
	for g in _decor.grass_meshes:
		g.visible = level > 0
	_tilt.visible = level > 0
	(_tilt.material as ShaderMaterial).set_shader_parameter("strength", 1.0 if level == 2 else 0.75)
	# Pas de rendu en résolution réduite : en mode Compatibility il délave les couleurs.
	RenderingServer.directional_shadow_atlas_set_size(2048 if level == 2 else 1024, true)
	_sun.shadow_blur = 1.5 if level > 0 else 0.5
	_env.glow_enabled = level > 0


## Baisse la qualité si l'appareil peine (jamais l'inverse en cours de partie).
func _auto_quality(delta: float) -> void:
	if not _quality_auto or _quality == 0 or menu.is_open:
		return
	if _perf.warm > 0:
		_perf.warm -= delta
		return
	_perf.t += delta
	_perf.frames += 1
	if _perf.t >= 2.0:
		var fps: float = _perf.frames / _perf.t
		_perf.t = 0.0
		_perf.frames = 0
		if fps < 40:
			_set_quality(_quality - 1)
			_perf.warm = 1.5


# ————————————————————————— Menu et sauvegarde —————————————————————————

func _open_menu() -> void:
	if shop.is_open or clothes.is_open:
		return
	menu.open()
	get_tree().paused = true


func _close_menu() -> void:
	menu.close()
	get_tree().paused = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if player:
			_save()


func snapshot() -> Dictionary:
	var list := []
	for v in vehicles:
		# La circulation ne se sauvegarde pas : elle repart toute seule au chargement.
		if v.kind in ["traffic", "police", "rental", "parked", "port", "boat", "mission", "farm"]:
			continue
		var entry := {"id": v.id, "kind": v.kind, "name": v.label, "color": v.color.to_html(false),
			"x": v.pos2.x, "y": v.pos2.y, "heading": v.heading, "health": v.health}
		if v.style != "citadine":
			entry.style = v.style
		list.append(entry)
	# Dans le bus, on reprendra la partie sur le trottoir le plus proche.
	var at: Vector2 = world.nearest_node(player.pos2, true).pos if player.riding else harbor_side.save_spot()
	return {
		"zone": ZONE.id,
		"player": {"x": at.x, "y": at.y, "facing": player.facing,
			"money": player.money, "health": maxf(1.0, player.health), "weapons": player.weapons,
			"ammo": player.ammo, "weapon": player.weapon, "look": player.look,
			"loot": player.loot, "gold_piles": player.gold_piles, "tools": player.tools, "mask_on": player.mask_on,
			"wardrobe": player.wardrobe, "truffles": player.truffles},
		"truffles_dug": farm_side.truffles.dug.duplicate(),
		"driving": player.driven.id if player.driven and player.driven.kind != "port" else "",
		"vehicles": list,
		"shops_empty": robbery.cooldowns.duplicate(),
		"garage_wait": chop.wait,
		"jobs_wait": jobs.waits.duplicate(),
		"hour": clock.hour,
		"impound": impound.duplicate(true),
		"heists_wait": heists.snapshot(),
		"weather": weather.snapshot(),
		"home": home.snapshot(),
	}


func _save() -> void:
	saves.write(snapshot())


func _apply_save(s: Dictionary) -> void:
	for sv in s.vehicles:
		var found: Vehicle = null
		for v in vehicles:
			if v.id == sv.id:
				found = v
		if found == null and sv.kind in ["extra", "home"]:
			found = _add_vehicle({"id": sv.id, "name": sv.name, "kind": sv.kind, "color": sv.color,
				"x": sv.x, "y": sv.y, "heading": rad_to_deg(sv.heading), "style": sv.get("style", "")})
			if found.police:
				found.set_meta("stolen", true)
		if found:
			var spot := world.free_road_spot(Vector2(sv.x, sv.y), sv.heading)
			found.place(Vector2(spot.x, spot.y), spot.z)
			found.health = sv.health
			if found.wrecked and not found.two_wheels:
				found.burnt = true
	robbery.cooldowns = s.get("shops_empty", {}).duplicate()
	chop.wait = float(s.get("garage_wait", 0.0))
	jobs.waits = s.get("jobs_wait", {}).duplicate()
	clock.hour = float(s.get("hour", RULES.START_HOUR))
	if not s.get("map_moved", false):
		player.pos2 = world.free_spot(Vector2(s.player.x, s.player.y))
		player.facing = s.player.facing
	player.money = s.player.money
	player.health = s.player.health
	player.weapons = s.player.weapons
	player.ammo = s.player.ammo
	player.weapon = s.player.weapon
	player.set_look(s.player.get("look", Player.LOOK))
	player.loot = s.player.get("loot", {"jewels": 0, "cash": 0, "gold": 0}).duplicate()
	player.gold_piles = int(s.player.get("gold_piles", 0))
	player.truffles = int(s.player.get("truffles", 0))
	farm_side.truffles.dug = s.get("truffles_dug", []).duplicate()
	player.tools = s.player.get("tools", []).duplicate()
	player.set_mask(bool(s.player.get("mask_on", false)))
	heists.apply_save(s.get("heists_wait", {}))
	weather.apply_save(s.get("weather", {}))
	home.apply_save(s.get("home", {}))
	player.wardrobe = s.player.get("wardrobe", []).duplicate(true)
	impound = s.get("impound", {}).duplicate(true)
	for v in vehicles:
		if v.id == s.driving:
			_enter(v, false)


func _reset_positions() -> void:
	if player.vehicle:
		player.vehicle.occupied = false
	player.vehicle = null
	player.collision_layer = Player.LAYER
	player.collision_mask = 1 | Vehicle.LAYER | StreetProps.STATIC_LAYER
	player.pos2 = Vector2(ZONE.spawn.x, ZONE.spawn.y)
	player.facing = deg_to_rad(ZONE.spawn.facing)
	player.vel2 = Vector2.ZERO
	for v in vehicles:
		for def in ZONE.vehicles:
			if def.id == v.id:
				v.place(Vector2(def.x, def.y), deg_to_rad(def.heading))


## Nouvelle partie : la sauvegarde est effacée et la ville repart de zéro.
func _restart() -> void:
	saves.clear()
	get_tree().paused = false
	set_physics_process(false)
	get_tree().reload_current_scene()
