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
## Les imprévus de la rue (étape 41), et le viseur photo.
var streets: StreetSide
var strangers: StrangersSide
var races: RaceSide
var rescue: RescueSide
var coups: CoupSide
## Les grands lieux (étape 41, lot E) : hôtel et casino, boîte de nuit, station, gare, circuit, calanques.
var places: PlacesSide
var halls: HallSide
var _radio_plate: RadioPlate
var viewfinder: Viewfinder
## L'argent (étape 37) : commerces, voitures à soi, amendes ; son menu.
var money_side: MoneyGame
var deals: DealMenu
var swim_side: SwimSide
var rides: RideSide
var _country_view: CountryView
var _smuggling_view: SmugglingView
var birds: Birds
var _birds_view: BirdsView
var _police_view: PoliceView
var _skids: SkidMarks
## Empreintes, flaques, herbe qui s'écarte (étape 40).
var prints: GroundTouch
## Essais : accélérateur tenu (commande « gas 1 »).
var _debug_gas := 0.0
var _debug_steer := 0.0
var _debug_hb := false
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
var options: OptionsMenu
var title: TitleScreen
## Carte plein écran et GPS (étape 20.6) : repère posé par le joueur, route par les rues.
var city_map: CityMap
var waypoint := Vector2.INF
var _route := PackedVector2Array()
var _route_t := 0.0
var _route_goal := Vector2.INF
## Missions, dialogues, téléphone, réputation (étapes 20.7 et 20.8).
var missions := Missions.new()
var rep := Reputation.new()
var dialogue: DialogueBox
var phone: Phone
var _phone_t := 0.0
## Que faire à la fin du dialogue en cours (Callable(choix)).
var _after_dialogue: Callable
var _mission_marks := {}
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
## Gestes mis en scène (étape 39) : portières, menottes, paroles.
var gestures: Gestures
var hands: HandWork
## Téléphone, coffre, lit, coiffeur, cabine (étape 40, morceau 4).
var days: DayScenes
var chop := ChopShop.new(ZONE)
var jobs := Jobs.new(ZONE)
## Repères 3D : « ! » au-dessus des contacts qui ont du boulot, flèche sur le but du boulot.
var _job_marks := {}
var _job_arrow: MeshInstance3D
var _minimap: Minimap
var parked: ParkedCars
var clock := DayClock.new()
var _sky: SkyLight
## Rendu moderne (Forward+) : vraies lanternes, flou de profondeur, ombres de contact. Faux dans le navigateur.
var modern := false
var _lanterns: NightLights
var _dust: DustMotes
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
var _dust_t := 0.0
## Fumée des pneus, gerbes d'eau, sauts (étape 32), et compteur de vitesse.
var _drive_fx := DriveFx.new()
var _speedo := Speedometer.new()
var _car_told := {}
var _interior = null
var _horn_bubble := 0.0
var _save_timer := 0.0
var _time := 0.0
var _quality_auto := true
var _quality := 2
var _perf := {"warm": 4.0, "slow": 0, "t": 0.0, "frames": 0}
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
	Engine.time_scale = 1.0
	Settings.load_settings()
	Settings.apply_audio()
	saves = SaveManager.new(SaveManager.slot_path(Settings.slot))
	world = ZoneWorld.new(ZONE)
	_scale_ui()
	get_tree().root.size_changed.connect(_scale_ui)
	get_tree().root.size_changed.connect(_fit_resolution)
	_pace_frames()

	_setup_environment()
	_fit_resolution()
	_decor = WorldBuilder.new(world)
	add_child(_decor.build())
	world.build_physics(self)
	_sky = SkyLight.new(_env, _sun)
	_sky.glow_materials = _decor.glow_materials
	add_child(_sky.fill)
	_lanterns = NightLights.new()
	add_child(_lanterns)
	_dust = DustMotes.new()
	add_child(_dust)
	_weather_view = WeatherView.new()
	add_child(_weather_view)

	player = Player.new()
	player.footing = world.footing
	add_child(player)
	for def in ZONE.vehicles:
		_add_vehicle(def)
	npcs = NpcManager.new(world)
	add_child(npcs)
	rentals = Rentals.new(ZONE.get("rentals", []), _add_vehicle)
	parked = ParkedCars.new(ZONE.get("parking", []) + ZONE.get("bikes", []), _add_vehicle, _remove_vehicle)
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
	prints = GroundTouch.new(world)
	prints.materials = _decor.trodden_materials()
	add_child(prints)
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
	_port_view.shop_seen = _decor.shop_seen
	add_child(_port_view)
	VehicleModel.boat_material = _decor.decor_material()
	harbor_side = PortGame.new(self)
	_smuggling_view = SmugglingView.new(harbor_side.smuggling, world, _decor.decor_material())
	_smuggling_view.held = _decor.held_material()
	add_child(_smuggling_view)
	farm_side = FarmGame.new(self)
	streets = StreetSide.new(self)
	strangers = StrangersSide.new(self)
	races = RaceSide.new(self)
	rescue = RescueSide.new(self)
	coups = CoupSide.new(self)
	places = PlacesSide.new(self)
	halls = HallSide.new(self)
	_radio_plate = RadioPlate.new(rescue.radio)
	viewfinder = Viewfinder.new(self)
	add_child(viewfinder)
	swim_side = SwimSide.new(self)
	rides = RideSide.new(self)
	money_side = MoneyGame.new(self)
	heists.mine = money_side.eco.has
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
	npcs.smoke = police.smoke
	# Matériau à part pour l'hélicoptère : jamais effacé en pointillé (il passe entre la caméra et le joueur).
	var heli_mat := _decor.decor_material().duplicate() as ShaderMaterial
	_decor.glow_materials.append(heli_mat)
	_police_view = PoliceView.new(heli_mat)
	add_child(_police_view)
	_heist_view = HeistView.new(heists, _decor.decor_material())
	_heist_view.shop_seen = _decor.shop_seen
	add_child(_heist_view)
	_shop_doors = ShopDoors.new(world, heists.order)
	_shop_doors.shop_seen = _decor.shop_seen
	add_child(_shop_doors)
	gestures = Gestures.new(self)
	hands = HandWork.new(self)
	days = DayScenes.new(self)
	_heist_view.on_swing = _door_swung
	_port_view.on_boom = func(at: Vector2) -> void: city_audio.play_at("boom_gate", at, -13.0, player.pos2, 26.0)
	_port_view.on_chain = func(at: Vector2) -> void: city_audio.play_at("chain", at, -8.0, player.pos2, 40.0)
	street.on_bend = func(it: Dictionary) -> void:
		if it.kind == "lamp":
			NightLights.forget(_decor.near_lamps(), it.pos)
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
	hud.add_speedometer(_speedo)
	hud.add_speedometer(races.panel)
	hud.add_speedometer(_radio_plate)
	add_child(WeaponIcons.new())
	strip = WeaponStrip.new()
	hud.add_child(strip)
	strip.lens = _tilt.material
	strip.chosen.connect(_picked_weapon)
	strip.closed.connect(_strip_closed)
	strip.moved.connect(func() -> void: sound.play("gear_shift", -20.0, 0.1))
	_lock_mark = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.28
	cone.bottom_radius = 0.0
	cone.height = 0.45
	cone.radial_segments = 4
	_lock_mark.mesh = cone
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Palette.ACCENT
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.no_depth_test = true
	lm.render_priority = 2
	_lock_mark.material_override = lm
	_lock_mark.visible = false
	add_child(_lock_mark)
	menu = PauseMenu.new()
	add_child(menu)
	menu.resumed.connect(_close_menu)
	menu.open_requested.connect(_open_menu)
	menu.restart_confirmed.connect(_restart)
	menu.gave_up.connect(func():
		_close_menu()
		if races.busy():
			races.abandon()
		else:
			strangers.abandon())
	menu.outfit_requested.connect(func():
		_close_menu()
		_open_wardrobe("Ta tenue"))
	menu.face_requested.connect(func():
		_close_menu()
		_open_face(false))
	menu.options_requested.connect(_open_options)
	menu.title_requested.connect(func():
		_save()
		_close_menu()
		_open_title())
	shop = ShopMenu.new()
	shop.heists = heists
	add_child(shop)
	shop.closed.connect(_close_shop)
	shop.buy.connect(_buy)
	shop.reclaim.connect(_reclaim)
	shop.sell_loot.connect(_sell_loot)
	shop.buy_tool.connect(_buy_tool)
	shop.buy_tip.connect(_buy_tip)
	shop.stash.connect(_stash)
	shop.sell_crates.connect(_sell_crates)
	shop.sell_truffles.connect(func():
		farm_side.sell(FarmGame.DATA.TRUFFLES.fence)
		shop.truffles = {}
		shop.refresh(player))
	shop.ride.connect(_ride_to)
	deals = DealMenu.new()
	add_child(deals)
	deals.closed.connect(func(): money_side.close())
	clothes = ClothesMenu.new()
	add_child(clothes)
	clothes.preview.connect(func(l: Dictionary):
		player.set_look(l)
		# Dans la cabine, on voit le masque sur le visage.
		player.model.set_mask(l.has("mask") and not clothes.face_mode))
	clothes.bought.connect(_bought_clothes)
	clothes.closed.connect(_close_clothes)
	hud.menu_button.pressed.connect(func(): _close_menu() if menu.is_open else _open_menu())
	title = TitleScreen.new()
	add_child(title)
	title.continue_slot.connect(_continue_slot)
	title.new_game.connect(_new_game)
	title.options_requested.connect(_open_options)
	title.quit_requested.connect(func():
		_save()
		get_tree().quit())
	city_map = CityMap.new(ZONE)
	add_child(city_map)
	city_map.waypoint_set.connect(func(at: Vector2):
		waypoint = at
		_route_t = 0.0)
	city_map.closed.connect(func():
		menu.locked = false
		hud.visible = true
		get_tree().paused = false)
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.finished.connect(_dialogue_finished)
	phone = Phone.new()
	add_child(phone)
	phone.closed.connect(func():
		if not dialogue.is_open:
			_resume_from_overlay())
	phone.call_contact.connect(_phone_call)
	phone.call_car.connect(func(id: String): money_side.call_car(id))
	phone.guide.connect(func(id: String): money_side.guide(id))
	phone.guide_heist.connect(func(id: String):
		waypoint = heists.sites[id].street
		_route_t = 0.0
		hud.toast("Repère posé : %s" % heists.sites[id].it.def.name, 2.5))
	phone.guide_coup.connect(func(at: Vector2, title: String):
		waypoint = at
		_route_t = 0.0
		hud.toast("Repère posé : %s" % title, 2.5))
	phone.abandon.connect(func():
		_mission_events(missions.fail("Mission abandonnée.")))
	missions.resolve = _resolve_place
	# Les options en dernier : elles reçoivent les touches avant l'écran titre et le menu pause.
	options = OptionsMenu.new()
	add_child(options)
	options.quality_chosen.connect(_on_quality)
	options.closed.connect(_options_closed)

	var restored := saves.load_game()
	_reset_positions()
	# Les parties d'avant les Quais portent l'id du Vieux-Carillon : même carte, mêmes coordonnées.
	if not restored.is_empty() and restored.zone in [ZONE.id, "carillon"]:
		_apply_save(restored)
	_sync_home()
	money_side.loaded()
	port.harbor.jump(clock.hour)
	harbor_side.loaded()
	# Le décor détaillé autour du joueur, tout de suite ; le reste se construit en jouant.
	_decor.build_around(player.pos2)
	_decor.warm(player.pos2)
	npcs.gather(player.pos2)
	traffic.reserve_ids(vehicles.map(func(v): return v.id))
	_set_district_life()
	line.settle(player.pos2)
	traffic.fill(vehicles, player.pos2, true)
	rentals.refill(vehicles, player.pos2, true)
	parked.update(0.0, player.pos2, vehicles, true)
	camera.snap(player.pos2)
	camera.current = true
	ViewFrame.seen = func(p: Vector2) -> bool: return camera.sees(p, _ground_at(p), -0.6)
	hud.place("%s · %s" % [ZONE.name, CITY.district_at(ZONE, player.street)])
	if not restored.is_empty():
		hud.notify("Partie reprise")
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
			Settings.boot = "play"
	if Settings.quality >= 0 and _quality_auto:
		_on_quality(Settings.quality)
	# Écran titre au lancement ; directement en jeu après un changement d'emplacement ;
	# création du personnage pour une nouvelle partie.
	match Settings.boot:
		"play":
			pass
		"create":
			# Un instant de jeu d'abord : la caméra et la ville sont en place derrière l'écran de création.
			if not skip_creator:
				get_tree().create_timer(0.6).timeout.connect(_open_face.bind(true))
		_:
			if not skip_creator:
				_open_title()
	Settings.boot = ""


## Prépare d'avance les formes des véhicules et des passants (et leurs versions allégées) : pas d'à-coup
## quand ils apparaissent dans la rue.
func _warm_models() -> void:
	for style: String in VehicleModel.VEHICLES.STYLES:
		VehicleModel.new(Color.WHITE, style).free()
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in Npc.CAST:
		CharacterModel.new(Npc.random_look(r)).free()


func _add_vehicle(def: Dictionary) -> Vehicle:
	var v := Vehicle.new(def)
	vehicles.append(v)
	add_child(v)
	return v


func _remove_vehicle(v: Vehicle) -> void:
	vehicles.erase(v)
	v.queue_free()


const CARS := preload("res://data/garage.gd")


## Commandes d'essai (navigateur, ?debug). L'état est écrit dans window.pmState (JSON).
func _debug_command(args: Array) -> void:
	var parts := str(args[0]).split(" ", false)
	match parts[0]:
		"tp":
			if player.vehicle:
				_exit_vehicle()
			player.pos2 = Vector2(float(parts[1]), float(parts[2]))
			_decor.build_around(player.pos2)
		"tpin":
			# Commande d'essai : entrer dans un intérieur par son id (tpin mairie).
			for it: Dictionary in world.interiors:
				if String(it.def.id) == parts[1] and not it.def.get("shell", false):
					if player.vehicle:
						_exit_vehicle()
					player.pos2 = it.door_outside + ((it.inner as Rect2).get_center() - it.door_outside).normalized() * 2.5
					_decor.build_around(player.street)
					if it.def.has("hall"):
						halls.settle(world.halls.behind(it.def.id), true)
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
		"rollpose":
			# Commande d'essai : fige la roulade à mi-course (0 → 1) pour la voir.
			_debug_roll = float(parts[1])
		"smokeat":
			_throw_smoke(player.pos2 + Vector2(float(parts[1]), float(parts[2])), WEAPONS.smoke)
		"driveby":
			_debug_driveby = true
		"heli":
			# Commande d'essai : « heli » (4 étoiles et l'hélicoptère juste au-dessus), « heli demo » (sans
			# étoiles : il reste pour la photo), « heli off ».
			if parts.size() > 1 and parts[1] == "off":
				police.heli = {}
				return
			var demo := parts.size() > 1 and parts[1] == "demo"
			if not demo:
				police.points = float(RULES.WANTED_STEPS[3])
			police.last_known = player.pos2
			police.heli = {"pos": player.pos2 + Vector2(8, -6), "vel": Vector2(3, 0), "alt": RULES.HELI_ALT, "state": "chase", "sees": true, "gun": 5.0, "angle": 0.0, "demo": demo}
		"roadblock":
			# Commande d'essai : une voiture sur une longue rue, 4 étoiles, et un barrage 90 m devant.
			police.points = float(RULES.WANTED_STEPS[3])
			if player.vehicle == null:
				var nv := _add_vehicle({"id": "rb%d" % vehicles.size(), "kind": "extra", "style": "berline", "color": "#3f6fb0",
					"x": player.pos2.x, "y": player.pos2.y, "heading": 0.0})
				_enter(nv, false)
			for e: Array in police.roads.edges:
				var a: Vector2 = police.roads.nodes[e[0]].pos
				var b: Vector2 = police.roads.nodes[e[1]].pos
				var dir := (b - a).normalized()
				var start := a.lerp(b, 0.5) - dir * 90.0
				if a.distance_to(b) < 2.0 or world.blocked(start, 1.2) or not world.clear_path(start, a, 1.2) or start.distance_to(player.pos2) > 400.0:
					continue
				player.vehicle.place(start, dir.angle())
				if police.spawn_roadblock(player.vehicle, vehicles):
					# On rapproche la voiture (essai : pour voir le barrage à l'écran).
					var close := a.lerp(b, 0.5) - dir * float(parts[1] if parts.size() > 1 else "90")
					if world.clear_path(close, a, 1.2):
						player.vehicle.place(close, dir.angle())
					police.last_known = player.vehicle.pos2
					_decor.build_around(player.vehicle.pos2)
					break
		"crime":
			police.crime(parts[1], player.pos2)
		"wanted":
			police.points = 0.0 if int(parts[1]) <= 0 else float(RULES.WANTED_STEPS[int(parts[1]) - 1])
			police.last_known = player.pos2
			police.unseen_time = 0.0
		"meet":
			# Commande d'essai : une rencontre tout près (meet snatch), ou plus aucune (meet off).
			if parts[1] == "off":
				streets.asleep = true
				streets.stop()
			else:
				streets.start(parts[1], player.pos2)
		"tale":
			# Commande d'essai : le chapitre d'un inconnu (tale firmin 2), ou l'arrêter (tale off).
			if parts[1] == "off":
				strangers.reset()
			else:
				strangers.start(parts[1], int(parts[2]) - 1 if parts.size() > 2 else -1)
				if parts.size() > 3 and strangers.tale and strangers.tale.has_method("trial"):
					strangers.tale.trial(parts[3])
		"rescue":
			# Commande d'essai : « rescue fire » (la voiture la plus proche prend feu), « medic » (le passant le plus proche
			# tombe), « tow » (épave froide), « film » (quelqu'un filme le joueur), « radio 2 » (station), « off ».
			rescue.trial(parts[1], parts[2] if parts.size() > 2 else "")
		"coup":
			coups.trial(parts[1], " ".join(parts.slice(2)))
		"place":
			places.trial(parts[1], parts[2] if parts.size() > 2 else "")
		"race":
			# Commande d'essai : « race port » (la course), « race port desk » (y aller), « race rally », « race duel », « race off ».
			if parts[1] == "off":
				races.reset()
			elif parts[1] == "duel":
				races.duel.challenge(races.duel._light())
			elif parts[1] == "rally":
				races.tour = {"stage": int(parts[2]) if parts.size() > 2 else 0, "times": []}
				races._cut(races._stage)
			elif parts.size() > 2:
				player.pos2 = world.free_spot(races.lines[parts[1]].desk + Vector2.from_angle(races.lines[parts[1]].face) * 1.6)
			else:
				races._cut(races._line_up.bind(parts[1], player.driven))
		"jobwait":
			jobs.waits.clear()
		"time":
			clock.hour = fposmod(float(parts[1]), 24.0)
		"zoom":
			camera.zoom = float(parts[1])
		"zoomout":
			Settings.cam_zoom = float(parts[1])
		"title":
			_open_title()
		"aim":
			_debug_aim = parts[1] == "1"
		"wp":
			waypoint = Vector2(float(parts[1]), float(parts[2]))
			_route_t = 0.0
		"map":
			# « map 9999 » : la carte reculée au maximum.
			_open_map()
			if parts.size() > 1:
				city_map._set_span(float(parts[1]))
		"mission":
			_mission_events(missions.start(parts[1]))
		"offer":
			_offer_mission(parts[1])
		"phone":
			missions.add_phone_contact("pivoine")
			_open_phone(int(parts[1]) if parts.size() > 1 else 0)
		"rep":
			_rep_change(parts[1], int(parts[2]))
		"wheel":
			player.weapons = ["fists", "bat", "pistol"]
			player.ammo["pistol"] = 24
			for w: String in ["taser", "shotgun", "smoke", "knife", "smg"]:
				player.give_weapon(w, 12)
			_open_strip([])
			for i in int(parts[1]) if parts.size() > 1 else 1:
				strip.shift(1)
		"recap":
			player.money += 320
			hud.recap("K.-O.", ["Réveil au Dispensaire du Port.", "Frais de soins : 64 €"], Color("#d4475a"), 60.0)
			hud.toast("Premier message", 60.0)
			hud.toast("Deuxième message", 60.0)
		"creator":
			_open_face(true)
		"options":
			_open_options()
		"play":
			if strip.is_open:
				strip.cancel()
			for m in [title, options]:
				m.close()
			_hold(false)
		"weather":
			weather.force(parts[1] if parts.size() > 1 else "rain", true)
		"dive":
			player.toggle_dive()
		"where":
			print("joueur caméra %s focus %s fov %.1f cap %.0f allure %.1f" % [camera.position, camera.focus, camera.fov, rad_to_deg(player.vehicle.heading) if player.vehicle else 0.0, player.vehicle.speed if player.vehicle else 0.0])
			print("joueur %s sol %.2f mer %.2f nage %s plonge %s vitesse %.1f" % [player.pos2, _ground_at(player.pos2), player.sea, player.swimming, player.diving, player.speed()])
		"push":
			# Commande d'essai : « push x y » tient le stick dans une direction de l'écran, « push 0 0 » le lâche.
			_debug_push = Vector2(float(parts[1]), float(parts[2]))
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
		"pedal":
			# Commande d'essai : « pedal gaz volant [1] » tient les commandes (1 : frein à main), « pedal 0 0 » les lâche.
			_debug_gas = float(parts[1])
			_debug_steer = float(parts[2])
			_debug_hb = parts.size() > 3 and parts[3] == "1"
		"board":
			# Commande d'essai : « board style [cap] [vitesse] » : une voiture ici, le joueur au volant.
			if player.vehicle:
				_exit_vehicle()
			var bv := _add_vehicle({"id": "lab%d" % vehicles.size(), "kind": "extra", "style": parts[1], "color": "#b8322e",
				"x": player.pos2.x, "y": player.pos2.y, "heading": float(parts[2]) if parts.size() > 2 else 0.0})
			_enter(bv, false)
			if parts.size() > 3:
				bv.speed = float(parts[3])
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
		# Étape 38 : « hold 1 » tient le bouton d'action, « use » agit (gestes de casse), « tip id plan », « heat 0.5 ».
		"hold":
			_debug_held = parts[1] == "1"
		"use":
			for e in heists.act(player, _interior):
				_heist_event(e)
		"fence":
			player.pos2 = npcs.npcs.filter(func(n): return n.has_meta("fence"))[0].pos2 + Vector2(1.2, 0)
			_open_fence(npcs.npcs.filter(func(n): return n.has_meta("fence"))[0])
		"tip":
			heists.buy_tip(heists.sites[parts[1]], parts[2])
		"loot":
			player.add_loot("jewels", int(parts[1]))
		"tpsite":
			var site: Dictionary = heists.sites.get(parts[1], {})
			if not site.is_empty():
				if player.vehicle:
					_exit_vehicle()
				var where: String = parts[2] if parts.size() > 2 else ""
				var p2: Vector2 = site.street
				match where:
					"in":
						p2 = site.it.door_outside + ((site.it.inner as Rect2).get_center() - site.it.door_outside).normalized() * 2.5
					"fuse":
						p2 = site.fuse
					"vault":
						var vr := heists.door_rect(site, "vault_door")
						p2 = vr.get_center() + (site.center - vr.get_center()).normalized() * 1.1
					"hatch":
						p2 = site.hatch_out + Vector2(0, 1.0)
					"":
						pass
					_:
						p2 = heists.spy.point(site, where)
				player.pos2 = p2
				player.facing = (site.center - p2).angle() if world.halls.together(p2, site.center) else -PI / 2.0
				camera.snap(player.pos2)
				_decor.build_around(player.street)
				if world.halls.at(p2) >= 0:
					halls.settle(world.halls.behind(site.id), true)
		"money":
			# Commandes d'essai : « money 5000 [sale] » donne de l'argent ; « own laverie [caisse] [à blanchir] » un
			# commerce ; « car berline [n° couleur] » une voiture à soi, dehors ; « sign id » devant sa pancarte ;
			# « deal shop id | cars | car style | paint » ouvre un menu ; « bust » arrêté tout de suite.
			if parts.size() > 2:
				player.dirty += int(parts[1])
			else:
				player.money += int(parts[1])
		"own":
			money_side.eco.owned[parts[1]] = {"level": 0, "manager": false, "till": float(parts[2]) if parts.size() > 2 else 0.0,
				"stock": float(parts[3]) if parts.size() > 3 else 0.0, "hide": 0.0}
			money_side._mark()
		"car":
			money_side.bring(money_side.cars.add(parts[1], CARS.COLORS[int(parts[2]) if parts.size() > 2 else 4][1]))
		"sign":
			if player.vehicle:
				_exit_vehicle()
			player.pos2 = (money_side.spots[parts[1]] as Vector2) + Vector2(0.3, 1.2)
			player.facing = -PI / 2.0
			camera.snap(player.pos2)
			_decor.build_around(player.pos2)
		"deal":
			match parts[1]:
				"shop": money_side._open(money_side._shop_page.bind(parts[2]))
				"cars": money_side._open(money_side._cars_page)
				"car": money_side._open(money_side._car_page.bind(parts[2]))
				"paint": money_side._open(money_side._paint_page.bind(player.vehicle.id if player.vehicle else ""))
		"bay":
			if player.vehicle:
				player.vehicle.place(money_side.bay.get_center(), -PI / 2.0)
				_decor.build_around(player.vehicle.pos2)
		"bust":
			_busted = 0.0
		"closemenu":
			if deals.visible:
				deals.closed.emit()
			elif clothes.visible:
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
		"health": player.health, "money": player.money, "dirty": player.dirty, "weapons": player.weapons, "weapon": player.weapon,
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
	get_tree().root.content_scale_factor = clampf(minf(s.x, s.y) / 560.0, 1.0, 4.0) * Settings.text_scale


func _setup_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f4eefb")
	env.ambient_light_energy = 0.74
	# Rendu filmique : hautes lumières douces, halo sur ce qui brille (soleil, lanternes, fenêtres).
	modern = RenderingServer.get_current_rendering_method() == "forward_plus"
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0 if modern else 4.0
	env.glow_enabled = true
	env.glow_strength = 1.0
	env.glow_bloom = 0.0 if modern else 0.03
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	if modern:
		# Ombres de contact dans tous les creux : c'est ce qui donne le poids d'une vraie maquette.
		env.ssao_enabled = true
		env.ssao_radius = 1.6
		env.ssao_intensity = 2.6
		env.ssao_power = 1.5
		env.ssao_light_affect = 0.15
		env.fog_sun_scatter = 0.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.08
	# (Les paravents des boutiques n'arrêtent que leur lampe : voir Rooms.)
	_sun.shadow_caster_mask = 0xFFFFF & ~Rooms.BLIND_LAYER
	_sun.shadow_normal_bias = 2.6
	_sun.shadow_blur = 1.5
	_sun.light_angular_distance = 0.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 84.0
	_sun.rotation = Vector3(deg_to_rad(-45), deg_to_rad(-20), 0)
	add_child(_sun)


func _input(event: InputEvent) -> void:
	Controls.note_event(event)
	if not get_tree().paused and not _still:
		var step := Controls.typed_zoom(event)
		if step != 0.0 and viewfinder and viewfinder.is_open:
			viewfinder.zoom_step(step)
		elif step != 0.0:
			_zoom_view(step)


var _debug_held := false


## Le joueur règle le zoom de la vue (étape 38). Le réglage est gardé d'une partie à l'autre.
func _zoom_view(by: float) -> void:
	if CameraRig.zoom_by(by):
		_zoom_kept = 0.8


var _zoom_kept := -1.0


func _update_zoom(delta: float) -> void:
	if viewfinder.is_open:
		return
	if Controls.just("zoom_reset") and _lock == null:
		Settings.cam_zoom = 1.0
		_zoom_kept = 0.8
	var z := Controls.zoom_axis()
	if z != 0.0 and _lock == null:
		_zoom_view(z * delta * 6.0)
	if _zoom_kept > 0.0:
		_zoom_kept -= delta
		if _zoom_kept <= 0.0:
			Settings.save_settings()


# ————————————————————————— Logique —————————————————————————

## Comment la caméra regarde l'intérieur où l'on est.
func room_mode() -> String:
	if _interior == null:
		return "foot"
	return "hall" if _interior.def.has("hangar") else ("great" if _interior.def.has("hall") else "inside")


func _physics_process(delta: float) -> void:
	_still = menu.is_open or shop.is_open or deals.is_open or strip.is_open
	if _still:
		return
	_physics(delta)
	_glide_step()


## Le jeu est arrêté (menu) : à l'écran, plus rien ne bouge non plus.
var _still := false


## Fin du tour : chacun retient d'où il vient et où il est, l'écran dessine l'entre-deux (Glide).
func _glide_step() -> void:
	Glide.tick += 1
	Ragdoll.world = world
	Ragdoll.cars = vehicles
	player.glide.step(player.pos2, player.facing)
	for v in vehicles:
		v.glide.step(v.pos2, v.heading)
	for n in npcs.npcs:
		n.glide.step(n.pos2, n.facing, int(n.catch_up))


func _physics(delta: float) -> void:
	_time += delta
	clock.advance(delta)
	match weather.advance(delta):
		"start_rain":
			hud.toast("Il commence à pleuvoir. Les routes glissent.", 3.0)
		"stop_rain":
			hud.toast("La pluie s'arrête.", 2.5)
	Vehicle.road_wet = weather.wet
	CarPhysics.world = world
	npcs.rain = weather.rain
	world.signals.advance(delta)
	if _tick % 10 == 0:
		_daytime()
	player.recover(delta)
	if _busted >= 0:
		_arrested(delta)
	elif not player.alive:
		_knocked_out(delta)
	elif heists.touch() or coups.touch():
		# Un geste de casse est en cours : le bouton d'action est dans ses mains ; Rond lâche tout.
		if heists.touch() and (Controls.just("roll") or player.stun_time > 0):
			heists.cancel()
	elif Controls.just("action") and player.stun_time <= 0 and not gestures.busy() and not days.busy() and places.playing() == null:
		_do_action()
	if not (menu.is_open or shop.is_open or clothes.is_open or deals.is_open or city_map.is_open or phone.is_open or dialogue.is_open):
		if Controls.just("map"):
			_open_map()
		elif Controls.just("phone") and not days.busy():
			days.phone(_open_phone)
	if player.alive and player.vehicle == null and _busted < 0 and player.stun_time <= 0 and not harbor_side.busy() and player.carrying == "" and not player.arms and not swim_side.wet() and not heists.touch() and not coups.touch() and not player.acting:
		_weapons_input(delta)
		if Controls.just("mask"):
			_toggle_mask()
		# Roulade (lot D) : Rond à la manette, Ctrl au clavier.
		if Controls.just("roll"):
			if player.start_roll(camera.to_map(Controls.move())):
				sound.play("roll", -6.0)
				Controls.rumble(0.25, 0.0, 0.1)
	elif player.alive and player.driven and _busted < 0:
		_driveby_input()
	_refill_gun(delta)
	police.smoke.update(delta)
	if Controls.just("outfit") and _busted < 0 and not days.busy():
		_open_wardrobe("Ta tenue")
	police.masked = player.mask_on
	var horn := false
	if Controls.just("horn") and player.driven and (player.driven.police or player.driven.spec.get("rescue", false)):
		# Au volant d'un véhicule de secours, le klaxon allume et coupe la sirène.
		player.driven.siren = not player.driven.siren
		sound.play("phone_click", -8.0)
		horn = player.driven.siren
	elif Controls.just("horn") and player.driven:
		horn = true
		_horn_bubble = 1.0
		sound.honk()

	# La circulation décide, puis toutes les voitures roulent avec la même physique.
	for e in traffic.update(delta, player, vehicles, npcs.npcs):
		var ev: Vehicle = e.v
		if e.kind == "honk" and ev.pos2.distance_to(player.pos2) < 25:
			sound.honk()
		elif e.kind == "flee":
			# Il a trop peur (ou on le vise) : il laisse sa voiture et se sauve.
			var out := npcs.add_driver(_door_spot(ev), ev.driver, e.at, StreetFear.DATA.LINES.car_out, false)
			npcs.street.bolt(out, e.at, 9.0)
			ev.open_door(0)
			traffic.release(ev)
			if e.robbed:
				police.crime("carjack", ev.pos2, out)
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
	var move := Controls.move() if _debug_push == Vector2.ZERO else _debug_push
	if heists.touch() or coups.touch() or player.acting or races.holding():
		move = Vector2.ZERO
	move = halls.steer(move, delta)
	street.before_vehicles(vehicles, delta)
	for v in vehicles:
		var controls := {}
		if player.driven == v:
			# Pas avant que la portière soit refermée.
			controls = {"throttle": 0.0, "steer": 0.0, "handbrake": true} if gestures.holds(v) else _pilot(v, move, delta)
			var held := races.drives(v, move)
			if held.is_empty():
				held = places.track.drives(v)
			if not held.is_empty():
				controls = held
		elif not v.driver.is_empty():
			controls = v.ai_controls
		if absf(v.speed) > 1.0 and (_tick + v.get_instance_id()) % 12 == 0:
			v.rough = _roughness(v.pos2) if v == player.vehicle else 0.0
		v.drive(delta, controls)
		if v.slammed >= 0:
			v.slammed = -1
			if v.pos2.distance_to(player.pos2) < 20.0:
				sound.play("car_door_close", -7.0, 0.06)
	_tick += 1
	farm_side.physics(delta)
	streets.physics(delta)
	strangers.physics(delta)
	races.physics(delta)
	rescue.physics(delta)
	coups.physics(delta)
	places.physics(delta)
	halls.physics(delta)
	viewfinder.step(delta)
	_vehicle_damage()
	_thrown_off()
	rides.physics(delta)
	if not harbor_side.busy():
		_run_over_player()
	street.update(player.pos2)
	# À pied, « haut » veut dire « vers le haut de l'écran », quelle que soit l'orientation de la vue.
	_jump_input()
	swim_side.before(delta)
	gestures.step(delta)
	_land_blows(delta)
	player.walk(delta, gestures.guide(camera.to_map(move)), Controls.running(), Input.is_action_pressed("jump"))
	swim_side.after(delta, camera.to_map(move))
	if player.landed > 0.0:
		_landed(player.landed)
		player.landed = 0.0
	_update_cover(move)
	_update_lock()
	_threaten(delta)
	if player.vehicle == null and not harbor_side.busy() and player.hop < 0.6:
		street.player_bump(player.pos2, player.vel2)
	for e in npcs.update(delta, player, vehicles, horn):
		match String(e.get("kind", "punch")):
			"shot":
				# Un membre de gang armé tire (lot D).
				sound.play("pistol", -12.0)
				effects.muzzle(e.from + (e.to - e.from).normalized() * 0.6)
				effects.tracer(e.from, e.to)
				if e.hit:
					hud.flash_hurt()
					_flinch(e.from, 0.7)
					effects.star(player.pos2, _ground_at(player.pos2))
			"zap":
				sound.play("taser", -10.0)
				effects.zap(e.from, e.to)
				if e.hit:
					hud.flash_hurt()
			_:
				# Un passant (ou un membre de gang) frappe le joueur : ça porte quand son poing arrive.
				_blows.append({"t": Gestures.DATA.BLOW.fists[1], "do": _punched.bind(e)})
	for at in npcs.dropped_phones:
		effects.dropped(at, Color("#2f2a3a"), _ground_at(Vector2(at.x, at.z)))
	npcs.dropped_phones.clear()
	for e in line.update(delta, player):
		_bus_event(e)
	if player.riding and player.alive and Controls.just("attack"):
		_open_bus_map()
	# Police : les crimes du tour (vus ou non), puis les agents et les voitures.
	for c in npcs.crimes:
		police.crime(c.kind, c.pos, c.npc)
	npcs.crimes.clear()
	_street_events()
	for e in police.update(delta, player, vehicles):
		_police_event(e)
	for e in robbery.update(delta, player, _interior):
		_robbery_event(e)
	var hand := heists.touch()
	heists.hands = {"turn": Controls.move().x if hand else 0.0, "press": hand != null and Controls.just("action"),
		"held": hand != null and (Input.is_action_pressed("action") or _debug_held)}
	for e in heists.update(delta, player, _interior):
		_heist_event(e)
	_garage(delta)
	money_side.physics(delta)
	for e in jobs.update(delta, player.pos2):
		_job_event(e)
	_mission_events(missions.update(delta, {"pos": player.pos2, "vehicle": player.vehicle, "stars": police.stars}))
	for h in npcs.gang_hits:
		_rep_change(String(h.gang), -15 if h.killed else -4)
	npcs.gang_hits.clear()
	var car := player.vehicle
	if player.driven and car.wrecked and _wreck_told != car and not (car is Boat):
		_wreck_told = car
		hud.toast("En panne ! Cette voiture ne roulera plus.", 3.0)
	if car:
		if car.last_hit > PALLET_BREAK and not port.carried(car).is_empty():
			_break_pallet(car)
		if car.last_hit > 5.0:
			sound.play("crash", lerpf(-14.0, -2.0, clampf((car.last_hit - 5.0) / 12.0, 0.0, 1.0)))
			var hit_at := car.pos2 + car.forward * signf(car.speed if car.speed != 0.0 else 1.0) * 1.8
			effects.sparks(hit_at, _ground_at(hit_at), clampf((car.last_hit - 5.0) / 10.0, 0.2, 1.0))
			var k := clampf((car.last_hit - 5.0) / 12.0, 0.0, 1.0)
			Controls.rumble(0.3 + 0.5 * k, k, 0.15 + 0.3 * k)
			_impact(0.06 if car.last_hit > 11.0 else 0.0, 0.2 + k * 0.6)
			if car.last_hit > 11.0:
				effects.glass(hit_at, _ground_at(hit_at))
		car.last_hit = 0.0

	# (Dans un grand intérieur, la ville continue de vivre devant la porte de l'immeuble.)
	parked.update(delta, player.street, vehicles)
	# Entretien, une fois par seconde : nouveaux habitants hors de la vue, passants partis, épaves en trop.
	_upkeep += delta
	_phone_t += delta
	if _upkeep > 1.0:
		_upkeep = 0.0
		_set_district_life()
		_reputation_tick()
		_talk_of_the_town()
		traffic.fill(vehicles, player.street)
		rentals.refill(vehicles, player.street)
		var gone := traffic.thin(player.street)
		if gone:
			_remove_vehicle(gone)
		traffic.unstick(player.street, vehicles)
		npcs.cull(player.street)
		var here := CITY.district_at(ZONE, player.street)
		if here != _district:
			if _district != "" and here != "":
				hud.place(here)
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
			money_side.note_arrest()
			_busted = 0.0
		elif inside:
			hud.toast(inside.def.name, 2.0)
			var keeper := npcs.keeper_of(inside)
			if keeper:
				keeper.say(keeper.pick_line(MoneyGame.DATA.LINES.boss) if money_side.owns(inside) else inside.def.keeper.greeting, 2.5, true)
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


# ————————————————————————— Volant —————————————————————————

var _point := PointDrive.new()
var _wheel := WheelDrive.new()
## Commande d'essai : direction tenue au volant (« push x y »).
var _debug_push := Vector2.ZERO


## Les commandes du véhicule conduit : le stick fait volant (étape 42), ou montre où aller sur l'écran (options).
func _pilot(v: Vehicle, stick: Vector2, delta: float) -> Dictionary:
	var hb := rides.brakes_rear(v) or _debug_hb
	var lift := rides.lift(v)
	if _debug_gas != 0.0 or _debug_steer != 0.0:
		return {"throttle": Controls.throttle() + _debug_gas, "steer": clampf(stick.x + _debug_steer, -1.0, 1.0), "handbrake": hb, "lift": lift}
	# (La commande d'essai « push » montre toujours où aller.)
	if Settings.steering == "wheel" and _debug_push == Vector2.ZERO:
		var gas := Controls.throttle() if stick != Vector2.ZERO or Controls.last_device == "gamepad" else Controls.pedals()
		var turn := _wheel.steer(delta, stick.x, gas, v.heading, v.speed, _road_under(v, v.speed * 0.35), Controls.last_device == "keyboard", hb or absf(v.slip) > 0.2)
		turn.handbrake = hb
		turn.lift = lift
		return turn
	var road := _road_under(v)
	_point.held = coups != null and coups.tow.straining() and coups.tow.truck == v
	var out := _point.steer(delta, camera.to_map(stick) + _debug_push, Controls.pedals(), v.heading, v.speed, road, v.two_wheels or v is Boat)
	out.handbrake = hb
	out.lift = lift
	return out


## Direction de la rue sous ce véhicule (ou ahead mètres devant lui) ; Vector2.ZERO hors d'une rue.
func _road_under(v: Vehicle, ahead := 0.0) -> Vector2:
	if v is Boat or world.net == null:
		return Vector2.ZERO
	var near := world.net.nearest(v.pos2 + v.forward * ahead, StreetNet.is_road)
	if near.is_empty() or near.d >= StreetNet.half_at(world.net.streets[near.street], near.s) + 1.0:
		return Vector2.ZERO
	return near.dir


# ————————————————————————— Combat —————————————————————————

## Bandeau des armes (étape 35) : depuis quand L1 est tenu (ms, -1 : pas), et flou du monde derrière.
var _strip_since := -1
var strip: WeaponStrip
## Visée verrouillée : la cible, son repère au-dessus de la tête, et le stick droit déjà poussé.
var _lock: Npc = null
var _lock_mark: MeshInstance3D
var _lock_flick := false
var _debug_aim := false
var _debug_roll := -1.0
var _debug_driveby := false


## Couché (1) ou debout (0), tel qu'on le voit.
var _lying := 0.0
## « Frapper » appuyé pendant qu'il sort son arme : le coup part dès qu'elle est en main (s restantes).
var _press_kept := 0.0


func _weapons_input(delta := 0.0) -> void:
	var before := player.weapon
	# Arme suivante : un appui bref change d'arme ; maintenu, le bandeau s'ouvre et le monde se fige.
	var tapped := Controls.just("weapon_next")
	if Input.is_action_pressed("weapon_next"):
		if _strip_since < 0:
			_strip_since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _strip_since > 220:
			_strip_since = -1
			_open_strip(["weapon_next"])
			return
	elif _strip_since >= 0:
		_strip_since = -1
		player.cycle_weapon(1)
	elif tapped:
		# Appui venant de l'écran tactile.
		player.cycle_weapon(1)
	if Controls.just("arms"):
		_open_strip(["arms"])
		return
	if Controls.just("weapon_prev"):
		player.cycle_weapon(-1)
	# Touches 1 à 9 puis 0 : la n-ième arme qu'on possède.
	for i in 10:
		if Controls.just("weapon_%d" % (i + 1)) and i < player.weapons.size():
			player.weapon = player.weapons[i]
	if player.weapon != before:
		_drew_weapon()
	var acts := player.model.gestures()
	_press_kept = maxf(0.0, _press_kept - delta)
	if Controls.attacking() and not acts.in_hand():
		_press_kept = Player.GESTURES.PRESS_KEPT
		if player.weapon == "fists":
			# À mains nues, inutile d'attendre d'avoir tout rangé.
			acts.want = "fists"
			acts.ready_now()
	if (Controls.attacking() or _press_kept > 0.0) and player.attack_cooldown <= 0 and acts.in_hand():
		_press_kept = 0.0
		_attack()


## held : les commandes tenues qui l'ont ouvert (les lâcher prend l'arme du milieu).
func _open_strip(held: Array) -> void:
	if strip.is_open:
		return
	strip.open(player.weapons, player.ammo, player.weapon, held)
	sound.play("gear_shift", -14.0)
	menu.locked = true
	get_tree().paused = true


func _strip_closed() -> void:
	get_tree().paused = false
	# (Le même appui ne doit pas ouvrir le menu pause.)
	await get_tree().process_frame
	menu.locked = false


func _picked_weapon(id: String) -> void:
	if id != player.weapon:
		player.weapon = id
		_drew_weapon()


## Il vient de changer d'arme.
func _drew_weapon() -> void:
	player.model.gestures().want = player.weapon
	sound.play("draw_gun" if WEAPONS[player.weapon].kind == "gun" else "draw_cloth", -14.0, 0.08)
	Controls.rumble(0.15, 0.0, 0.05)
	# Sortir une arme chez l'armurière : elle n'apprécie pas.
	if _interior != null and _interior.def.has("no_robbery") and player.weapon != "fists":
		var k := npcs.keeper_of(_interior)
		if k:
			k.say(_interior.def.no_robbery, 2.5, true)


func _attack() -> void:
	var id := player.weapon
	var w: Dictionary = WEAPONS[id]
	if Combat.uses_ammo(w) and int(player.ammo.get(id, 0)) > 0 and not _can_fire(id):
		return
	player.attack_cooldown = w.cooldown
	if Combat.uses_ammo(w):
		if int(player.ammo.get(id, 0)) <= 0:
			hud.toast("Plus de %s : l'armurerie en vend." % Combat.ammo_unit(w), 1.5)
			return
		player.spend(id)
	# On sort de sa cachette pour frapper ou tirer.
	player.cover = false
	_cover_pause = 0.6
	var res := combat.strike(player.pos2, player.facing, id, npcs.npcs, vehicles, null, _lock)
	player.facing = res.facing
	farm_side.strike(player.pos2, player.facing, res.traces if w.kind == "gun" else [])
	streets.strike(player.pos2, player.facing)
	strangers.strike(player.pos2, player.facing)
	rescue.strike(player.pos2, player.facing, res.traces if w.kind == "gun" else [], id)
	coups.strike(player.pos2, res.traces if w.kind == "gun" else [])
	if w.kind == "gun":
		places.strike(res.traces)
	if w.kind != "melee":
		for e in heists.strike(player, _interior, res.traces if w.kind == "gun" else []):
			_heist_event(e)
	player.model.rotation.y = -player.facing
	if w.kind == "melee":
		# Le geste part tout de suite ; tout ce qu'il provoque arrive avec le poing, un dixième de seconde plus tard.
		var third: bool = w.get("combo", false) and player.combo_t < Combat.COMBO_GAP and player.combo + 1 >= Combat.COMBO_HITS and res.hits.any(func(h): return h.npc)
		var away := INF
		for h in res.hits:
			if h.npc:
				away = minf(away, ((h.npc as Npc).model.global_position - player.model.global_position).length())
		player.model.attack("melee", third, away)
		if id == "fists":
			res["move"] = player.model.acts.brawl.move
			for h in res.hits:
				if h.npc:
					_spar = h.npc
					_spar_t = 1.3
		sound.play("swing_heavy" if third or id in ["bat", "wrench"] else "swing_light", -13.0, 0.12)
		_blows.append({"t": FigureActs.lands_after(id, third), "do": _strike_lands.bind(id, w, res)})
		return
	player.model.attack(w.kind)
	match w.kind:
		"gun":
			sound.play(id, -6.0)
			Controls.rumble(0.3, 0.9 if id == "shotgun" else 0.45, 0.14 if id == "shotgun" else 0.07)
			if id == "shotgun":
				_shake = maxf(_shake, 0.25)
			effects.muzzle(player.pos2 + Vector2.from_angle(player.facing) * 0.6)
			if id == "shotgun":
				hands.later(0.16, func() -> void: sound.play("pump", -11.0, 0.04))
			if id != "revolver":
				effects.shell(player.pos2 + Vector2.from_angle(player.facing) * 0.35, player.facing, _floor_y + 1.2)
			for t in res.traces:
				effects.tracer(t[0], t[1])
				effects.puff(t[1])
				street.shot(t[0], t[1])
			birds.scare(player.pos2, 60.0)
			npcs.alarm(player.pos2, 34.0, NpcManager.LINES.gunfire, "shot")
			police.crime("gunfire", player.pos2)
		"stun":
			sound.play("taser")
			Controls.rumble(0.6, 0.1, 0.3)
			for t in res.traces:
				effects.zap(t[0], t[1])
		"spray":
			sound.play("pepper", -6.0)
			Controls.rumble(0.3, 0.0, 0.25)
			for t in res.traces:
				effects.spray(t[0], t[1], _ground_at(t[0]))
			if not res.hits.is_empty():
				npcs.alarm(player.pos2, 8.0, NpcManager.LINES.brawl)
		"throw":
			sound.play("throw", -8.0)
			_throw_smoke(res.land, w)
	_hurt_by(w, res)


## Coups de poing, de batte… en route : ils portent à la fin du geste (étape 40). Qui est touché et combien ça
## fait mal est décidé à l'appui, comme avant.
var _blows: Array[Dictionary] = []


## Un corps heurte le sol : bruit sourd et poussière, selon la force de la chute.
func _thud(at: Vector2, speed: float) -> void:
	var k := clampf((speed - 2.0) / 7.0, 0.0, 1.0)
	city_audio.play_at("body_fall", at, lerpf(-15.0, -5.0, k), player.pos2, 32.0)
	if world.interior_at(at) == null:
		effects.dust(at, _ground_at(at))


func _land_blows(delta: float) -> void:
	for b in _blows.duplicate():
		b.t -= delta
		if b.t <= 0.0:
			_blows.erase(b)
			(b.do as Callable).call()


func _punched(e: Dictionary) -> void:
	if not is_instance_valid(e.npc) or player.vehicle:
		return
	var n: Npc = e.npc
	player.hurt(float(e.get("damage", RULES.NPC_PUNCH)))
	hud.flash_hurt()
	var move: Dictionary = {}
	if n.model.acts and n.model.acts.brawl:
		move = FigureBrawl.DATA.MOVES.get(n.model.acts.brawl.move, {})
	_flinch(n.pos2, 0.45, move.get("where", ""), move.get("side", 0.0))
	_impact(0.04, 0.25)
	sound.play("punch", -10.0)
	effects.star(player.pos2, _ground_at(player.pos2))
	player.vel2 += (player.pos2 - n.pos2).normalized() * 3.0


func _strike_lands(id: String, w: Dictionary, res: Dictionary) -> void:
	for e in heists.strike(player, _interior, []):
		_heist_event(e)
	res.hits = res.hits.filter(func(h): return (h.npc == null or is_instance_valid(h.npc)) and (h.vehicle == null or is_instance_valid(h.vehicle)))
	if not res.hits.is_empty():
		sound.play("punch")
		# Micro-pause à l'impact : le coup « porte ».
		Controls.rumble(0.3, 0.6, 0.12)
		_impact(0.06, 0.12)
		effects.star(res.hits[0].point, _ground_at(res.hits[0].point))
		var move: Dictionary = FigureBrawl.DATA.MOVES.get(res.get("move", ""), {})
		for h in res.hits:
			if h.npc and h.npc.model.role != "":
				h.npc.model.vital().hit(h.npc.pos2 - player.pos2, 0.5, move.get("where", ""), move.get("side", 0.0))
		npcs.alarm(res.hits[0].point, 8.0, NpcManager.LINES.brawl)
	_hurt_by(w, res)


func _hurt_by(w: Dictionary, res: Dictionary) -> void:
	for h in res.hits:
		if h.npc and w.kind != "gun" and (heists.takedown(h.npc, player.pos2) or coups.villas.takedown(h.npc, player.pos2) or places.cave.takedown(h.npc, player.pos2)):
			# Garde assommé par derrière : il ne donne pas l'alerte.
			sound.play("punch")
			hud.toast("Garde assommé." if h.npc.has_meta("heist_guard") else "Assommé, sans un bruit.", 1.5)
			continue
		if h.npc:
			var dmg: float = h.damage
			var knock: bool = w.get("knock", false)
			# Coups enchaînés : le troisième coup de suite est un coup fort qui fait tomber.
			if w.get("combo", false) and player.combo_hit():
				dmg *= 1.8
				knock = true
				effects.star(h.point, _ground_at(h.point))
				_impact(0.09, 0.3)
				Controls.rumble(0.5, 0.9, 0.18)
			var blow: String = FigureBrawl.DATA.MOVES.get(res.get("move", ""), {}).get("push", "fist")
			h.npc.struck = {"gun": "bullet", "stun": "taser", "melee": player.weapon if player.weapon in ["bat", "wrench"] else blow}.get(w.kind, "fist")
			npcs.hurt(h.npc, dmg, player.pos2, knock, w.get("stun", 0.0))
		elif h.vehicle:
			(h.vehicle as Vehicle).shot(h.damage, h.point, true)


## Une balle est-elle prête ? Arme vide : il la recharge, et ne peut pas tirer pendant ce temps. S'il ne
## faisait que compléter une arme encore garnie, tirer interrompt le geste.
func _can_fire(id: String) -> bool:
	var n := player.loaded(id)
	if n < 0:
		return true
	if n == 0:
		if player.start_reload(id):
			sound.play("reload_out", -10.0)
		return false
	if player.reload_t >= 0.0:
		if player.reload_empty:
			# L'arme était vide : on attend qu'il l'ait relevée.
			return false
		player.reload_t = -1.0
	return true


func _refill_gun(delta: float) -> void:
	match player.step_reload(delta, player.vehicle == null and player.speed() > Player.WALK * 1.1):
		"start": sound.play("reload_out", -10.0)
		"in":
			sound.play("reload_in", -9.0)
			Controls.rumble(0.2, 0.0, 0.05)


## Fumigène lancé : le nuage cache tout ce qui est dedans ou derrière (police, témoins).
func _throw_smoke(at: Vector2, w: Dictionary) -> void:
	# Pour le jeu, le nuage est là tout de suite ; à l'écran, la boîte vole, rebondit deux fois et se met à fumer.
	police.smoke.add(at, float(w.smoke), float(w.smoke_time))
	var leaves := float(FigureTasks.DATA.TASK.toss[0]) + float(FigureTasks.DATA.TASK.toss[1]) * 0.5
	hands.later(leaves, func() -> void:
		var box := Node3D.new()
		player.model._weapon_mesh(box, "smoke")
		effects.can(box, player.model.hand_point(), Vector3(at.x, _ground_at(at), at.y), float(w.smoke_time), func(k: int) -> void:
			city_audio.play_at("can_bounce", at, -6.0 - 6.0 * k, player.pos2, 26.0)
			effects.dust(at, _ground_at(at))))
	_smoke_puff_t = maxf(_smoke_puff_t, leaves + Effects.LOB)
	hands.later(leaves + Effects.LOB, func() -> void: sound.play("smoke", -8.0))


var _smoke_puff_t := 0.0
## Bouffées de fumée des nuages en cours (affichage).
func _draw_smoke(delta: float) -> void:
	_smoke_puff_t -= delta
	if _smoke_puff_t > 0.0:
		return
	_smoke_puff_t = 0.22
	for c in police.smoke.clouds:
		var r := Smoke.radius_of(c)
		if r < 0.4 or (c.pos as Vector2).distance_to(player.pos2) > 120.0:
			continue
		for k in 3:
			var off := Vector2.from_angle(randf() * TAU) * randf() * r * 0.8
			effects.smoke_puff(c.pos + off, _ground_at(c.pos + off), r * randf_range(0.45, 0.75))


## À couvert (lot D) : immobile contre un mur ou une voiture pendant une poursuite (ou en visant),
## le joueur s'accroupit ; l'abri arrête les balles qui viennent de son côté.
var _cover_pause := 0.0
var _cover_told := false
func _update_cover(move: Vector2) -> void:
	_cover_pause = maxf(0.0, _cover_pause - get_physics_process_delta_time())
	var want := player.vehicle == null and player.alive and player.stun_time <= 0.0 and player.roll_time <= 0.0 \
		and move.length() < 0.2 and _cover_pause <= 0.0 and (police.stars > 0 or Input.is_action_pressed("aim") or _gang_threat())
	var dir := Vector2.ZERO
	if want:
		for k in 8:
			var d := Vector2.from_angle(k * TAU / 8.0)
			if world.blocked(player.pos2 + d * 0.85, 0.1):
				dir += d
		for v in vehicles:
			if v == player.vehicle or v.two_wheels:
				continue
			for c in v.contact_circles():
				var to: Vector2 = c - player.pos2
				if to.length() < Combat.CAR_RADIUS + 0.9:
					dir += to.normalized()
	player.cover = want and dir.length() > 0.3
	player.cover_dir = dir.normalized() if player.cover else Vector2.ZERO
	if player.cover and not _cover_told:
		_cover_told = true
		hud.toast("À couvert : l'abri arrête les balles.", 2.0)


## Saut. Le bouton du bas sert aussi à valider et à fermer les menus : un appui qui vient d'un menu ne fait
## pas sauter, il faut d'abord le relâcher.
var _jump_tick := 0
var _jump_lock := false
func _jump_input() -> void:
	var now := Engine.get_physics_frames()
	if now - _jump_tick > 1:
		_jump_lock = true
	_jump_tick = now
	if _jump_lock:
		_jump_lock = Input.is_action_pressed("jump")
		return
	if Controls.just("jump") and _busted < 0 and port.cab.is_empty():
		if player.swimming:
			player.toggle_dive()
			return
		if places.coves.jump():
			return
		var ground := not player.jumping
		player.ask_jump()
		if ground and player._can_jump():
			sound.play("roll", -14.0, 0.1)


## Les pieds retouchent terre : un pas, un peu de poussière, un petit coup dans la manette.
func _landed(speed: float) -> void:
	if player.sea > Player.SWIM_FROM:
		return
	var k := clampf(speed / 7.5, 0.0, 1.0)
	city_audio.step_now(player, k)
	player.model.bounce(k)
	if k > 0.5:
		Controls.rumble(0.25 * k, 0.1, 0.07)
		if _interior == null and is_nan(player.deck_y) and player.hop <= 0.0:
			effects.dust(player.pos2, _ground_at(player.pos2))


## Un membre de gang se bat contre le joueur, tout près.
func _gang_threat() -> bool:
	for n in npcs.npcs:
		if n.alive and n.state == Npc.State.FIGHT and n.pos2.distance_to(player.pos2) < 20.0:
			return true
	return false


## Tir depuis la voiture (lot D) : Rond (ou F) tire par la fenêtre avec un pistolet,
## un revolver ou le pistolet-mitrailleur, sur la menace la plus proche (agents, gangs, voitures de police).
func _driveby_input() -> void:
	var car := player.vehicle
	if car.two_wheels or not (Input.is_action_pressed("driveby") or _debug_driveby) or player.attack_cooldown > 0.0:
		return
	var id := player.weapon
	if not WEAPONS[id].get("driveby", false):
		id = ""
		for k in ["smg", "revolver", "pistol"]:
			if player.owns(k) and int(player.ammo.get(k, 0)) > 0:
				id = k
				break
		if id == "":
			if Controls.just("driveby"):
				hud.toast("Pour tirer par la fenêtre : pistolet, revolver ou pistolet-mitrailleur.", 2.0)
			return
		player.weapon = id
	var w: Dictionary = WEAPONS[id]
	player.attack_cooldown = float(w.cooldown) * 1.15
	if int(player.ammo.get(id, 0)) <= 0:
		if Controls.just("driveby"):
			hud.toast("Plus de balles.", 1.2)
		return
	if not _can_fire(id):
		return
	player.spend(id)
	var target: Variant = _driveby_target(float(w.range))
	var aim: float = car.heading + PI / 2.0
	var locked: Npc = null
	if target is Npc:
		locked = target
		aim = (locked.pos2 - car.pos2).angle()
	elif target is Vehicle:
		aim = ((target as Vehicle).pos2 - car.pos2).angle()
	# La balle part de la portière du côté visé.
	var side := car.left_side() if car.left_side().dot(Vector2.from_angle(aim)) > 0 else -car.left_side()
	var from := car.pos2 + side * 1.1
	var res := combat.strike(from, aim, id, npcs.npcs, vehicles, car, locked)
	sound.play(id, -6.0)
	Controls.rumble(0.3, 0.4, 0.06)
	effects.muzzle(from, 1.3)
	for t in res.traces:
		effects.tracer(t[0], t[1], Color(1.0, 0.95, 0.7, 0.9), 1.3)
		effects.puff(t[1])
		street.shot(t[0], t[1])
	rescue.strike(from, aim, res.traces, id)
	coups.strike(from, res.traces)
	places.strike(res.traces)
	npcs.alarm(car.pos2, 34.0, NpcManager.LINES.gunfire, "shot")
	police.crime("gunfire", car.pos2)
	for h in res.hits:
		if h.npc:
			npcs.hurt(h.npc, h.damage, from, w.get("knock", false))
		elif h.vehicle:
			(h.vehicle as Vehicle).shot(h.damage, h.point, true)


## La cible du tir par la fenêtre : un agent ou un membre de gang qui poursuit, sinon une voiture de
## police, sinon le passant le plus proche dans l'axe. null si personne à portée.
func _driveby_target(reach: float) -> Variant:
	var car := player.vehicle
	var best: Variant = null
	var best_score := INF
	for n: Npc in npcs.npcs:
		if not n.alive or not n.visible or n.state == Npc.State.FIXED or n.state == Npc.State.KNOCKED:
			continue
		var d := n.pos2.distance_to(car.pos2)
		if d > reach or d < 1.5 or not police.can_see(car.pos2, n.pos2):
			continue
		var threat := n.police and n.state == Npc.State.CHASE or n.state == Npc.State.FIGHT
		var score := d * (0.4 if threat else 1.0) * (1.0 + 0.3 * absf(angle_difference(car.heading, (n.pos2 - car.pos2).angle())))
		if score < best_score:
			best_score = score
			best = n
	if best != null and (best as Npc).police or best != null and (best as Npc).state == Npc.State.FIGHT:
		return best
	for u in police.units:
		var v: Vehicle = u.v
		if is_instance_valid(v) and v != car and v.pos2.distance_to(car.pos2) < reach and police.can_see(car.pos2, v.pos2):
			return v
	return best


## Choc violent à deux-roues (ou en jet-ski) : le joueur passe par-dessus le guidon.
func _thrown_off() -> void:
	var car := player.vehicle
	if car == null or car.thrown <= 0.0:
		return
	var strength := car.thrown
	var dir := car.forward
	car.thrown = 0.0
	var way := car.motion
	_exit_vehicle()
	if car is Boat:
		# Du jet-ski, on finit à l'eau : une gerbe, et on nage.
		Flight.launch(player, dir * strength * 0.55, 2.2 + strength * 0.16, strength)
		player.hurt(strength * 0.8)
		Controls.rumble(0.5, 0.8, 0.3)
		sound.play("punch", -10.0)
		return
	car.fallen = true
	if car.motorbike:
		# Elle continue sans lui, couchée, en raclant, et tourne sur elle-même.
		car.push = way * 0.1
		car.push_spin = 2.4 if randf() < 0.5 else -2.4
		city_audio.play("metal_tear", -8.0)
	player.struck = "throw"
	Flight.launch(player, dir * strength * 0.7, 2.5 + strength * 0.2, strength * 1.2)
	player.facing = (-dir).angle()
	player.stun_time = maxf(player.stun_time, 1.4)
	player.stunned_by = "fall"
	player.hurt(strength * 3.0 * rides.soften())
	hud.flash_hurt()
	Controls.rumble(0.6, 1.0, 0.4)
	_impact(0.08, 0.6)
	sound.play("punch", -6.0)


## Une voiture lancée percute le joueur à pied : il est projeté.
func _run_over_player() -> void:
	if player.vehicle or not player.alive or player.air > 0.0 or player.stun_time > 0.3:
		return
	for v in vehicles:
		if absf(v.speed) < 5.0 or (v.two_wheels and not v.motorbike):
			continue
		for c in v.contact_circles():
			var d := player.pos2 - c
			if d.length() > v.spec.width / 2.0 + Player.RADIUS + 0.15:
				continue
			var speed := absf(v.speed)
			var nrm := d.normalized() if d.length() > 0.01 else v.left_side()
			player.struck = "car"
			Flight.launch(player, nrm * speed * 0.4 + v.forward * signf(v.speed) * speed * 0.6, clampf((speed - 4.0) * 0.55, 1.0, 8.0), speed)
			player.facing = (v.pos2 - player.pos2).angle()
			player.stun_time = 1.6
			player.stunned_by = "fall"
			player.hurt((speed - 3.0) * RULES.RUN_OVER_DAMAGE * 0.6)
			hud.flash_hurt()
			Controls.rumble(0.6, 1.0, 0.4)
			_impact(0.08, 0.6)
			sound.play("punch", -4.0)
			v.speed *= 0.85
			return


## Visée verrouillée (gâchette gauche ou C, à pied) : on garde la même cible, on lui fait face en se
## déplaçant ; un coup sec du stick droit passe à la cible voisine à gauche ou à droite.
func _update_lock() -> void:
	var w: Dictionary = WEAPONS[player.weapon]
	var reach: float = maxf(float(w.range) * 1.3, 8.0)
	var aiming := (Input.is_action_pressed("aim") or _debug_aim) and player.vehicle == null and player.alive \
		and player.stun_time <= 0.0 and not player.acting
	player.model.gestures().aiming = aiming
	if not aiming:
		_lock = null
	else:
		if _lock and (not _lock.alive or not _lock.visible or _lock.pos2.distance_to(player.pos2) > reach * 1.4):
			_lock = null
		var cands: Array = npcs.npcs.filter(func(n: Npc) -> bool:
			return n.alive and n.visible and n.state != Npc.State.FIXED and n.pos2.distance_to(player.pos2) < reach \
				and (n == _lock or ViewFrame.holds(player.pos2, n.pos2)) \
				and world.clear_path(player.pos2, n.pos2, 0.05))
		if _lock == null and not cands.is_empty():
			var best_score := INF
			for n: Npc in cands:
				var to: Vector2 = n.pos2 - player.pos2
				var score := to.length() * (1.0 + absf(angle_difference(player.facing, to.angle())))
				if score < best_score:
					best_score = score
					_lock = n
		# Changer de cible : stick droit poussé d'un coup (pas tenu).
		var flick := Controls.look_side()
		if _lock and absf(flick) > 0.7 and not _lock_flick:
			var side := signf(flick)
			var best: Npc = null
			var best_d := INF
			for n: Npc in cands:
				if n == _lock:
					continue
				var lat: float = (n.pos2 - _lock.pos2).dot(camera.right2()) * side
				if lat > 0.2 and lat < best_d:
					best_d = lat
					best = n
			if best:
				_lock = best
				Controls.rumble(0.2, 0.0, 0.05)
		_lock_flick = absf(flick) > 0.4
		if _lock:
			player.facing = lerp_angle(player.facing, (_lock.pos2 - player.pos2).angle(), 0.35)
			player.model.rotation.y = -player.facing
	_lock_mark.visible = _lock != null
	if _lock:
		_lock_mark.position = Vector3(_lock.glide.pos.x, _ground_at(_lock.pos2) + 2.45 + sin(_time * 6.0) * 0.08, _lock.glide.pos.y)
		_lock_mark.rotation.y += 0.05


## Une arme braquée : celui qu'on vise s'en aperçoit (StreetFear) ; un conducteur arrêté devant le canon aussi (Traffic).
func _threaten(delta: float) -> void:
	if not player.model.gestures().aiming or player.weapon == "fists":
		npcs.street.aimed(null, false, delta)
		return
	var gun: bool = WEAPONS[player.weapon].kind == "gun"
	npcs.street.aimed(_lock, gun, delta)
	if not gun or _lock != null:
		return
	var best: Vehicle = null
	var bd: float = StreetFear.DATA.CARS.aim
	for v in vehicles:
		if v.driver.is_empty() or v.kind != "traffic":
			continue
		var to := v.pos2 - player.pos2
		if to.length() < bd and absf(angle_difference(player.facing, to.angle())) < 0.35:
			bd = to.length()
			best = v
	if best and traffic.hold_up(best, player.pos2, delta):
		# Et toute la rue le voit faire.
		npcs.street.heard(player.pos2, "gun")
		police.caught("threat", player.pos2)


## Ce que la rue vient de vivre (StreetFear).
func _street_events() -> void:
	for e in npcs.street.events:
		match String(e.kind):
			"held":
				police.caught("threat", player.pos2)
			"mugged":
				var n: Npc = e.npc
				player.dirty += int(e.amount)
				effects.twinkle(n.pos2, _ground_at(n.pos2))
				sound.play("buy", -10.0)
				hud.toast("+%d € (argent sale)" % e.amount, 2.2)
				_save()
			"cars":
				traffic.scare(e.at)
			"body":
				rescue.crowd.watch("body%d" % e.npc.get_instance_id(), e.npc.pos2, StreetFear.DATA.BODY.crowd)
	npcs.street.events.clear()


## Ce qui se passe en ce moment, pour les phrases des passants (StreetTalk).
func _talk_of_the_town() -> void:
	var now: Array[String] = []
	if police.stars > 0:
		now.append("wanted")
	if player.weapon != "fists" and player.vehicle == null:
		now.append("armed")
	if player.mask_on:
		now.append("masked")
	if swim_side.drip > 0.0:
		now.append("soaked")
	if weather.kind == "storm":
		now.append("storm")
	elif weather.rain > 0.2:
		now.append("rain")
	var h := clock.hour
	now.append("night" if h >= 21.0 or h < 6.0 else ("morning" if h < 11.0 else ("noon" if h < 15.0 else ("evening" if h > 18.0 else "day"))))
	now.append(_district)
	if not npcs.street.dangers.is_empty():
		now.append("wary")
	if not rep.hostile_gangs().is_empty():
		now.append("hated")
	elif Reputation.NAMES.keys().any(func(id: String) -> bool: return rep.liked(id)):
		now.append("loved")
	if money_side.eco.rank >= 3:
		now.append("rich")
	npcs.talk.now = now


## Choc ressenti : micro-pause (le temps ralentit presque à l'arrêt pendant stop secondes, en temps
## réel) et secousse de la caméra. Les vibrations sont réglées à part (Controls.rumble).
var _stopping := false
## Le joueur encaisse : le corps part dans le sens du coup, la tête suit, il grimace, le souffle coupé.
func _flinch(from: Vector2, force: float, where := "", side := 0.0) -> void:
	if player.vehicle:
		return
	player.model.vital().hit(player.pos2 - from, force, where, side)
	sound.play("hurt_breath", -12.0, 0.1)


## Ce qui attire son regard : une menace d'abord, une voiture qui arrive, puis la personne à qui l'on peut parler
## ou le passant qu'il croise (deux secondes, on ne dévisage pas).
var _gaze: Node3D
var _gaze_t := 0.0
var _gaze_old: Node3D
var _breath_t := 0.0
var _idle_was := ""


func _find_gaze() -> Node3D:
	var at := player.pos2
	var best: Node3D = null
	var near := 14.0
	for n in npcs.npcs:
		if n.seen and n.state in [Npc.State.CHASE, Npc.State.FIGHT] and n.pos2.distance_to(at) < near:
			near = n.pos2.distance_to(at)
			best = n
	if best:
		return best
	for v in vehicles:
		var way := at - v.pos2
		if v.seen and absf(v.speed) > 3.5 and way.length() < 13.0 and way.normalized().dot(v.forward * signf(v.speed)) > 0.8:
			return v
	var talk := npcs.nearest_talkable(at)
	if talk and talk.state in [Npc.State.FIXED, Npc.State.TALK]:
		return talk
	near = 4.2
	var ahead := Vector2.from_angle(player.facing)
	for n in npcs.npcs:
		var to := n.pos2 - at
		if n.seen and n.alive and n != _gaze_old and to.length() < near and to.normalized().dot(ahead) > 0.1:
			near = to.length()
			best = n
	return best


## Deux grosses têtes ne se mélangent pas : à l'écran seulement, celui qui se tient contre le joueur est dessiné un
## peu plus loin. Pour le jeu (coups, distances, chemins), personne n'a bougé.
func _elbow_room(n: Npc) -> Vector2:
	# (Un personnage de scène à qui l'on parle ou que l'on aide : pareil, à portée de main.)
	var plays := n.state == Npc.State.WORK and n.has_meta("scene") and player.vel2.length() < 1.0
	if player.vehicle or not n.alive or not (plays or n.state in [Npc.State.FIGHT, Npc.State.CHASE, Npc.State.WALK, Npc.State.IDLE]) or n.has_meta("cuffing") or _busted >= 0.0:
		return Vector2.ZERO
	var off := n.glide.pos - player.glide.pos
	var d := off.length()
	# À la bagarre, il faut la place d'envoyer un poing.
	var room := FigureActs.HEADS if not plays else FigureActs.HEADS - 0.1
	if n == _spar or n.state == Npc.State.FIGHT and n.model.acts and n.model.acts.brawl and n.model.acts.brawl.up() > 0.0:
		room = FigureBrawl.DATA.SPACE
	if d > room or d < 0.05:
		return Vector2.ZERO
	var by := off / d * (room - d)
	return Vector2.ZERO if world.blocked(n.pos2 + by, 0.3) else by


## Pareil entre passants : quand la foule se resserre, chacun est dessiné un peu à l'écart de ses voisins (au plus SPREAD m).
const CALM_ROOM := 1.2
const SPREAD := 0.45
const MINGLE := [Npc.State.WALK, Npc.State.IDLE, Npc.State.CHAT, Npc.State.STARTLED, Npc.State.FLEE]
var _crowd: Array[Npc] = []
var _look_round := 0


func _apart(n: Npc) -> Vector2:
	if not n.state in MINGLE or not n.alive:
		return Vector2.ZERO
	var by := Vector2.ZERO
	for o in _crowd:
		if o == n or not is_instance_valid(o):
			continue
		var off := n.glide.pos - o.glide.pos
		var d := off.length()
		if d >= CALM_ROOM:
			continue
		# (Pile l'un sur l'autre : chacun part de son côté.)
		by += (off / d if d > 0.05 else Vector2.RIGHT.rotated(n.id_number() * 2.4)) * (CALM_ROOM - d) * 0.5
	by = by.limit_length(SPREAD)
	return Vector2.ZERO if by == Vector2.ZERO or world.blocked(n.pos2 + by, 0.3) else by


## Celui sur qui le joueur vient de frapper à mains nues, et pour combien de temps encore (s).
var _spar: Npc
var _spar_t := 0.0


## Les poings montent quand la bagarre approche, et restent levés un moment après le dernier coup.
func _guard_up(delta: float) -> void:
	_spar_t -= delta
	if _spar_t <= 0.0 or not is_instance_valid(_spar):
		_spar = null
	if player.weapon != "fists" or player.vehicle or not player.alive or player.carrying != "" or player.speed() > Player.WALK * 1.1:
		return
	var near: float = FigureBrawl.DATA.NEAR
	var threat := _lock != null and is_instance_valid(_lock) and _lock.pos2.distance_to(player.pos2) < near
	if not threat:
		threat = npcs.npcs.any(func(n: Npc) -> bool: return n.state == Npc.State.FIGHT and n.pos2.distance_squared_to(player.pos2) < near * near)
	if threat:
		var fists := player.model.gestures().fists()
		fists.ready = maxf(fists.ready, 0.3)


func _live(delta: float) -> void:
	_guard_up(delta)
	var life := player.model.vital()
	life.calm = police.stars == 0 and _brawl <= 0.0 and _lock == null and robbery.active.is_empty() and not heists.touch() and not coups.touch() and _busted < 0.0
	life.wounded = clampf((Gestures.DATA.WOUNDED - player.health / RULES.PLAYER_HEALTH) * 8.0, 0.0, 1.0) if player.alive else 0.0
	_gaze_t += delta
	if not is_instance_valid(_gaze):
		_gaze = null
	if Engine.get_process_frames() % 10 == 0 and player.vehicle == null:
		var to := _find_gaze()
		if to != _gaze and (_gaze_t > 0.7 or to is Vehicle):
			_gaze = to
			_gaze_t = 0.0
		elif _gaze is Npc and _gaze_t > 2.0 and (_gaze as Npc).state == Npc.State.WALK:
			_gaze_old = _gaze
	life.look_at = Vector3.INF
	if _gaze:
		var body: Node3D = _gaze.model
		life.look_at = body.global_position + Vector3.UP * (1.0 if _gaze is Vehicle else 1.6)
	if life.waiting() != _idle_was:
		_idle_was = life.waiting()
		if _idle_was in ["scarf", "cuff", "dust"]:
			sound.play("draw_cloth", -24.0, 0.1)
	# Le souffle court, blessé.
	_breath_t -= delta
	if life.wounded > 0.5 and _breath_t <= 0.0 and player.vehicle == null:
		_breath_t = 2.7
		sound.play("breath_tired", -22.0, 0.08)


func _impact(stop: float, shake: float) -> void:
	_shake = maxf(_shake, shake)
	if stop <= 0.0 or _stopping or get_tree().paused:
		return
	_stopping = true
	Engine.time_scale = 0.06
	await get_tree().create_timer(stop, true, false, true).timeout
	Engine.time_scale = 1.0
	_stopping = false


## Voitures en feu et explosions.
## Un quartier calme (campagne, village) a moins de passants et de voitures que la ville.
func _set_district_life() -> void:
	var d := world.district(player.street)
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
	blow_up(v.pos2, v.blame > 0.0 or v == player.driven, v)


## Le souffle d'une explosion : une voiture (v), ou une pompe de la station.
func blow_up(at: Vector2, by_player: bool, v: Vehicle = null) -> void:
	var radius: float = RULES.EXPLOSION_RADIUS
	effects.explosion(at, _ground_at(at))
	sound.play("boom", 0.0)
	_shake = 1.0 if player.pos2.distance_to(at) < 40.0 else 0.4
	var near := clampf(1.0 - player.pos2.distance_to(at) / 60.0, 0.0, 1.0)
	Controls.rumble(near, near, 0.3 + 0.5 * near)
	if near > 0.6:
		_impact(0.1, 1.0)
	props.blast(at, radius * 1.4, 9.0)
	street.blast(at, radius * 1.4, 9.0)
	if v:
		v.speed = 0.0
	if v and player.vehicle == v:
		_exit_vehicle()
		player.hurt(999.0)
	var d := player.pos2.distance_to(at)
	if d < radius and player.alive:
		player.hurt(RULES.EXPLOSION_DAMAGE * (1.0 - d / radius))
		var k := 1.0 - d / radius
		player.struck = "blast"
		Flight.launch(player, (player.pos2 - at).normalized() * 9.0 * k, 6.0 * k, 8.0 * k)
		player.stun_time = maxf(player.stun_time, 1.2 * (1.0 - d / radius))
		player.stunned_by = "fall"
		hud.flash_hurt()
	for n: Npc in npcs.npcs.duplicate():
		if not n.alive or n.state == Npc.State.FIXED:
			continue
		var dn := n.pos2.distance_to(at)
		if dn < radius:
			n.struck = "blast"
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
	places.blast(at, radius, by_player)
	birds.scare(at, 80.0)
	npcs.alarm(at, 50.0, NpcManager.LINES.gunfire, "blast")
	if by_player:
		police.crime("explosion", at)


## K.-O. : la figurine tombe, fondu au blanc, réveil au dispensaire (frais payés sur l'argent).
func _knocked_out(delta: float) -> void:
	if player.down_time < 0.05 and not missions.active.is_empty():
		_mission_events(missions.fail("Tu es tombé·e K.-O."))
	player.down_time += delta
	if player.down_time > 1.6:
		hud.blackout(true)
	if player.down_time > 3.4:
		var h: Dictionary = ZONE.hospital
		var fee := mini(int(floor(player.purse() * RULES.HOSPITAL_FEE)), Economy.DATA.HOSPITAL_CAP)
		player.pay(fee)
		player.health = RULES.PLAYER_HEALTH
		player.down_time = -1.0
		player.since_hurt = 99.0
		_wake_at(h)
		var lost := player.drop_loot()
		var lines := ["Réveil au %s." % h.name, "Frais de soins : %d €" % fee]
		if lost > 0:
			lines.append("Butin perdu : %d €" % lost)
		hud.recap("K.-O.", lines, Color("#d4475a"))
		_save()


var _busted_with_goods := false


## Réveil quelque part (dispensaire, commissariat) : la poursuite est finie.
func _wake_at(spot: Dictionary) -> void:
	if player.vehicle:
		_exit_vehicle()
	harbor_side.reset(_busted_with_goods)
	farm_side.reset()
	streets.reset()
	strangers.reset()
	races.reset()
	rescue.reset()
	coups.reset()
	places.reset()
	halls.reset()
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
	if _interior == null or player.vehicle or player.weapon == "fists" or money_side.owns(_interior) or not robbery.robbable(_interior):
		return null
	var k := npcs.keeper_of(_interior)
	return k if k and k.visible else null


func _robbery_event(e: Dictionary) -> void:
	match e.kind:
		"cash":
			player.dirty += int(e.amount)
		"alarm":
			police.alarm(String(e.get("crime", "robbery")), world.halls.street(e.pos))
			if halls.inside():
				police.last_known = world.halls.hall(player.pos2).entry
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
	if halls.event(e):
		return
	match String(e.kind):
		"toast":
			hud.toast(e.text, float(e.get("time", 2.5)))
		"sound":
			sound.play(String(e.name), float(e.get("db", 0.0)))
		"touch":
			hud.hands.blink(bool(e.good))
			Controls.rumble(0.9 if e.good else 0.2, 0.2 if e.good else 0.9, 0.12)
		"scouted":
			_save()
		"shards":
			effects.puff(e.pos)
			effects.star(e.pos, _ground_at(e.pos))
		"loot":
			_save.call_deferred()
			hands.loot(e)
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
			if halls.inside():
				# Ils savent qu'il est dans la banque : on l'y cherche.
				police.last_known = world.halls.hall(player.pos2).entry
			if halls.inside() or world.interior_at(player.pos2) != null:
				halls.ring(player.pos2)
				if e.has("site") and heists.sites[e.site].open and halls.inside() and String(e.get("text", "")) != "La charge a tout réveillé !":
					city_audio.play_at("crowd_cry", player.pos2, -9.0, player.pos2, 50.0)
			else:
				halls.ring(e.pos)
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
			if s2.power_off > 0.0 and player.pos2.distance_to(s2.street) < 30.0:
				site = s2
		if site.is_empty():
			return ""
	var parts := []
	if not site.drill.is_empty():
		parts.append("Perceuse %d %%%s" % [int(heists.drill_progress(site) * 100.0), " · coincée !" if site.drill.jammed else ""])
	if float(site.shutter_t) >= 0.0:
		parts.append("Rideau de fer dans %d s" % ceili(site.shutter_t))
	elif site.shutter:
		parts.append("Rideau baissé")
	if not site.alarm and site.heat > 0.05:
		parts.append("Repéré à %d %%" % int(clampf(site.heat, 0.0, 1.0) * 100.0))
	if float(site.director_t) >= 0.0:
		parts.append("Le directeur ouvre le coffre… %d s" % ceili(RULES.DIRECTOR_TIME - float(site.director_t)))
	if site.power_off > 0.0:
		parts.append("Courant coupé : %d s" % ceili(site.power_off))
	if site.alarm:
		parts.append("ALARME")
	return "  ·  ".join(parts)


## Le geste en cours au-dessus du joueur (avec ses vibrations), et la fiche du coup quand on s'approche.
func _heist_screen() -> void:
	var hand := heists.touch() if heists.touch() else coups.touch()
	hud.hands.show_hand(hand, Controls.pad("action") if Controls.last_device == "gamepad" else "E", Controls.pad("roll") if Controls.last_device == "gamepad" else "Ctrl")
	if hand:
		var at := camera.unproject_position(Vector3(player.glide.pos.x, _ground_at(player.pos2) + 2.4, player.glide.pos.y))
		hud.hands.position = (at - Vector2(hud.hands.size.x / 2.0, hud.hands.size.y + 14.0)).clamp(Vector2(8, 8), get_viewport().get_visible_rect().size - hud.hands.size)
		var b := hand.buzz()
		if b != Vector2.ZERO:
			Controls.rumble(b.x, b.y, 0.08)
	hud.dance.show_dance(places.club.dance, Controls.pad("jump") if Controls.last_device == "gamepad" else "Espace", Controls.pad("roll") if Controls.last_device == "gamepad" else "Ctrl")
	if places.club.dance:
		var room := get_viewport().get_visible_rect().size
		hud.dance.position = Vector2((room.x - hud.dance.size.x) / 2.0, room.y - hud.dance.size.y - 26.0)
	hud.table.show_table(places.palace.play, Controls.pad("action") if Controls.last_device == "gamepad" else "E", Controls.pad("roll") if Controls.last_device == "gamepad" else "Ctrl")
	if places.palace.play:
		var room := get_viewport().get_visible_rect().size
		hud.table.position = Vector2((room.x - hud.table.size.x) / 2.0, room.y - hud.table.size.y - 26.0)
	var near := {}
	if player.vehicle == null and _interior == null and police.stars == 0 and player.alive:
		for id: String in heists.order:
			var site: Dictionary = heists.sites[id]
			if player.pos2.distance_to(site.street) < 9.0 and not money_side.eco.has(id):
				near = heists.card(id, player)
	hud.set_heist_card(near)


## Mettre ou retirer le masque. Retiré hors de vue sans avoir été reconnu : la police perd ta trace.
func _toggle_mask() -> void:
	if not player.has_mask():
		hud.toast("Tu n'as pas de masque. La Maison Bobine en vend.", 2.5)
		return
	player.set_mask(not player.mask_on)
	hands.mask()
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


## Une porte de casse vient de bouger : le coup sec du pied-de-biche, ou le souffle du coffre.
func _door_swung(kind: String, at: Vector2, hard: bool) -> void:
	var y := world.relief_at(at)
	if kind == "shutter":
		sound.play("crash", -6.0)
		city_audio.play_at("shutter", at, -4.0, player.pos2, 40.0)
		for k in 5:
			effects.dust(at + Vector2(randf_range(-1.0, 1.0), randf_range(-0.1, 0.4)), y)
		_shake = maxf(_shake, 0.15)
	elif kind == "vault_door":
		sound.play("vault_open", -8.0)
		for k in 4:
			effects.dust(at + Vector2(randf_range(-0.9, 0.9), randf_range(-0.4, 0.4)), y)
		_shake = maxf(_shake, 0.18)
	elif hard:
		effects.sparks(at, y + 0.4, 0.6)
		effects.puff(at)
		Controls.rumble(0.8, 0.5, 0.16)
		_shake = maxf(_shake, 0.2)


func _open_fence(n: Npc) -> void:
	hands.meet(n)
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
	player.dirty += pay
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
	player.dirty += pay
	sound.play("buy")
	hud.toast("Marchandise écoulée : +%d €." % pay, 2.5)
	shop.crates = harbor_side.offer()
	shop.refresh(player)
	_save()


func _buy_tip(id: String, tip: String) -> void:
	var price := heists.tip_price(heists.sites[id], tip)
	if price < 0 or not player.can_pay(price):
		return
	player.pay(price)
	heists.buy_tip(heists.sites[id], tip)
	hands.bought()
	sound.play("buy")
	shop.refresh(player)
	_save()


func _buy_tool(id: String) -> void:
	var price := int(RULES.TOOLS[id][1])
	if not player.can_pay(price) or player.tools.has(id):
		return
	player.pay(price)
	player.tools.append(id)
	hands.bought()
	sound.play("buy")
	shop.refresh(player)
	_save()


# ————————————————————————— Garage clandestin —————————————————————————

## On arrive sur l'aire du garage : le garagiste fait son offre (ou refuse).
## Ce qu'on lui amène : la voiture qu'on conduit, ou celle qui pend au crochet de la dépanneuse (étape 41).
func _offered_car() -> Vehicle:
	var v := player.vehicle
	if v and v.style == "depanneuse" and coups and coups.tow.held == "car" and coups.tow.link.fine() and coups.tow.truck == v:
		return coups.tow.link.load
	return v


func _garage(delta: float) -> void:
	chop.update(delta)
	var car := _offered_car()
	var inside := car != null and chop.in_area(player.vehicle)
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
	var car := _offered_car()
	return car != null and not car.has_meta("loan") and chop.in_area(player.vehicle) and absf(player.vehicle.speed) < 2.0 \
		and chop.refusal(car, police.stars, jobs.order_matches(car.color)) == ""


func _sell_car() -> void:
	var v := _offered_car()
	var hung := v != player.vehicle
	var bonus := jobs.complete_order() if jobs.order_matches(v.color) else 0
	var paid := chop.sell(v) + bonus
	if hung:
		coups.tow._stow()
	else:
		_exit_vehicle()
	police.vehicle_taken(v)
	_remove_vehicle(v)
	_in_garage = false
	player.dirty += paid
	sound.play("buy")
	hud.toast("Voiture vendue : %d €%s" % [paid, " (commande livrée)" if bonus > 0 else ""], 2.5)
	var gege := npcs.garage_keeper()
	if gege:
		gege.say(gege.pick_line(ChopShop.LINES.thanks), 2.5, true)
	_save()


# ————————————————————————— Petits boulots —————————————————————————

func _talk_contact(n: Npc) -> void:
	n.facing = (player.pos2 - n.pos2).angle()
	var offers := missions.offers(String(n.get_meta("contact")), rep)
	if not offers.is_empty():
		_offer_mission(offers[0])
		return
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
		"tow":
			return String(jobs.active.text) if jobs.active.text != "" else "dépannage, %s" % jobs.active.place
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
			player.pay(mini(int(e.cost), player.purse()))
			hud.toast("Conteneur perdu : −%d €. Encore un et Marius te renvoie." % e.cost, 3.0)
		"broken":
			player.pay(mini(int(e.cost), player.purse()))
			hud.toast("Palette cassée : −%d €. Encore %d et Marius te renvoie." % [e.cost, e.left], 3.0)
		"paid":
			if String(e.get("contact", "")) in MoneyGame.HONEST:
				player.money += int(e.pay)
			else:
				player.dirty += int(e.pay)
			sound.play("buy")
			if e.has("npc") and is_instance_valid(e.npc):
				(e.npc as Npc).say(e.line, 2.5, true)
			if e.has("boss") and npcs.contact(e.contact):
				npcs.contact(e.contact).say(npcs.contact(e.contact).pick_line(e.boss), 4.0, true)
			hud.toast("Boulot fait : +%d €" % e.pay, 2.5)
			if String(e.get("contact", "")) == "gaston":
				_rep_change("melon", 3)
			_save()
		"failed":
			sound.play("punch", -16.0)
			hud.toast(e.reason, 3.0)


## « ! » rouge qui bondit au-dessus de quelqu'un qui vient de nous repérer.
var _spots: Array[Label3D] = []


func _spot_marks() -> void:
	var who: Array = npcs.fright.spotters.keys()
	while _spots.size() < who.size():
		var l := Label3D.new()
		l.text = "!"
		l.font_size = 170
		l.pixel_size = 0.011
		l.outline_size = 30
		l.modulate = Color("#ff5a45")
		l.outline_modulate = Color("#fff4dc")
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		add_child(l)
		_spots.append(l)
	for i in _spots.size():
		var l := _spots[i]
		l.visible = i < who.size() and is_instance_valid(who[i])
		if not l.visible:
			continue
		var n: Npc = who[i]
		var left: float = npcs.fright.spotters[n]
		var t: float = Fright.DATA.MARK - left
		l.scale = Vector3.ONE * (1.0 + 0.7 * exp(-t * 9.0) * cos(t * 26.0)) * clampf(left * 5.0, 0.0, 1.0)
		l.position = n.position + Vector3(0, 3.0 + 0.35 * exp(-t * 7.0), 0)


## Repères du boulot : « ! » au-dessus des contacts libres, flèche qui flotte sur le but.
var _ask_mark: Label3D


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
		# ★ : une mission à proposer (passe avant les petits boulots « ! »).
		var offer := not missions.offers(c, rep).is_empty()
		mark.text = "★" if offer else "!"
		mark.visible = offer or jobs.available(c)
		mark.position = who.position + Vector3(0, 3.0 + sin(_time * 4.0) * 0.12, 0)
	# Une rencontre qui attend : un « ? » discret au-dessus de celui qui appelle.
	if _ask_mark == null:
		_ask_mark = Label3D.new()
		_ask_mark.text = "?"
		_ask_mark.font_size = 130
		_ask_mark.pixel_size = 0.01
		_ask_mark.outline_size = 22
		_ask_mark.modulate = Color("#a9dcc3")
		_ask_mark.outline_modulate = Color("#3a4a5a")
		_ask_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_ask_mark.no_depth_test = true
		add_child(_ask_mark)
	var ask := streets.mark()
	_ask_mark.visible = ask != Vector2.INF
	if _ask_mark.visible:
		_ask_mark.position = Vector3(ask.x, _ground_at(ask) + 3.0 + sin(_time * 4.0) * 0.12, ask.y)
	_spot_marks()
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
	var t := _objective()
	_job_arrow.visible = t != Vector2.INF
	if _job_arrow.visible:
		# (Au-dessus des têtes : le but est souvent quelqu'un.)
		var who_there: bool = streets.target() == t or strangers.target() == t or jobs.target() == t and jobs.active.kind == "debt"
		var h := (3.1 if who_there else 1.6) + _ground_at(t)
		_job_arrow.scale = Vector3.ONE * (0.55 if who_there else 1.0)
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


## Le but du moment : celui du boulot en cours, sinon le repère posé sur la carte.
func _objective() -> Vector2:
	var m := missions.target()
	if m != Vector2.INF:
		return m
	var t := jobs.target()
	if t != Vector2.INF:
		return t
	t = strangers.target()
	if t != Vector2.INF:
		return t
	t = streets.target()
	return t if t != Vector2.INF else waypoint


func _open_map() -> void:
	_update_minimap()
	menu.locked = true
	hud.visible = false
	get_tree().paused = true
	city_map.open(_minimap.state, waypoint)


## GPS : la route par les rues jusqu'au but, recalculée chaque seconde (ou quand le but change) ;
## arrivé à moins de 12 m du repère, il s'efface.
func _update_route(delta: float) -> void:
	if races.run:
		_route_t -= delta
		if _route_t <= 0.0:
			_route_t = 0.5
			_route = races.route()
			_route_goal = Vector2.INF
		return
	var goal := _objective()
	if goal == Vector2.INF:
		_route = PackedVector2Array()
		_route_goal = goal
		return
	if waypoint != Vector2.INF and goal == waypoint and player.street.distance_to(waypoint) < 12.0:
		waypoint = Vector2.INF
		_route = PackedVector2Array()
		hud.toast("Tu es arrivé.", 2.0)
		return
	_route_t -= delta
	if _route_t > 0.0 and goal == _route_goal:
		return
	_route_t = 1.0
	_route_goal = goal
	var pts := PackedVector2Array([player.pos2])
	for p in police.roads.route(player.street, goal):
		pts.append(p)
	pts.append(goal)
	_route = pts


## Les ombres portent jusqu'à tant de mètres au-delà du joueur, selon la qualité (étape 39) : rien n'est
## dessiné pour ce qui sort de l'image, et le recul du zoom ou de la voiture les emmène plus loin.
var _shadow_past := 36.0
## Argent au tour précédent (-1 : pas encore lu).
var _wealth := -1
## Secondes depuis le dernier coup (l'avance de la caméra attend que ce soit fini).
var _brawl := 0.0


## En visant, la vue glisse vers la cible (et recule au fusil de précision) ; poursuivi, elle recule un peu.
func _look_ahead() -> void:
	camera.aim = Vector2.ZERO
	camera.aim_far = 1.0
	if places.focus() != Vector2.INF:
		# Assis à une table, sur la piste : on se penche dessus.
		camera.aim = (places.focus() - player.pos2) * 0.5
		camera.aim_far = 0.62 if places.palace.play else 0.72
		if not places.rail.scope.is_empty():
			# La longue-vue du belvédère : la vue s'en va au-dessus de la ville.
			camera.aim = places.focus() - player.pos2
			camera.aim_far = places.rail.R.SCOPE.far
	elif places.outlook() != Vector2.INF:
		camera.aim = places.outlook()
		camera.aim_far = places.outlook_far()
	elif not places.rail.me.is_empty():
		# À bord : tout le train dans l'image, et la campagne devant.
		camera.aim = places.rail.outlook()
		camera.aim_far = 1.12
	camera.tense = player.vehicle == null and player.alive and (police.stars > 0 or not _threats.is_empty())
	if player.vehicle or not player.alive or not (Input.is_action_pressed("aim") or _debug_aim):
		return
	var w: Dictionary = WEAPONS[player.weapon]
	if w.kind != "gun":
		return
	var reach: float = float(w.range)
	if w.get("sniper", false):
		camera.aim_far = 1.7
		reach *= 0.75
	camera.aim = (_lock.pos2 - player.pos2) * 0.5 if _lock else Vector2.from_angle(player.facing) * reach * 0.36
	camera.aim = camera.aim.limit_length(20.0)


## Qui nous veut du mal, hors de l'écran (étape 38) : une pointe au bord de l'image dit de quel côté.
var _threats := []


func _update_threats() -> void:
	_threats = []
	var marks := []
	var at := player.vehicle.pos2 if player.vehicle else player.pos2
	if player.alive and _busted < 0:
		for n: Npc in npcs.npcs:
			if not n.alive or not n.visible or n.pos2.distance_to(at) > 48.0:
				continue
			var kind := ""
			if n.police:
				kind = "police" if police.stars > 0 and n.get_meta("sees", false) else ""
			elif n.state == Npc.State.CHASE:
				kind = "foe"
			if kind != "":
				_threats.append(n)
				if not ViewFrame.holds(at, n.pos2):
					marks.append([(n.pos2 - at).normalized(), kind])
		if police.stars > 0:
			for u: Dictionary in police.units:
				if is_instance_valid(u.v) and (u.v as Vehicle).pos2.distance_to(at) < 90.0 and not ViewFrame.holds(at, (u.v as Vehicle).pos2):
					marks.append([((u.v as Vehicle).pos2 - at).normalized(), "police"])
	hud.set_threats(marks)


## Flèche au bord de l'écran vers le but quand il est hors de la vue, avec la distance.
func _update_pointer() -> void:
	var goal := _objective()
	if goal == Vector2.INF or _interior != null:
		hud.set_pointer(Vector2.INF, 0.0, 0.0)
		return
	var p3 := Vector3(goal.x, _ground_at(goal) + 1.5, goal.y)
	var view := get_viewport().get_visible_rect().size
	var sp := camera.unproject_position(p3)
	var behind := camera.is_position_behind(p3)
	if not behind and Rect2(Vector2.ZERO, view).grow(-minf(40.0, view.y * 0.1)).has_point(sp):
		hud.set_pointer(Vector2.INF, 0.0, 0.0)
		return
	# Direction sur l'écran : d'après la carte et l'angle de la vue (fiable même derrière la caméra).
	var d := goal - player.pos2
	var screen_dir := Vector2(d.dot(camera.right2()), -d.dot(camera.forward2())).normalized()
	hud.set_pointer(screen_dir, screen_dir.angle(), d.length())


func _update_minimap() -> void:
	var car := player.vehicle
	var contacts := []
	for c: String in Jobs.DATA.CONTACTS:
		var who := npcs.contact(c)
		if who and (jobs.available(c) or not missions.offers(c, rep).is_empty()):
			contacts.append(who.pos2)
	_minimap.set_state({
		"player": player.street,
		"heading": car.heading if car else player.facing,
		"officers": police.officers().filter(func(n): return n.alive).map(func(n): return n.pos2),
		"units": police.units.filter(func(u): return is_instance_valid(u.v) and not (u.v as Vehicle).occupied).map(func(u): return (u.v as Vehicle).pos2),
		"heli": police.heli.pos if not police.heli.is_empty() else Vector2.INF,
		"spikes": police.spikes.map(func(sp): return [sp.a, sp.b]),
		"contacts": contacts,
		"ask": streets.mark(),
		"strangers": strangers.marks(),
		"races": races.marks(),
		"cams": rescue.cams.marks(),
		"rescue": rescue.marks(),
		"convoy": coups.convoy.marks(),
		"atms": coups.tow.marks(),
		"villas": coups.villas.marks(),
		"sights": places.sights(),
		"rivals": races.rivals(),
		"target": _objective() if _objective() != waypoint else Vector2.INF,
		"places": _places,
		"boats": harbor_side.boats.filter(func(b): return b != car and b.driver.is_empty() and b.sinking < 0.0).map(func(b): return b.pos2),
		"yaw": camera.yaw,
		"route": _route,
		"waypoint": waypoint,
	})


# ————————————————————————— Missions, dialogues, téléphone, réputation —————————————————————————

## Qui parle dans les dialogues : nom et apparence (pour le portrait).
func _speakers() -> Dictionary:
	var out := {"player": {"name": "Toi", "look": player.look}}
	for c: String in Jobs.DATA.CONTACTS:
		var who := npcs.contact(c)
		out[c] = {"name": Jobs.DATA.CONTACTS[c].name, "look": who.look if who else {}}
	for id: String in StrangersSide.DATA.WHO:
		var name: String = StrangersSide.DATA.WHO[id].name
		out["stranger:" + id] = {"name": name, "look": Npc.LOOKS.NAMED.get(name, {})}
	out.merge(places.speakers())
	for id: String in Missions.DATA.PHONE:
		out[id] = {"name": Missions.DATA.PHONE[id].name, "look": Npc.LOOKS.NAMED.get(Missions.DATA.PHONE[id].name, Missions.DATA.PHONE[id].look)}
	return out


func _say(lines: Array, then: Callable = Callable()) -> void:
	_after_dialogue = then
	_pause_for_overlay()
	dialogue.open(lines, _speakers())


func _dialogue_finished(choice: String) -> void:
	var then := _after_dialogue
	_after_dialogue = Callable()
	if not phone.is_open:
		_resume_from_overlay()
	if then.is_valid():
		then.call(choice)


func _pause_for_overlay() -> void:
	menu.locked = true
	hud.visible = false
	get_tree().paused = true


func _resume_from_overlay() -> void:
	menu.locked = false
	hud.visible = true
	get_tree().paused = false


## Proposer une mission : son introduction, puis « J'en suis » ou « Plus tard ».
func _offer_mission(id: String) -> void:
	var lines: Array = missions.intro(id).duplicate(true)
	if lines.is_empty():
		lines = [{"who": "player", "text": missions.title_of(id)}]
	var last: Dictionary = lines[-1].duplicate()
	last.choices = [["J'en suis.", "yes"], ["Plus tard.", "no"]]
	lines[-1] = last
	_say(lines, func(choice: String):
		if choice == "yes":
			_mission_events(missions.start(id))
			hud.recap(missions.title_of(id), [missions.objective_text()], Color("#8a5cf0"), 3.0)
			sound.play("buy", -14.0))


func _mission_events(events: Array) -> void:
	for e: Dictionary in events:
		match e.kind:
			"step":
				hud.toast(String(e.text), 3.5)
				sound.play("buy", -18.0)
			"dialogue":
				_say(e.lines, func(_c: String): _mission_events(missions.dialogue_done()))
			"spawn":
				var n := npcs.add_target(e.at, String(e.name), e.look)
				missions.set_npc(n)
			"wanted":
				police.alarm("robbery" if int(e.stars) >= 2 else "assault", player.pos2)
			"take_car":
				var car := player.vehicle
				if car:
					_exit_vehicle()
					car.set_meta("delivered", true)
					_remove_vehicle(car)
			"done":
				var reward: Dictionary = e.reward
				var sum := int(reward.get("money", 0))
				if reward.get("clean", false):
					player.money += sum
				else:
					player.dirty += sum
				for g: String in reward.get("rep", {}):
					_rep_change(g, int(reward.rep[g]))
				var lines := ["+%d €%s" % [sum, "" if reward.get("clean", false) else " (argent sale)"]]
				for g: String in reward.get("rep", {}):
					var v := int(reward.rep[g])
					lines.append("%s : %s%d" % [Reputation.NAMES.get(g, g), "+" if v >= 0 else "", v])
				hud.recap("Mission réussie", [String(e.title)] + lines, Color("#3e9f62"))
				sound.play("buy")
				Controls.rumble(0.3, 0.2, 0.3)
				if not (e.outro as Array).is_empty():
					_say(e.outro)
				_save()
			"failed":
				hud.recap("Mission ratée", [String(e.title), String(e.why)], Color("#d4475a"))
				sound.play("punch", -12.0)


## Lieux des missions : [x, y], « contact:<id> », « interior:<id> », « road:<quartier>:<n> »,
## « road_away:<mètres> ».
func _resolve_place(at: Variant) -> Vector2:
	if at is Array:
		return Vector2(float(at[0]), float(at[1]))
	var parts := String(at).split(":")
	match parts[0]:
		"contact":
			var who := npcs.contact(parts[1])
			return who.pos2 if who else player.pos2
		"interior":
			for it in world.interiors:
				if it.def.id == parts[1]:
					return Vector2(it.def.x + it.def.w / 2.0, it.def.y + it.def.h / 2.0)
		"road":
			var area := Rect2()
			for d in ZONE.get("districts", []):
				if String(d.id) == parts[1]:
					area = Rect2(d.x, d.y, d.w, d.h).grow(-10.0)
			var ids: Array = police.roads.nodes.keys().filter(func(id): return area.has_point(police.roads.nodes[id].pos))
			ids.sort()
			if not ids.is_empty():
				return police.roads.nodes[ids[(int(parts[2]) * 37) % ids.size()]].pos
		"road_away":
			var want := float(parts[1])
			var best := player.pos2
			var best_d := INF
			for id in police.roads.nodes:
				var p: Vector2 = police.roads.nodes[id].pos
				var d := absf(p.distance_to(player.pos2) - want)
				if d < best_d:
					best_d = d
					best = p
			return best
	return player.pos2


func _open_phone(tab := 0) -> void:
	_pause_for_overlay()
	var msgs := []
	for m: Dictionary in missions.messages:
		msgs.append({"name": Missions.DATA.PHONE[m.from].name, "text": m.text})
	var contacts := []
	for id: String in missions.phone_contacts:
		contacts.append({"id": id, "name": Missions.DATA.PHONE[id].name, "offer": not missions.offers("phone:" + id, rep).is_empty()})
	var reps := []
	for g: String in Reputation.NAMES:
		reps.append({"name": Reputation.NAMES[g], "level": rep.level(g), "value": rep.get_rep(g)})
	var m := {}
	if not missions.active.is_empty():
		m = {"title": missions.title_of(missions.active.id), "text": missions.objective_text()}
	phone.open({"messages": msgs, "contacts": contacts, "rep": reps, "mission": m, "money": money_side.phone_data(),
		"heists": Heists.DATA.ORDER.map(func(id: String): return heists.card(id, player)),
		"coups": coups.board()}, tab)


func _phone_call(id: String) -> void:
	var offers := missions.offers("phone:" + id, rep)
	if offers.is_empty():
		var line := "Rien pour toi en ce moment. Je te rappelle." if missions.active.is_empty() else "Finis d'abord ce que t'as en cours."
		_say([{"who": id, "text": line}])
	else:
		_offer_mission(offers[0])


func _rep_change(gang: String, amount: int) -> void:
	var lvl := rep.change(gang, amount)
	if lvl == "":
		return
	var name: String = Reputation.NAMES.get(gang, gang)
	match lvl:
		"ennemi":
			hud.notify("Les %s veulent ta peau : ils t'attaqueront à vue." % name, Color("#d4475a"))
		"apprécié":
			hud.notify("Les %s t'apprécient. Nouvelles missions possibles." % name, Color("#3e9f62"))
		"allié":
			hud.notify("Tu es des leurs, chez les %s." % name, Color("#3e9f62"))
		_:
			hud.notify("%s : %s" % [name, lvl])


## Une fois par seconde : les bandes qui détestent le joueur l'attaquent, les numéros arrivent.
func _reputation_tick() -> void:
	if player.alive and _interior == null:
		npcs.gang_aggro(rep.hostile_gangs(), player.pos2)
	for p in [["pivoine", 180.0], ["montclar", 420.0]]:
		if _phone_t > float(p[1]) and missions.add_phone_contact(String(p[0])):
			hud.notify("Nouveau message de %s (téléphone : %s)." % [Missions.DATA.PHONE[p[0]].name,
				Controls.pad("phone") if Controls.last_device == "gamepad" else "T"], Color("#8a5cf0"))
			sound.play("buy", -16.0)
			Controls.rumble(0.2, 0.0, 0.15)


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
			if e.has("height"):
				# Tireur de l'hélicoptère : la balle descend du ciel.
				sound.play("sniper", -10.0)
				var a3 := Vector3(e.from.x, _ground_at(e.from) + float(e.height) - 1.0, e.from.y)
				effects.tracer3(a3, Vector3(e.to.x, _ground_at(e.to) + 1.0, e.to.y))
			else:
				sound.play("pistol", -12.0)
				effects.muzzle(e.from + (e.to - e.from).normalized() * 0.6)
				effects.tracer(e.from, e.to)
			if e.get("npc") is Npc:
				(e.npc as Npc).model.attack("gun")
			if e.hit:
				hud.flash_hurt()
				_flinch(e.from, 0.7)
				effects.star(player.pos2, _ground_at(player.pos2))
		"roadblock":
			hud.toast("Barrage de police devant !", 2.5)
		"spiked":
			if e.v == player.vehicle:
				hud.toast("Herse ! Tes pneus sont crevés.", 2.5)
				sound.play("crash", -6.0)
				Controls.rumble(0.6, 0.6, 0.3)
		"heli":
			hud.toast("Un hélicoptère de police arrive. Cache-toi sous un toit ou dans la fumée.", 3.5)
		"busted":
			if _busted < 0 and player.alive:
				_busted = 0.0
				_busted_with_goods = true
				harbor_side.note_car(player.vehicle)
				if player.vehicle:
					gestures.yanked()
					_exit_vehicle()


## Arrêté : fondu, puis on ressort du commissariat sans ses armes.
func _arrested(delta: float) -> void:
	if _busted == 0.0 and gestures.what != "cuffs":
		gestures.cuffs()
	if _busted < 0.05 and police.stars > 0:
		money_side.note_arrest()
	if _busted < 0.05 and not missions.active.is_empty():
		_mission_events(missions.fail("Arrêté·e par la police."))
	# Assommé au moment où on l'arrête : il se relève d'abord.
	if _busted > 0.0 and _busted < 0.1 and _lying > 0.15 and player.alive:
		return
	_busted += delta
	player.stun_time = maxf(player.stun_time, 0.2)
	if _busted > Gestures.DATA.DARK:
		hud.blackout(true)
	if _busted > Gestures.DATA.WAKE:
		_busted = -1.0
		gestures.stop()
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
		player.set_mask(false)
		var costs := money_side.arrested()
		_wake_at(st)
		var lines := ["Sortie du %s." % st.name]
		if had:
			lines.append("Armes à la consigne : rachetables au guichet pendant une journée.")
		if lost > 0:
			lines.append("Butin saisi : %d €" % lost)
		lines.append_array(costs)
		hud.recap("Arrêté", lines, Color("#3f5f9f"))
		_save()


# ————————————————————————— Boutique —————————————————————————

func _open_shop(keeper: Npc) -> void:
	keeper.facing = (player.pos2 - keeper.pos2).angle()
	hands.meet(keeper)
	if money_side.keeper(keeper):
		return
	var mine := money_side.eco
	match String(keeper.get_meta("shop")):
		"impound":
			if impound.is_empty():
				keeper.say("Rien à la consigne à ton nom.", 2.5, true)
				return
			shop.open("Consigne du commissariat", player, "impound", impound)
		"clothes":
			player.keep_worn()
			clothes.discount = 0.5 if mine.has("bobine") else 1.0
			clothes.open(keeper.get_meta("shop_name"), player)
			_fitting()
			return
		"salon":
			clothes.discount = 0.5 if mine.has("salon") else 1.0
			clothes.open_salon(keeper.get_meta("shop_name"), player)
			_fitting()
			return
		_:
			shop.ammo_share = 0.5 if mine.has("poivre") else 1.0
			shop.open(keeper.get_meta("shop_name"), player)
	get_tree().paused = true


## Le menu d'essayage est ouvert : jeu en pause, rien par-dessus (on veut voir le personnage).
func _fitting() -> void:
	_new_outfit = false
	hud.set_help("")
	hud.set_prompt("", "")
	get_tree().paused = true


## Se changer n'importe où, avec les vêtements qu'on possède (étape 23). La police n'est pas trompée :
## seuls un achat ou un passage chez le coiffeur font perdre une étoile.
func _open_wardrobe(title: String) -> void:
	if not player.alive or player.stun_time > 0 or menu.is_open or shop.is_open or deals.is_open or clothes.is_open:
		return
	if player.driven and absf(player.driven.speed) > 0.5:
		hud.toast("Arrête-toi d'abord pour te changer.", 2.0)
		return
	halls.undress()
	player.keep_worn()
	clothes.open(title, player, player.wardrobe)
	_fitting()


func _open_face(create: bool) -> void:
	if not player.alive or player.stun_time > 0:
		return
	clothes.open_face(player, create)
	# Pour créer son personnage, on ne montre que lui.
	hud.visible = not create
	_fitting()


## Racheter une arme confisquée (30 % du prix, munitions rendues).
func _reclaim(id: String) -> void:
	var price := ShopMenu.reclaim_price(id)
	if not player.can_pay(price) or not impound.get("weapons", []).has(id):
		return
	player.pay(price)
	player.give_weapon(id, int(impound.ammo.get(id, 0)))
	impound.weapons.erase(id)
	impound.ammo.erase(id)
	if impound.weapons.is_empty():
		impound = {}
		shop.impound = {}
	hands.bought()
	sound.play("buy")
	shop.refresh(player)
	_save()


func _bought_clothes(look: Dictionary, price: int) -> void:
	for item: Array in clothes.bought_items:
		if not player.wardrobe.has(item):
			player.wardrobe.append(item.duplicate())
	player.pay(price)
	player.set_look(look)
	_new_outfit = true
	hands.bought()
	sound.play("buy")
	_save()


## Sortie de la cabine : on remet ce qu'on a payé. Recherché mais hors de vue de la police, une
## nouvelle tenue fait perdre une étoile (décision du porteur).
func _close_clothes() -> void:
	clothes.close()
	hud.visible = true
	var had_mask := player.has_mask()
	player.set_look(clothes.result())
	player.set_mask(player.mask_on)
	if player.has_mask() and not had_mask:
		hud.toast("Masque dans la poche : %s pour le mettre ou l'enlever." % ("M" if Controls.last_device != "gamepad" else Controls.pad("mask")), 4.0)
	get_tree().paused = false
	if _new_outfit and police.stars > 0 and not police.seen:
		police.drop_star()
		hud.toast("Nouvelle allure : la police cherche quelqu'un d'autre. Une étoile de moins.", 3.5)
	var where := "" if not _new_outfit or not is_instance_valid(hands.keeper) else String(hands.keeper.get_meta("shop", ""))
	_new_outfit = false
	days.close_furniture()
	# Neuf : on le voit dans le fauteuil ou sortir de la cabine, puis il règle au comptoir.
	if not where in ["salon", "clothes"] or not days.after_shopping(where, hands.keeper, hands.settle_up):
		hands.settle_up()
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
			if police.stars > 0 and police.seen:
				hud.toast("Impossible de dormir : la police est sur tes talons.", 2.5)
				return
			days.to_bed(_sleep)
		"wardrobe":
			days.open_furniture("wardrobe", _open_wardrobe.bind("Ton armoire"))
		"safe":
			days.open_furniture("safe", func() -> void:
				shop.open("Coffre-fort", player, "safe", home.stash)
				get_tree().paused = true)


## Ranger ou reprendre une arme ou le butin (coffre-fort).
func _stash(id: String, store: bool) -> void:
	if id == "dirty":
		home.move_dirty(player, store)
	elif id == "loot":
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
		if v.kind in ["home", "own"] and home.bay().has_point(v.pos2):
			_repair(v)
	_daytime()
	get_tree().paused = false
	hud.blackout(false)
	hud.toast("Tu as dormi jusqu'à %d h. En pleine forme." % int(round(clock.hour)), 3.0)
	days.wake()
	_save()


## Caché dans l'arrière-boutique d'un commerce à soi (étape 37) : une heure passe, la police perd la trace.
func _lie_low() -> void:
	hud.blackout(true)
	get_tree().paused = true
	await get_tree().create_timer(1.0, true).timeout
	clock.hour = fposmod(clock.hour + 1.0, 24.0)
	_pass_time(RULES.DAY_LENGTH / 24.0)
	police.clear()
	_daytime()
	get_tree().paused = false
	hud.blackout(false)
	hud.toast("Une heure plus tard, la rue est calme.", 3.0)
	_save()


## Le temps passe d'un coup (sommeil) : caisses, coffres, garage, contacts et consigne.
func _pass_time(seconds: float) -> void:
	for waits: Dictionary in [robbery.cooldowns, heists.cooldowns, jobs.waits]:
		for id in waits.keys():
			waits[id] = float(waits[id]) - seconds
			if waits[id] <= 0.0:
				waits.erase(id)
	chop.update(seconds)
	money_side.skip(seconds)
	places.skip(seconds)
	coups.skip(seconds)
	if not impound.is_empty():
		impound.time = float(impound.time) - seconds
		if impound.time <= 0.0:
			impound = {}
			hud.toast("La consigne a détruit tes armes confisquées.", 3.0)


## Remet une voiture à neuf (au garage) : une voiture neuve, à la même place, de la même couleur.
func _repair(v: Vehicle) -> void:
	var def := {"id": v.id, "name": v.label, "kind": v.kind, "color": "#" + v.color.to_html(false),
		"x": v.pos2.x, "y": v.pos2.y, "heading": rad_to_deg(v.heading), "style": v.style, "tune": v.tune}
	_remove_vehicle(v)
	_add_vehicle(def)


## Descendu de voiture : sur la place du studio, elle est gardée (une seule à la fois).
func _park_at_home(v: Vehicle) -> void:
	if v.kind == "own":
		return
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
		hud.toast(String(WEAPONS[player.weapon].name), 1.2)
	get_tree().paused = false
	days.close_furniture()
	hands.settle_up()


func _buy(id: String, ammo: bool) -> void:
	var w: Dictionary = WEAPONS[id]
	var price: int = shop.ammo_cost(w) if ammo else int(w.price)
	if not player.can_pay(price):
		return
	player.pay(price)
	if ammo:
		player.ammo[id] = int(player.ammo.get(id, 0)) + int(w.ammo_pack)
	else:
		player.give_weapon(id, int(w.get("ammo_start", 0)))
		player.weapon = id
	hands.bought()
	sound.play("buy")
	shop.refresh(player)
	_save()


func _nearest_free_vehicle() -> Vehicle:
	var best: Vehicle = null
	var bd := ENTER_RANGE
	# Une voiture conduite, plus proche (et devant soi) : c'est elle que l'on vise, pas le scooter garé à côté.
	var jack := _nearest_jackable()
	if jack:
		bd = minf(bd, _grasp(jack))
	for v in vehicles:
		if v.occupied or v.wrecked or not v.driver.is_empty() or v is Boat:
			continue
		var d := v.reach(player.pos2) if jack == null else _grasp(v)
		if d < bd:
			bd = d
			best = v
	return best


## À quel point un véhicule est à portée de main : sa distance, un peu plus s'il est dans le dos du joueur.
func _grasp(v: Vehicle) -> float:
	var to := v.pos2 - player.pos2
	return v.reach(player.pos2) + 0.5 * (1.0 - cos(angle_difference(player.facing, to.angle())))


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
	if gestures.busy() or places.playing():
		return []
	if _can_sell():
		return ["Vendre", "Vendre %s (%d €)" % [_offered_car().label, chop.price(_offered_car())]]
	if player.riding:
		var aboard := _bus_context()
		return [aboard[0], aboard[1]] if not aboard.is_empty() else []
	if swim_side.wet():
		return swim_side.context()
	var ours := races.context()
	if not ours.is_empty() or races.running():
		return ours
	ours = strangers.context()
	if not ours.is_empty():
		return ours
	ours = harbor_side.context()
	if not ours.is_empty():
		return ours
	if harbor_side.busy():
		return []
	ours = farm_side.context()
	if not ours.is_empty():
		return ours
	ours = streets.context()
	if not ours.is_empty():
		return ours
	ours = coups.context()
	if not ours.is_empty():
		return ours
	ours = places.context()
	if not ours.is_empty():
		return ours
	ours = rescue.context()
	if not ours.is_empty():
		return ours
	if player.vehicle:
		var fork := _fork_context()
		if not fork.is_empty():
			return fork
		if home.in_bay(player.vehicle) and not player.vehicle.kind in ["home", "own"]:
			return ["Garer", "Garer %s au garage" % player.vehicle.label]
		ours = money_side.context()
		if not ours.is_empty():
			return ours
		return ["Descendre", "Descendre " + player.vehicle.of_label()]
	ours = money_side.context()
	if not ours.is_empty():
		return ours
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
		return ["Voler", "Voler le " + ("bus" if jack.style == "bus" else "chariot") if jack.style in ["bus", "chariot"] else ("Voler " + jack.label if jack.motorbike else "Voler la voiture")]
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
			var deal := MoneyGame.keeper_prompt(n)
			if not deal.is_empty():
				return deal
			match String(n.get_meta("shop")):
				"impound": return ["Consigne", "Consigne : reprendre tes armes"]
				"clothes": return ["Essayer", "Essayer des vêtements"]
				"salon": return ["Coiffeur", "S'asseoir dans le fauteuil (coupe, couleur, barbe)"]
			return ["Acheter", "Acheter chez " + n.person_name]
		var named := n.state == Npc.State.FIXED or n.has_meta("talk_lines")
		return ["Parler", ("Parler à " + n.person_name).replace("à Le ", "au ").replace("à Les ", "aux ").replace("à Un", "à un").replace("à La ", "à la ") if named else "Parler"]
	return []


func _do_action() -> void:
	if _can_sell():
		_sell_car()
		return
	if player.riding:
		_bus_action()
		return
	if swim_side.wet():
		swim_side.action()
		return
	if races.action():
		return
	if strangers.action():
		return
	if harbor_side.action():
		return
	if farm_side.action():
		return
	if streets.action():
		return
	if coups.action():
		return
	if places.action():
		return
	if rescue.action():
		return
	if player.vehicle:
		if not _fork_context().is_empty():
			_fork_action()
			return
		if money_side.action():
			return
		gestures.leave()
		return
	if money_side.action():
		return
	var v := _nearest_free_vehicle()
	if v and v.kind == "rental":
		var cost := rentals.price(v)
		if not player.can_pay(cost):
			hud.toast("Il te faut %d € pour louer %s." % [cost, v.label])
			return
		player.pay(cost)
		rentals.rent(v)
		sound.play("buy")
		gestures.board(v, {}, false, true)
		return
	if v and v.kind == "parked":
		# Voiture garée : on force la portière (parfois l'alarme se déclenche).
		parked.release(v)
		police.crime("break_in", v.pos2)
		if randf() < RULES.CAR_ALARM_CHANCE:
			v.say("BIIP ! BIIP ! BIIP !", 3.0)
			sound.honk()
			npcs.alarm(v.pos2, 24.0, NpcManager.LINES.witness)
		gestures.board(v, {}, true, true)
		return
	if v:
		gestures.board(v)
		return
	if not _bus_context().is_empty():
		_bus_action()
		return
	var j := _nearest_jackable()
	if j:
		# On ouvre la portière et on sort le conducteur (_driver_out) : il tombe, puis s'enfuit en criant.
		j.speed = 0.0
		var look: Dictionary = j.driver
		traffic.release(j)
		port.release(j)
		j.driver = look
		gestures.board(j, look)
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
		gestures.talk(n, _open_fence.bind(n))
	elif n and n.has_meta("shop"):
		gestures.talk(n, _open_shop.bind(n))
	elif n and n.has_meta("contact"):
		gestures.talk(n, _talk_contact.bind(n))
	elif n:
		npcs.talk_to(n, player.pos2)
		gestures.talk(n)


## Le conducteur est sorti de son siège, à cet endroit.
func _driver_out(v: Vehicle, at: Vector2, look: Dictionary) -> Npc:
	v.driver = {}
	var victim := npcs.add_driver(at, look, player.pos2, NpcManager.LINES.robbed, true)
	police.crime("carjack", v.pos2, victim)
	npcs.alarm(v.pos2, 18.0, NpcManager.LINES.witness)
	return victim


func _enter(v: Vehicle, save_now := true) -> void:
	if v.police and save_now and not v.has_meta("stolen"):
		v.set_meta("stolen", true)
		police.vehicle_taken(v)
		police.crime("steal_police", v.pos2)
	v.kind = "extra" if v.kind == "police" else v.kind
	harbor_side.smuggling.board(player, v)
	if not gestures.holds(v):
		v.open_door(0, true)
	player.vehicle = v
	v.occupied = true
	v.fallen = false
	player.collision_layer = 0
	player.collision_mask = 0
	if v.sim and save_now and not _car_told.has(v.style):
		# Première fois au volant de ce modèle : son caractère en une phrase.
		_car_told[v.style] = true
		hud.toast("%s — %s" % [v.label.substr(3).capitalize() if v.label.begins_with("la ") or v.label.begins_with("le ") else v.label, v.sim.h.tag], 4.0)
	if save_now:
		_save()


## Où descendre d'une voiture : côté conducteur si possible.
func _door_spot(v: Vehicle) -> Vector2:
	if v is Boat:
		var shore := harbor_side.shore_spot(v)
		return shore if shore != Vector2.INF else harbor_side.overboard_spot(v)
	var left := v.left_side()
	var side: float = v.spec.width / 2.0 + 0.85
	var ends: float = v.spec.length / 2.0 + 1.1
	# Un bus : à hauteur de la portière, tout devant.
	var door := v.pos2 + v.forward * maxf(0.0, v.spec.length / 2.0 - 2.35) * 1.4
	var spots := [door + left * side, door - left * side, v.pos2 + v.forward * ends, v.pos2 - v.forward * ends]
	var others: Array[Vehicle] = []
	for o in vehicles:
		if o != v and o.pos2.distance_squared_to(v.pos2) < 196.0:
			others.append(o)
	for s: Vector2 in spots:
		if _can_stand(v, s, others):
			return s
	# Coincé de partout : la place libre la plus proche autour de la voiture, du bon côté des murs.
	for ring: float in [1.6, 2.4, 3.4, 4.6, 6.0]:
		for i in 24:
			var s := v.pos2 + Vector2.from_angle(v.heading - PI / 2.0 + i * TAU / 24.0) * ring
			if not Detour._inside([v] as Array[Vehicle], s) and _can_stand(v, s, others):
				return s
	return world.free_spot(v.pos2)


## Peut-on poser le pied en q en sortant de v ? Ni dans un mur, ni dans une autre voiture, ni de l'autre côté d'une clôture.
func _can_stand(v: Vehicle, q: Vector2, others: Array[Vehicle]) -> bool:
	return not world.blocked(q, 0.4) and not Detour._inside(others, q) and world.clear_path(v.pos2, q, 0.12)


## Garde peu de voitures abandonnées : les plus lointaines, hors de la vue, disparaissent.
func _trim_extras() -> void:
	var extras := vehicles.filter(func(v): return v.kind == "extra" and v != player.vehicle)
	if extras.size() <= MAX_EXTRA:
		return
	extras.sort_custom(func(a, b): return a.pos2.distance_to(player.street) > b.pos2.distance_to(player.street))
	if extras[0].pos2.distance_to(player.street) > Traffic.SPAWN_AWAY:
		_remove_vehicle(extras[0])


func _exit_vehicle() -> void:
	if player.riding:
		_leave_bus()
		return
	var v := player.vehicle
	var free := _door_spot(v)
	player.vehicle = null
	v.occupied = false
	# On laisse la portière ouverte derrière soi (sauf quand il descend posément : voir Gestures).
	if not gestures.holds(v):
		v.open_door(0)
	if v.two_wheels:
		# Pas de béquille en libre-service : rangé à une station il reste debout, sinon il tombe.
		if v.motorbike:
			# Une moto a sa béquille ; quittée en marche, elle se couche.
			if absf(v.speed) > 3.0:
				v.fallen = true
		elif rentals.dock(v, vehicles).is_empty():
			v.fallen = true
		else:
			hud.toast("Tu as rendu %s à la station." % v.label)
	player.pos2 = free
	player.facing = (free - v.pos2).angle()
	player.collision_layer = Player.LAYER
	player.collision_mask = Player.MASK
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
	if not player.can_pay(RULES.BUS_FARE):
		hud.toast("Il te faut %d € pour le ticket." % RULES.BUS_FARE)
		return
	if not line.board(b, player.look):
		hud.toast("Le bus est plein.")
		return
	player.pay(RULES.BUS_FARE)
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
	player.collision_mask = Player.MASK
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
		player.collision_mask = Player.MASK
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
	return world.feet_at(p)


## Ses pieds suivent la pente de la rue (FigureFeet) ; à plat dans une boutique ou sur un pont.
func _foot_slope(model: CharacterModel, at: Vector2, deck: float, k: float) -> void:
	if model.feet == null:
		return
	var to := Vector2.ZERO
	if is_nan(deck) and world.is_curved(at) and world.interior_at(at) == null:
		to = world.terrain.slope(at).limit_length(0.3)
	model.feet.slope = model.feet.slope.lerp(to, k)


# ————————————————————————— Affichage —————————————————————————

## Temps de construction du décor par image (microsecondes) : le détail des carreaux proches.
const DECOR_BUDGET := 5000


var _last_health := -1.0
var _ctx := []
## Hauteur du sol sous la figurine (lissée) et hauteur affichée du saut.
var _floor_y := 0.0
var _hop_y := 0.0
func _process(delta: float) -> void:
	var car := player.vehicle
	Glide.part = 1.0 if _still else Engine.get_physics_interpolation_fraction()
	player.glide.show()
	for v in vehicles:
		v.glide.show()
	# Chaque blessure se sent dans la manette (balles, coups, chutes…), plus fort si elle est grave.
	if player.health < _last_health - 0.5:
		var k := clampf((_last_health - player.health) / 30.0, 0.15, 1.0)
		Controls.rumble(0.4 * k, k, 0.12 + 0.2 * k)
	_last_health = player.health
	# On construit d'abord là où l'on va (un peu devant le joueur).
	var ahead := (car.motion if car else player.vel2) * 2.0
	var viewed: Vector2 = player.street + ahead if places.rail.scope.is_empty() else places.rail.scope.look
	_decor.update(viewed, DECOR_BUDGET)
	_decor.update_signals(world.signals)
	_street_view.update(player.pos2)
	birds.update(get_process_delta_time(), player.pos2, vehicles, clock.darkness() < 0.5 and weather.rain < 0.3)
	_birds_view.update()
	_police_view.update(police, _ground_at, clock.darkness(), delta)
	sound.rotor(INF if police.heli.is_empty() else (police.heli.pos as Vector2).distance_to(player.pos2))
	_heist_view.loud = player.model.tasks != null and player.model.tasks._work_k > 0.2 and player.model.tasks._work_was in ["pry", "heave"] and heists.touch() == null
	_heist_view.update(player.pos2, delta)
	_smuggling_view.vehicles = vehicles
	_smuggling_view.update(player, delta)
	_country_view.update(delta, player)
	_port_view.vehicles = vehicles
	_port_view.update(delta, player.pos2)
	var walkers: Array[Dictionary] = []
	if player.vehicle == null:
		walkers.append({"at": player.glide.pos, "dir": player.vel2.normalized() if player.vel2.length() > 0.4 else Vector2.ZERO, "who": player.model, "me": true,
			"held": player.acting})
	for n in npcs.npcs:
		if n.visible and n.alive and n.state != Npc.State.FIXED and n.pos2.distance_to(player.pos2) < ShopDoors.NEAR:
			walkers.append({"at": n.glide.pos if n.seen else n.pos2, "dir": n.vel2.normalized() if n.vel2.length() > 0.25 else Vector2.ZERO, "who": n.model, "held": n.has_meta("cuffing") or not n.seen})
	_shop_doors.update(delta, player.pos2, walkers)
	if _shop_doors.sound != "":
		city_audio.play(_shop_doors.sound, -8.0, randf_range(0.95, 1.05))
	_skids.update(vehicles)
	prints.update(delta, player, npcs.npcs, vehicles, weather.wet, _quality)
	# Poussière (étape 20) : sous les pas quand on court, sous les pneus qui dérapent.
	_dust_t -= delta
	if _dust_t <= 0.0:
		_dust_t = 0.16
		if car == null and player.speed() > Player.WALK * 1.1 and player.air <= 0.0 and not player.swimming:
			var heel := player.pos2 - player.vel2.normalized() * 0.3
			if world.surface_at(heel) == "grass":
				effects.blades(heel, _ground_at(heel))
			else:
				effects.dust(heel, _ground_at(heel))
		for v in vehicles:
			if v.sim == null and not v.two_wheels and v.pos2.distance_to(player.pos2) < 45.0 and SkidMarks.marking(v) != "":
				var back: Vector2 = v.pos2 - v.forward * float(v.spec.length) * 0.4
				effects.dust(back, _ground_at(back), Color(0.86, 0.85, 0.84, 0.85))
	var land := _drive_fx.update(delta, player.driven, effects, _ground_at)
	if land > 0.0:
		sound.play("car_land", lerpf(-14.0, -3.0, clampf(land / 7.0, 0.0, 1.0)))
		_shake = maxf(_shake, clampf(land * 0.09, 0.1, 0.6))
	player.model.visible = car == null and port.cab.is_empty() and not viewfinder.is_open
	if not is_nan(player.deck_y):
		_floor_y = player.deck_y + 0.05
	else:
		var under := swim_side.feet(_ground_at(player.pos2) + 0.05)
		_floor_y = lerpf(_floor_y, under, minf(1.0, delta * (8.0 if player.swimming else 20.0))) if player.air <= 0.0 else under
	_hop_y = lerpf(player.hop_before, player.hop, Glide.part) + (lerpf(player.air_before, player.air, Glide.part) if player.doll == null else 0.0)
	player.model.position.y = _floor_y + _hop_y
	_foot_slope(player.model, player.pos2, player.deck_y, minf(1.0, delta * 12.0))
	player.model.lift = maxf(0.0, _hop_y - player.under)
	player.model.airborne = player.jumping
	player.model.rise = player.hop_v
	player.show_facing()
	swim_side.draw(delta)
	var acts := player.model.gestures()
	acts.set_owned(player.weapons if not swim_side.wet() else [])
	player.model.set_weapon("fists" if swim_side.wet() or player.carrying != "" or player.arms or gestures.busy() or _busted >= 0.0 else player.weapon)
	acts.reload = player.reload_t / Player.reload_time(player.reload_id) if player.reload_t >= 0.0 and player.reload_id == player.model.weapon else -1.0
	if not menu.is_open and not shop.is_open and not deals.is_open:
		_live(delta)
		# On tombe et on se relève d'un mouvement, jamais d'une image à l'autre : assis, un genou, debout.
		var flying := player.air > 0.0 or absf(player.tumble) > 0.01
		var down := not player.alive or flying or (player.stun_time > 0 and _busted < 0)
		var was_lying := _lying
		var life := player.model.vital()
		if down and not player.swimming and (player.doll == null and _lying <= 0.0 or player.doll != null and player.doll.rising) and (not player.alive or player.stun_time > Ragdoll.DATA.LEAST or flying):
			# Il tombe pour de vrai (Ragdoll), avec l'élan que le jeu vient de lui donner.
			var how := player.struck if player.struck != "" else ("taser" if player.stunned_by == "taser" and player.stun_time > 0.0 else "throw" if flying else "fist")
			player.doll = life.collapse(Vector3(player.vel2.x, maxf(0.0, player.vy), player.vel2.y), how, Vector3.ZERO, _floor_y, not player.alive)
			player.doll.level = player.deck_y + 0.05 if not is_nan(player.deck_y) else NAN
			player.struck = ""
		_lying = life.floor_step(delta, down, INF if not player.alive or flying else player.stun_time, Controls.move().length() > 0.3)
		if not is_nan(life.new_heading):
			# Il se relève dans le sens où il est couché.
			player.facing = life.new_heading
			life.new_heading = NAN
			player.glide.snap(player.glide.pos, player.facing)
			player.show_facing()
		if player.doll and (life.doll() != player.doll or player.swimming or player.vehicle != null):
			player.doll = null
			if life.doll():
				life.tumbling.doll = null
				player.model.press(Vector3(NAN, 0, 0))
		if player.doll == null and _lying >= 1.0 and was_lying < 1.0 and not flying:
			sound.play("body_fall", -9.0, 0.08)
		if player.doll and player.doll.thud > 0.0:
			_thud(player.pos2, player.doll.thud)
			player.doll.thud = 0.0
		player.model.roll = 1.0 - player.roll_time / Player.ROLL_TIME if player.roll_time > 0.0 else 0.0
		if _debug_roll >= 0.0:
			player.model.roll = _debug_roll
		player.model.crouch = lerpf(player.model.crouch, 1.0 if player.cover else 0.0, minf(1.0, delta * 10.0))
		var pace := days.update(delta)
		hands.update(delta)
		player.model.position += Vector3(hands.stand.x, 0, hands.stand.y)
		days.place()
		player.model.animate(maxf(maxf(player.speed(), hands.stride), pace), delta, _lying, 0.0, false, player.tumble)
	for t: Array in npcs.thuds:
		_thud(t[0], t[1])
	npcs.thuds.clear()
	for c: Array in npcs.fright.cries:
		city_audio.play_at(c[1], c[0], -5.0, player.pos2, 34.0)
	npcs.fright.cries.clear()
	_draw_smoke(delta)
	var police_gun := "pistol" if police.stars >= Police.RULES.POLICE_GUN_FROM else "taser"
	_crowd.assign(npcs.npcs.filter(func(n: Npc) -> bool: return n.seen and n.alive and n.state in MINGLE))
	_look_round = (_look_round + 1) % 6
	var turn := _look_round
	for n in npcs.npcs:
		var was := n.seen
		turn = (turn + 1) % 6
		if not was and turn == 0 and n.pos2.distance_squared_to(camera.focus) < 3600.0:
			# (Ramené d'un autre quartier : il garderait la hauteur de sa colline et ne serait jamais « vu ».)
			n.model.position.y = n.ground(world) + 0.05
		n.seen = camera.sees(n.pos2, n.model.position.y)
		n.model.unseen = not n.seen
		if not n.seen:
			continue
		n.glide.show()
		var ny := n.ground(world) + 0.05
		n.model.position = Vector3(n.glide.pos.x - n.position.x, (lerpf(n.model.position.y, ny, minf(1.0, delta * 18.0)) if was and n.air <= 0.0 else ny + n.air), n.glide.pos.y - n.position.z)
		# (Jamais plus vite qu'un pas : quand il s'assoit à côté du joueur, il ne bondit pas de côté.)
		if turn % 3 == 0:
			_foot_slope(n.model, n.pos2, NAN, 0.5)
		n.nudge += ((_elbow_room(n) + _apart(n) - n.nudge) * (1.0 - exp(-14.0 * delta))).limit_length(4.0 * delta)
		n.model.position += Vector3(n.nudge.x, 0, n.nudge.y)
		n.model.basis = Basis(Vector3.UP, -n.glide.yaw).scaled(Vector3.ONE * n.model.size)
		if n.doll and n.model.life and n.model.life.doll():
			n.model.position.y -= n.air
			n.model.life.tumbling.show(Glide.part)
		if n.police:
			n.model.set_weapon(police_gun if n.state == Npc.State.CHASE and not n.has_meta("cuffing") else "")
	hands.crowd(delta)
	days.place_others()
	streets.draw(delta)
	strangers.draw(delta)
	races.draw(delta)
	rescue.draw(delta)
	coups.draw(delta)
	places.draw(delta)
	halls.draw(delta)
	for v in vehicles:
		# Hors de l'écran, une voiture n'est remise à jour que quatre fois par seconde.
		var there := v.seen
		v.seen = v == car or camera.sees(v.pos2, v.model.position.y, 7.0)
		v.unseen_t += delta
		if not v.seen and v.unseen_t < 0.25:
			continue
		var dt := v.unseen_t
		v.unseen_t = 0.0
		v.model.set_driver(v.driver if not v.driver.is_empty() else (player.look if v == player.driven else {}))
		v.model.set_passenger(v.passenger)
		v.model.sync(v, dt)
		if v.model.boot_shut:
			v.model.boot_shut = false
			city_audio.play_at("boot_close", v.pos2, -9.0, player.pos2, 30.0)
		if v.model.puffs > 0:
			if _quality > 0 and v.pos2.distance_to(player.pos2) < 30.0:
				var tail: Array = v.model.tail()
				effects.exhaust(tail[0], tail[1], v.model.puffs > 1)
			v.model.puffs = 0
		var aside := (v.glide.pos - v.pos2).rotated(-v.heading)
		v.model.position.x = aside.x
		v.model.position.z = aside.y
		v.model.rotation.y = -angle_difference(v.heading, v.glide.yaw)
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
		var ease := minf(1.0, dt * 10.0)
		var rise := minf(1.0, dt * 12.0) if there else 1.0
		var pitch := atan(sl.dot(fwd)) + v.hoist * 0.2
		var roll := atan(sl.dot(Vector2(-fwd.y, fwd.x)))
		var slope_roll: float = lerpf(v.get_meta("slope_roll", 0.0), -roll, ease)
		v.set_meta("slope_roll", slope_roll)
		v.model.rotation.z = lerpf(v.model.rotation.z, pitch, ease)
		v.model.rotation.x = slope_roll + v.roll
		# Tonneau : la caisse pivote sur son bord qui touche le sol (puis sur son toit).
		# Remorquée : elle roule sur l'essieu resté au sol.
		var lift := absf(v.hoist) * 0.2 * float(v.spec.length) * 0.3
		var side := 0.0
		if v.roll != 0.0:
			var ze: float = signf(v.roll) * v.spec.width / 2.0
			var a := absf(v.roll)
			lift = absf(ze) * sin(a) + smoothstep(PI / 2.0, PI, a) * 1.45
			side = ze * (1.0 - cos(a))
		if v.sim:
			# En l'air après une bosse : elle quitte vraiment le sol.
			lift += v.sim.air
		v.model.position.y = lerpf(v.model.position.y - float(v.get_meta("lift", 0.0)), g, rise) + lift
		v.set_meta("lift", lift)
		v.model.position.z += side
	# Les voitures sont à leur place : le corps qui s'assoit ou se relève peut les rejoindre.
	gestures.draw()
	rides.draw(delta)

	# Boutiques : transparentes quand elles cachent le joueur, façade et toit effacés quand on est dedans.
	_decor.dress_shops(_interior, delta)
	# Dans une boutique, rien ne cache le joueur : pas de silhouette à travers les battants et les meubles.
	var ghost := _interior == null and _decor.veil.door < 0 and not gestures.plain()
	if player.model.xray() != ghost and not player.driven:
		player.model.set_xray(ghost)
	if _interior != null:
		_decor.set_room(_interior.inner)
	_decor.rooms.update(player.glide.pos, _interior, -camera.forward2(), _decor.shop_opacity, delta, _decor.veil.door)

	_sky.apply(clock.darkness(), clock.hour)
	var flash := _weather_view.update(delta, camera.focus, world.relief_at(camera.focus), weather, _interior != null)
	_sky.weather(weather.clouds, weather.rain, weather.wet, weather.wind, flash)
	_sky.indoors(_decor.rooms.indoors)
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

	var vel := car.motion if car else player.vel2
	var mode := "car" if car else ("inside" if _interior != null else "foot")
	if _interior != null and car == null:
		mode = room_mode()
	var eye := car.glide.pos if car else player.glide.pos
	if days.eye() != Vector2.INF:
		eye = days.eye()
	var eye_h := world.relief_at(player.pos2)
	if car is Boat:
		mode = "car" if car.spec.get("jet", false) else "boat"
		vel = (car as Boat).drift
		eye_h = Terrain.WATER
	elif not port.cab.is_empty():
		mode = "crane"
		eye = port.cab_hook()
		vel = Vector2.ZERO
		eye_h = 1.5
	elif not is_nan(player.deck_y):
		eye_h = player.deck_y
	elif player.swimming:
		mode = "swim"
		eye_h = Terrain.WATER
	_shake = maxf(0.0, _shake - delta * 1.5)
	_update_zoom(delta)
	# Au combat, le cadre reste sur le joueur ; il ne glisse devant que quand on marche tranquille.
	if player.model.swing > 0.0 or player.model.aim > 0.0 or _lock != null or player.model.pose != "":
		_brawl = 1.5
	_brawl = maxf(0.0, _brawl - delta)
	camera.steady = _brawl > 0.0
	_look_ahead()
	camera.follow(eye, vel, mode, maxf(car.impact if car else 0.0, _shake), delta, eye_h)
	_decor.update_cutaway(eye, eye_h, vel, camera.position, mode, delta)
	_lanterns.update(Vector3(camera.focus.x, eye_h, camera.focus.y), _sky.lit, _decor.near_lamps(), delta)
	effects.dark = _sky.lit
	_dust.update(Vector3(camera.focus.x, eye_h, camera.focus.y), _sky.moment, 1.0 - weather.clouds, _interior == null and _quality > 0)
	_focus_lens()
	_count_fps(delta)
	if _tilt.visible:
		# Le flou maquette garde le joueur net, où qu'il soit à l'écran.
		var vs := get_viewport().get_visible_rect().size
		var fp := camera.unproject_position(Vector3(eye.x, eye_h + 1.0, eye.y)) / vs
		var tm := _tilt.material as ShaderMaterial
		var pv: Variant = tm.get_shader_parameter("focus")
		var prev: Vector2 = pv if pv is Vector2 else Vector2(0.5, 0.54)
		tm.set_shader_parameter("focus", prev.lerp(fp.clamp(Vector2(0.36, 0.38), Vector2(0.64, 0.6)) if car == null else fp.clamp(Vector2(0.2, 0.25), Vector2(0.8, 0.8)), minf(1.0, delta * 6.0)))

	# Interface
	# Ce qu'on peut faire ici : recalculé une image sur trois (cherche parmi toutes les voitures et les gens).
	if menu.is_open or shop.is_open or deals.is_open or clothes.is_open or not player.alive or days.busy():
		_ctx = []
	elif Engine.get_process_frames() % 3 == 0:
		_ctx = _context()
	var ctx := _ctx
	var prompt := ""
	if not ctx.is_empty() and Controls.last_device != "touch":
		prompt = ctx[1]
	hud.quiet = strip.is_open
	hud.set_prompt(Controls.pad("action") if Controls.last_device == "gamepad" else "E", prompt)
	touch.action_label = ctx[0] if not ctx.is_empty() else ""
	touch.driving = player.driven != null
	_update_help(delta)
	hud.racing = races.panel.bottom()
	_radio_plate.refresh(delta, not (menu.is_open or shop.is_open or deals.is_open or city_map.visible or races.panel.visible))
	_speedo.show_car(player.driven if not (menu.is_open or shop.is_open or deals.is_open) else null)
	hud.begin_bubbles()
	for n in npcs.npcs:
		if n.seen:
			n.model.set_shadow(n.pos2.distance_squared_to(player.pos2) < 27.0 * 27.0)
		if n.bubble_text == "":
			continue
		var h := (1.0 if n.fall > 0.5 else 1.75) * float(n.look.get("scale", 1.0)) * CharacterModel.SCALE + 0.25
		hud.bubble(camera, Vector3(n.glide.pos.x, n.model.position.y + h, n.glide.pos.y), n.bubble_text, n.bubble_text.ends_with("!"))
	if car and _horn_bubble > 0:
		hud.bubble(camera, Vector3(car.glide.pos.x, car.model.position.y + 2.6, car.glide.pos.y), "Tuut tuut !", true)
	for v in vehicles:
		if v.bubble_text != "":
			hud.bubble(camera, Vector3(v.glide.pos.x, v.model.position.y + 2.6, v.glide.pos.y), v.bubble_text, true)
	hud.end_bubbles()
	hud.set_stats(player.health, player.money, player.dirty)
	hud.held.set_weapon(player.weapon, player.weapons[posmod(player.weapons.find(player.weapon) + 1, player.weapons.size())], player.ammo)
	var left := player.loaded(player.weapon)
	hud.held.mags = {player.weapon: left} if left >= 0 else {}
	hud.held.reload = player.reload_t / Player.reload_time(player.reload_id) if player.reload_t >= 0.0 else -1.0
	strip.note_used(player.weapon)
	if car and not player.riding:
		hud.gauges.set_gauge("Coque" if car is Boat else "Voiture", car.health / 100.0, Color("#5cc3f2") if car.health >= Vehicle.SMOKE_AT else Color("#f08a3c"))
	else:
		if player.swimming and (player.diving or player.breath < player.lungs - 0.05):
			hud.gauges.set_gauge("Souffle", player.breath / player.lungs, Color("#7fd8f0") if player.breath > 2.5 else Color("#f08a3c"))
		else:
			hud.gauges.gauge = {}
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
	elif coups.status() != "":
		hud.set_status(coups.status())
	elif strangers.status() != "":
		hud.set_status(strangers.status())
	elif places.status() != "":
		hud.set_status(places.status(), true)
	elif streets.status() != "":
		hud.set_status(streets.status())
	elif player.riding or (car == null and _bus_status() != ""):
		hud.set_status(_bus_status())
	elif car and car.wrecked:
		hud.set_status("En panne", true)
	elif player.loot_total() > 0:
		hud.set_status("Sac : %d € à écouler%s" % [player.loot_total(), " · masqué" if player.mask_on else ""])
	elif player.mask_on:
		hud.set_status("Masqué")
	else:
		hud.set_status("")
	hud.set_wanted(police.stars, police.stars > 0 and not police.seen)
	_heist_screen()
	_job_markers()
	_update_minimap()
	var siren_d := INF
	for u in police.units:
		if is_instance_valid(u.v) and (u.v as Vehicle).siren:
			siren_d = minf(siren_d, (u.v as Vehicle).pos2.distance_to(player.pos2))
	sound.siren(siren_d)
	city_audio.update(delta, player, camera.yaw, vehicles, clock.darkness(), _interior != null)
	if city_audio.car_event == "shift_up":
		sound.play("gear_shift", -17.0)
		# Une sportive menée fort pétarade au passage de rapport.
		if car and car.style in ["fleche", "cabriolet", "burrasca"] and car.sim and car.sim._gas > 0.8 and randf() < 0.6:
			sound.play("backfire", -12.0, 0.1)
			effects.pop_flame(car.pos2 - car.forward * float(car.spec.length) * 0.5, _ground_at(car.pos2) + 0.35)
	city_audio.car_event = ""
	_update_route(delta)
	_update_pointer()
	_update_threats()
	hud.set_objective(missions.objective_text())
	# (Par paliers de 12 m : sinon les bords d'ombre fourmillent.)
	var reach := ceilf((camera.distance() + _shadow_past) / 12.0) * 12.0
	if absf(reach - _sun.directional_shadow_max_distance) > 0.5:
		_sun.directional_shadow_max_distance = reach
	# Une vraie rentrée d'argent se fête un peu (pas au chargement d'une partie).
	var wealth := player.money + player.dirty
	if _wealth >= 0 and wealth - _wealth >= 20 and player.vehicle == null:
		effects.twinkle(player.pos2, _ground_at(player.pos2))
	_wealth = wealth
	city_audio.set_music("chase" if police.stars > 0 or races.running() else ("quiet" if _interior != null else "calm") if not rescue.radio.on() else "radio", delta)
	_auto_quality(delta)




## Aide courte (étape 20) : seulement les commandes utiles dans la situation (à pied, en voiture),
## affichée 6 s la première fois, puis rangée (rappel dans le menu).
func _update_help(delta := 0.0) -> void:
	var special := harbor_side.help(Controls.last_device == "gamepad") if harbor_side and Controls.last_device != "touch" else ""
	if special == "" and farm_side and Controls.last_device != "touch":
		special = farm_side.help(Controls.last_device == "gamepad")
	if special != "":
		# Grues, bateaux, tracteur : leurs commandes restent affichées tant qu'on s'en sert.
		hud.set_help(special)
		return
	if player.riding or places.playing():
		hud.set_help("")
		return
	if player.swimming and Controls.last_device != "touch":
		hud.set_help(swim_side.help(Controls.last_device == "gamepad"))
		return
	hud.menu_button.visible = Controls.last_device == "touch"
	# Une ligne courte, une seule fois à pied et une fois au volant ; tout le reste est dans le menu pause.
	var mode := "car" if player.vehicle else "foot"
	if not _help_seen.has(mode):
		_help_seen[mode] = 9.0 if mode == "car" and Settings.steering == "wheel" else 6.0
	_help_seen[mode] = maxf(0.0, _help_seen[mode] - delta)
	var pad: bool = Controls.last_device == "gamepad"
	if Controls.last_device == "touch" or _help_seen[mode] <= 0.0:
		hud.set_help("")
	elif mode == "car":
		# (À l'arrêt, la pastille d'action dit déjà comment descendre ; en course, on ne descend pas.)
		var out := "" if absf(player.vehicle.speed) < 1.0 or races.busy() else "%s sortir   ·   " % (Controls.pad("action") if pad else "E")
		# Le volant est nouveau (étape 42) : la toute première fois, on dit comment ça se conduit.
		# (Courte : elle tient entre le compteur et la mini-carte.)
		if Settings.steering == "wheel":
			out = "%s accélérer   ·   %s freiner   ·   stick : volant   ·   " % [Controls.pad("rt"), Controls.pad("lt")] if pad else "Z / S accélérer, freiner   ·   Q / D : volant   ·   "
			hud.set_help(out + "%s commandes" % (Controls.pad("menu") if pad else "Échap"))
		else:
			hud.set_help(out + "%s toutes les commandes" % (Controls.pad("menu") if pad else "Échap"))
	else:
		hud.set_help("%s courir   ·   %s sauter   ·   %s action   ·   %s toutes les commandes" % [Controls.pad("run") if pad else "Maj", Controls.pad("jump") if pad else "Espace", Controls.pad("action") if pad else "E", Controls.pad("menu") if pad else "Échap"])


## Secondes d'aide restantes, à pied et au volant.
var _help_seen := {}


# ————————————————————————— Mise au point —————————————————————————

## Flou maquette réglé dans les options (coupé en qualité basse) et couleurs selon l'heure.
func _focus_lens() -> void:
	var mat := _tilt.material as ShaderMaterial
	# Recherché, le flou s'allège : on doit voir venir les agents et les voitures.
	_lens = move_toward(_lens, 0.45 if police.stars > 0 else 1.0, get_process_delta_time())
	mat.set_shader_parameter("blur", Settings.blur * _lens if _quality > 0 else 0.0)
	mat.set_shader_parameter("night", smoothstep(2.0, 3.0, _sky.moment))
	mat.set_shader_parameter("soft", 0.0 if modern else 1.0)
	mat.set_shader_parameter("room", _decor.rooms.indoors)


var _lens := 1.0
var _fps_wait := 0.0


## Compteur demandé dans les options : images par seconde, triangles et appels de dessin.
func _count_fps(delta: float) -> void:
	_fps_wait -= delta
	if _fps_wait > 0.0:
		return
	_fps_wait = 0.5
	hud.set_fps("" if not Settings.show_fps else "%d images/s · %.1f M triangles · %d appels · qualité %d" % [Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _quality])


# ————————————————————————— Qualité graphique —————————————————————————

func _on_quality(level: int) -> void:
	_quality_auto = level < 0
	if level >= 0:
		_set_quality(level)


func _set_quality(level: int) -> void:
	_quality = level
	# Qualité basse : on retire l'herbe en touffes et les tuiles sculptées (beaucoup de petits triangles).
	_decor.set_fine_detail(level > 0)
	# La lampe principale des boutiques porte des ombres (rendu moderne).
	_decor.rooms.shadows = modern and level > 0
	# En qualité basse, le rendu moderne garde ses couleurs (sans flou) : elles ne coûtent presque rien.
	_tilt.visible = level > 0 or modern
	_lanterns.set_count([0, 14, 26][level] if modern else 0)
	_decor.soften_pools(0.0 if modern and level > 0 else 1.0)
	_fit_resolution()
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level] if modern else (2048 if level == 2 else 1024), true)
	_env.ssao_enabled = modern and level > 0
	_sun.shadow_blur = 1.5 if level > 0 else 0.5
	_shadow_past = [16.0, 24.0, 36.0][level]
	_env.glow_enabled = level > 0


## Hauteur de la vue 3D (lignes) selon la qualité : au-delà, un écran Retina ou 4K demande deux à quatre fois
## plus de travail pour une image à peine plus fine. L'interface, elle, garde toute la définition de l'écran.
const LINES := [720.0, 900.0, 1200.0]
## Si l'appareil peine, on réduit d'abord la définition, cran par cran, avant de toucher à la qualité.
const SHRINK := [1.0, 0.85, 0.72]
var _shrink := 0


func _fit_resolution() -> void:
	# (En mode Compatibility, une définition réduite délave les couleurs : jamais.)
	if not modern:
		return
	var root := get_tree().root
	var k := clampf(LINES[_quality] * SHRINK[_shrink] / maxf(1.0, root.size.y), 0.4, 1.0)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if k < 0.97 else Viewport.SCALING_3D_MODE_BILINEAR
	root.fsr_sharpness = 0.6
	root.scaling_3d_scale = k if k < 0.97 else 1.0


## Cadence : l'écran dicte (synchronisation verticale), sans dépasser une allure que le jeu tient partout ;
## sur un écran à 120 images par seconde, 60 régulières valent mieux que 60 à 120 en dents de scie.
func _pace_frames() -> void:
	Engine.physics_jitter_fix = 0.0
	Engine.max_physics_steps_per_frame = 4
	var hz := DisplayServer.screen_get_refresh_rate()
	_rate = hz / maxf(1.0, roundf(hz / 60.0)) if hz > 1.0 else 60.0
	Engine.max_fps = roundi(_rate) if hz > 90.0 else 0


var _rate := 60.0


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
		# Un creux de deux secondes peut arriver ; deux de suite, c'est trop lourd.
		_perf.slow = _perf.slow + 1 if fps < _rate * 0.9 else 0
		if _perf.slow >= 2:
			_perf.slow = 0
			_perf.warm = 1.5
			if modern and _shrink < SHRINK.size() - 1:
				_shrink += 1
				_fit_resolution()
			elif fps < 40:
				_shrink = 0
				_set_quality(_quality - 1)


# ————————————————————————— Menu et sauvegarde —————————————————————————

func _open_menu() -> void:
	if shop.is_open or deals.is_open or clothes.is_open:
		return
	menu.give_up(_going_on())
	menu.open()
	get_tree().paused = true


## Ce qu'on peut abandonner depuis le menu pause ("" : rien).
func _going_on() -> String:
	if races.busy():
		return "Abandonner la course"
	return "Abandonner : " + String(strangers.tale.def.title) if strangers.tale else ""


func _close_menu() -> void:
	menu.close()
	get_tree().paused = false


# ————————————————————————— Écran titre, options, création —————————————————————————

## Met le jeu en pause derrière un écran plein (titre) : interface du jeu cachée.
func _hold(on: bool) -> void:
	menu.locked = on
	hud.visible = not on
	get_tree().paused = on
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	camera.showcase = on
	# Dans les vues de menu, les maisons abaissées autour du joueur se relèvent toutes.
	if on:
		_decor.veil.raise_all()
		_decor.clear_cutaway()


func _open_title() -> void:
	title.loaded_slot = Settings.slot
	_hold(true)
	camera.showcase_at = Vector3(player.pos2.x, _ground_at(player.pos2), player.pos2.y)
	camera.showcase_dist = 78.0
	camera.showcase_pitch = deg_to_rad(36.0)
	camera.showcase_spin = 0.045
	title.open()


func _close_title() -> void:
	title.close()
	_hold(false)
	camera.snap(player.pos2)


func _continue_slot(n: int) -> void:
	if n == Settings.slot:
		_close_title()
		return
	Settings.slot = n
	Settings.save_settings()
	Settings.boot = "play"
	_reload()


func _new_game(n: int) -> void:
	SaveManager.new(SaveManager.slot_path(n)).clear()
	Settings.slot = n
	Settings.save_settings()
	Settings.boot = "create"
	_reload()


func _reload() -> void:
	get_tree().paused = false
	set_physics_process(false)
	set_process(false)
	get_tree().change_scene_to_file("res://scenes/loading.tscn")


func _open_options() -> void:
	menu.locked = true
	menu.visible = false
	title.visible = false
	options.open()


func _options_closed() -> void:
	_scale_ui()
	if title.is_open:
		title.visible = true
		title.open()
	elif menu.is_open:
		menu.visible = true
		menu.locked = false
		menu.open()
	else:
		menu.locked = false


## On quitte la partie : le décor en construction sur un autre cœur s'arrête d'abord.
func _exit_tree() -> void:
	# (Une fonction gardée au-delà de la partie ferait planter la fermeture.)
	ViewFrame.seen = Callable()
	if _decor:
		_decor.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if player:
			_save()


func snapshot() -> Dictionary:
	var list := []
	for v in vehicles:
		# La circulation ne se sauvegarde pas : elle repart toute seule au chargement.
		if v.kind in ["traffic", "police", "rental", "parked", "port", "boat", "mission", "farm", "own", "scene"]:
			continue
		var entry := {"id": v.id, "kind": v.kind, "name": v.label, "color": v.color.to_html(false),
			"x": v.pos2.x, "y": v.pos2.y, "heading": v.heading, "health": v.health}
		if v.style != "citadine":
			entry.style = v.style
		list.append(entry)
	# Dans le bus, on reprendra la partie sur le trottoir le plus proche.
	var at: Vector2 = world.nearest_node(player.pos2, true).pos if player.riding else (player.street if halls.inside() else harbor_side.save_spot())
	if places.rail.save_spot() != Vector2.INF:
		at = places.rail.save_spot()
	return {
		"zone": ZONE.id,
		"player": {"x": at.x, "y": at.y, "facing": player.facing,
			"money": player.money, "dirty": player.dirty, "health": maxf(1.0, player.health), "weapons": player.weapons,
			"ammo": player.ammo, "weapon": player.weapon, "look": halls.own_look(),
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
		"heists": heists.memory(),
		"weather": weather.snapshot(),
		"home": home.snapshot(),
		"missions": missions.to_save(),
		"rep": rep.to_save(),
		"fortune": money_side.to_save(),
		"street": {"good": streets.good.duplicate(), "recent": streets.recent.duplicate()},
		"strangers": strangers.to_save(),
		"races": races.to_save(),
		"radio": rescue.radio.to_save(),
		"coups": coups.to_save(),
		"places": places.to_save(),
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
	player.dirty = s.player.dirty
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
	heists.recall(s.get("heists", {}))
	weather.apply_save(s.get("weather", {}))
	home.apply_save(s.get("home", {}))
	missions.from_save(s.get("missions", {}))
	rep.from_save(s.get("rep", {}))
	player.wardrobe = s.player.get("wardrobe", []).duplicate(true)
	money_side.apply_save(s.get("fortune", {}))
	streets.good = (s.get("street", {}).get("good", {}) as Dictionary).duplicate()
	streets.recent = (s.get("street", {}).get("recent", []) as Array).duplicate()
	strangers.from_save(s.get("strangers", {}))
	races.from_save(s.get("races", {}))
	rescue.radio.from_save(s.get("radio", {}))
	coups.from_save(s.get("coups", {}))
	places.from_save(s.get("places", {}))
	impound = s.get("impound", {}).duplicate(true)
	for v in vehicles:
		if v.id == s.driving:
			_enter(v, false)


func _reset_positions() -> void:
	if player.vehicle:
		player.vehicle.occupied = false
	player.vehicle = null
	player.collision_layer = Player.LAYER
	player.collision_mask = Player.MASK
	player.pos2 = Vector2(ZONE.spawn.x, ZONE.spawn.y)
	player.facing = deg_to_rad(ZONE.spawn.facing)
	player.vel2 = Vector2.ZERO
	for v in vehicles:
		for def in ZONE.vehicles:
			if def.id == v.id:
				v.place(Vector2(def.x, def.y), deg_to_rad(def.heading))


## Nouvelle partie : la sauvegarde est effacée et la ville repart de zéro (création du personnage).
func _restart() -> void:
	saves.clear()
	Settings.boot = "create"
	_reload()
