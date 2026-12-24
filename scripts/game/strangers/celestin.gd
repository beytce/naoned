extends StrangerTale
## Célestin, gardien du phare. 1. La lentille : la rapporter du port sans secousse. 2. Dans la brume : rallumer trois
## lanternes en bateau avant qu'un caboteur n'entre. 3. Le frère : tenir la lumière du phare pour le guider entre les douaniers.

const MOLE := Vector2(352.0, 311.0)
const BOX := Vector2(612.0, 196.0)
const LANTERNS: Array[Vector2] = [Vector2(288, 350), Vector2(348, 402), Vector2(446, 436)]
const TIME := 125.0
const SHIP := [Vector2(540, 474), Vector2(452, 446), Vector2(362, 416), Vector2(318, 362), Vector2(314, 322), Vector2(314, 288), Vector2(313, 252)]
const TOP := 11.2

var _box: Node3D
var _in_car: Vehicle
var _crack := 0.0
var _was := Vector2.ZERO
var _tick := 0.0
var _lit := {}
var _posts := []
var _ship: Node3D
var _way_ship: Curve2D
var _u := 0.0
var _leaves := false
var _boat: Vehicle
# Troisième chapitre.
var _spot := Vector2.ZERO
var _beam: MeshInstance3D
var _pool: SpotLight3D
var _brother := {}
var _cutters: Array[Dictionary] = []
var _brother_npc: Npc


func begin() -> bool:
	match chapter:
		0:
			_box = piece("o_lens_box_0")
			put(_box, solid(BOX), 0.3)
			at = Vector2(_box.position.x, _box.position.z)
			goal = at
			go("fetch")
		1:
			_mist_boat()
			for i in LANTERNS.size():
				var node := piece("buoy_0")
				var glow := globe(Color("#584a3c"), 0.3)
				_posts.append({"node": node, "glow": glow, "light": null, "at": LANTERNS[i], "ph": i * 1.7})
			_way_ship = Curve2D.new()
			for q: Vector2 in SHIP:
				_way_ship.add_point(q)
			go("light")
		2:
			go("walk")
	return true


## Sa vedette, au pied du môle, s'il n'y en a pas déjà une.
func _mist_boat() -> void:
	for v: Vehicle in g.vehicles:
		if v is Boat and v.pos2.distance_to(MOLE) < 26.0 and not v.wrecked:
			_boat = v
			return
	var q := MOLE
	while not g.world.is_sea(q + Vector2(0, -1.7)) and q.y < 330.0:
		q.y += 0.25
	var def := {"id": "celestin", "style": "vedette", "x": q.x, "y": q.y, "heading": 180, "color": "#e9dfc8", "color2": "#8f3f38", "kind": "boat"}
	var b := Boat.new(def)
	b.world = g.world
	b.harbor = g.harbor_side.port.harbor
	b.model.set_boat(def)
	g.vehicles.append(b)
	g.add_child(b)
	g.harbor_side.boats.append(b)
	_boat = b


func update(delta: float) -> void:
	match chapter:
		0: _lens(delta)
		1: _mist(delta)
		2: _night(delta)


# ————————————————————————— 1. La lentille —————————————————————————

func _lens(delta: float) -> void:
	match phase:
		"fetch":
			goal = Vector2(_box.position.x, _box.position.z)
		"carry":
			goal = spot_of_host()
			if p.vehicle and is_instance_valid(p.driven):
				# Elle voyage dans le coffre : on ne la voit plus, mais chaque secousse compte.
				_in_car = p.driven
				_free_arms()
				_box.visible = false
				_was = _in_car.motion
				_in_car.model.pop_boot()
				go("ride")
		"ride":
			goal = spot_of_host()
			if not is_instance_valid(_in_car) or _in_car.wrecked or _in_car.burnt:
				lose("La lentille est en miettes.")
				return
			var kick := (_in_car.motion - _was).length() / maxf(delta, 0.001)
			_was = _in_car.motion
			_tick = maxf(0.0, _tick - delta)
			# Un freinage ordinaire fait 17 m/s² ; au-delà, c'est un choc.
			if kick > 32.0 and _tick <= 0.0:
				_tick = 0.35
				_jolt(clampf(kick / 420.0, 0.08, 0.6))
			if p.driven != _in_car:
				goal = _in_car.pos2
				if p.pos2.distance_to(_in_car.pos2) > 90.0:
					lose("Tu as laissé la lentille derrière toi.")
	if _crack >= 1.6:
		lose("La lentille est en miettes.")


func _jolt(k: float) -> void:
	_crack += k
	g.sound.play("glass_break", -16.0 + 8.0 * k, 0.2)
	g.hud.toast(["Attention ! Le verre a tinté.", "Doucement ! Elle se fendille.", "Elle est fêlée. Finis le trajet sur des œufs."][clampi(int(_crack * 2.0), 0, 2)], 2.2)


func spot_of_host() -> Vector2:
	return host.pos2 if host and is_instance_valid(host) else at if chapter > 0 else StrangersSide.spot(who)


# ————————————————————————— 2. Dans la brume —————————————————————————

func _mist(delta: float) -> void:
	g._sky.mist = move_toward(g._sky.mist, 0.0 if _leaves else 1.0, delta * 0.25)
	var left := LANTERNS.size() - _lit.size()
	match phase:
		"light":
			var v: Vehicle = p.driven
			goal = _boat.pos2 if not v is Boat and is_instance_valid(_boat) and not g.swim_side.wet() else _next()
			if left == 0:
				goal = SHIP[4]
				if _u <= 0.0:
					g.hud.toast("Les trois brillent. Écarte-toi de la passe, il arrive !", 3.5)
				go("pass")
			elif pt > TIME:
				_leaves = true
				g.city_audio.play_at("port_horn", SHIP[1], 2.0, p.pos2, 400.0)
				lose("Le caboteur a fait demi-tour dans la brume.")
				return
			if pt > TIME - 45.0:
				_sail(delta, 0.16)
		"pass":
			_sail(delta, 0.99)
			if _u > 0.62 and not has_meta("horn"):
				set_meta("horn", true)
				g.city_audio.play_at("port_horn", _ship_at(), 2.0, p.pos2, 400.0)
			if _u >= 0.96:
				go("home")
		"home":
			_leaves = true
			_sail(delta, 1.0)
			goal = spot_of_host()
			if p.vehicle == null and not g.swim_side.wet() and p.pos2.distance_to(goal) < 9.0:
				g._sky.mist = 0.0
				win()


func _next() -> Vector2:
	var best := Vector2.INF
	for i in LANTERNS.size():
		if not _lit.has(i) and (best == Vector2.INF or LANTERNS[i].distance_to(p.pos2) < best.distance_to(p.pos2)):
			best = LANTERNS[i]
	return best


## Le caboteur avance jusqu'à la part u de sa route.
func _sail(delta: float, upto: float) -> void:
	if _ship == null:
		_ship = piece("trawler_0", {"paint": Color("#6b4a3a"), "paint2": Color("#e6dcc4")})
		_ship.scale = Vector3.ONE * 1.35
		var l := lamp(Color("#ffd69a"), 13.0, 2.4)
		l.reparent(_ship)
		l.position = Vector3(0.5, 5.0, 0)
	var length := _way_ship.get_baked_length()
	var gap := maxf(0.0, upto - _u) * length
	_u = minf(upto, _u + minf(8.5, gap * 0.35 + 0.4) * delta / length)


func _ship_at() -> Vector2:
	return _way_ship.sample_baked(_u * _way_ship.get_baked_length(), true)


func _near_lantern() -> int:
	if not p.driven is Boat or absf(p.driven.speed) > 6.0:
		return -1
	for i in LANTERNS.size():
		if not _lit.has(i) and p.driven.pos2.distance_to(LANTERNS[i]) < 8.0:
			return i
	return -1


func _light(i: int) -> void:
	_lit[i] = true
	var post: Dictionary = _posts[i]
	var fig: CharacterModel = p.driven.model._driver
	if fig:
		fig.hands().begin("give", here(LANTERNS[i], 1.4))
	g.sound.play("phone_click", -8.0)
	post["wake"] = 0.45


# ————————————————————————— 3. Le frère —————————————————————————

func _night(delta: float) -> void:
	match phase:
		"walk":
			goal = spot_of_host()
			if host and near(host, 3.5) and free_hands():
				_take_light()
		"beam":
			_guide(delta)
		"ashore":
			_brother.speed = 0.0
			if pt > 0.7 and _brother_npc == null:
				_brother_npc = actor(_brother.land, {"skin": "#d9a47c", "iris": "#4a7fa8", "hair": "#8f8c8a", "hair_style": "bald", "head": "b", "eyes": "set", "brows": "setbushy",
					"mouth": "setsmile", "beard": "full", "body": "b", "outfit": "shirt", "shirt": "#38465c", "pants": "#4a4038", "shoes": "#2c2624", "scale": 1.02, "role": "docker"}, "Son frère", 0.0)
				_brother_npc.model.hands().begin("leap", Vector3.INF)
				g.sound.play("boat_step", -8.0)
			if _brother_npc and calm(_brother_npc) and host and is_instance_valid(host):
				set_meta("leads", true)
				step(host, _brother_npc.pos2, 2.6, delta, 0.95)
				if step(_brother_npc, host.pos2, 4.4, delta, 0.95) and not has_meta("hug"):
					set_meta("hug", true)
					host.model.hands().begin("hug")
					_brother_npc.model.hands().begin("hug")
					set_meta("until", pt + 2.6)
			if pt > float(get_meta("until", 9.0)):
				win()


func _take_light() -> void:
	p.acting = true
	p.facing = PI / 2.0
	p.vel2 = Vector2.ZERO
	p.model.hands().work = "crank"
	_spot = Vector2(400, 372)
	_brother = {"pos": Vector2(470, 452), "yaw": PI, "speed": 0.0, "node": piece("boat_0", {"paint": Color("#54606b"), "paint2": Color("#8a6a48")}), "lamp": lamp(Color("#ffb870"), 7.0, 1.4)}
	for r: Array in [[Vector2(300, 362), Vector2(392, 350), Vector2(352, 392)], [Vector2(470, 398), Vector2(410, 436), Vector2(452, 366)]]:
		var c := {"pos": r[0], "yaw": 0.0, "speed": 0.0, "route": r, "leg": 1, "see": 0.0, "node": piece("customs_boat_0", {"paint": Color("#33455f"), "paint2": Color("#e8e4d8")}), "lamp": lamp(Color("#9fd0ff"), 9.0, 1.8), "fan": fan(0.5, 17.0)}
		_cutters.append(c)
	_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 5.5
	cyl.height = 1.0
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false
	_beam.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.93, 0.7, 0.10)
	_beam.material_override = m
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(_beam)
	things.append(_beam)
	_pool = SpotLight3D.new()
	_pool.light_color = Color("#fff0c4")
	_pool.light_energy = 14.0
	_pool.spot_range = 40.0
	_pool.spot_angle = 20.0
	g.add_child(_pool)
	things.append(_pool)
	goal = Vector2.INF
	g.sound.play("port_clank", -12.0)
	g.hud.toast("Stick : tourner la lumière. Les bateaux la suivent… tous les bateaux.", 5.0)
	go("beam")


func _guide(delta: float) -> void:
	p.vel2 = Vector2.ZERO
	p.facing = lerp_angle(p.facing, (_spot - p.pos2).angle(), 1.0 - exp(-4.0 * delta))
	if Controls.just("roll"):
		lose("Tu as lâché la lumière.")
		return
	_spot += Controls.move() * 27.0 * delta
	_spot = _spot.clamp(Vector2(262, 306), Vector2(500, 462))
	var mid := Vector2(356, 372).lerp(_spot, 0.45)
	g.camera.photo_at = mid
	g.camera.photo_dist = 96.0
	# Lui : il va vers la lumière quand il la voit ; sinon il attend, moteur au ralenti.
	var b := _brother
	var sees: bool = (b.pos as Vector2).distance_to(_spot) < 36.0
	_helm(b, _spot if sees else (b.pos as Vector2) + Vector2.from_angle(b.yaw) * 4.0, 6.2 if sees and (b.pos as Vector2).distance_to(_spot) > 3.0 else 0.4, delta)
	for c in _cutters:
		var lured: bool = (c.pos as Vector2).distance_to(_spot) < 33.0
		var to: Vector2 = _spot if lured else c.route[c.leg % 3]
		if not lured and (c.pos as Vector2).distance_to(to) < 5.0:
			c.leg += 1
		_helm(c, to, (5.0 if lured else 3.8) if (c.pos as Vector2).distance_to(to) > 3.0 else 0.5, delta)
		for o in _cutters:
			if not is_same(o, c) and (o.pos as Vector2).distance_to(c.pos) < 14.0:
				c.pos += ((c.pos as Vector2) - (o.pos as Vector2)).normalized() * 2.0 * delta
		var rel: Vector2 = (b.pos as Vector2) - (c.pos as Vector2)
		var spotted := rel.length() < 17.0 and absf(angle_difference(c.yaw, rel.angle())) < 0.5 or rel.length() < 6.0
		c.see = clampf(float(c.see) + (0.75 if spotted else -0.35) * delta, 0.0, 1.0)
		if spotted and c.see > 0.2 and c.see < 0.2 + delta:
			g.sound.play("whistle", -10.0)
		if c.see >= 1.0:
			g.camera.photo_at = Vector2.INF
			lose("Les douaniers l'ont pris dans leurs lampes.")
			return
	var land: Vector2 = g.world.landing(b.pos, Vector2(0, -1), 5.0)
	if land != Vector2.INF and (b.pos as Vector2).distance_to(MOLE) < 30.0:
		b.land = land
		p.acting = false
		p.model.hands().work = ""
		g.camera.photo_at = Vector2.INF
		_beam.visible = false
		_pool.visible = false
		g.sound.play("buy", -10.0)
		go("ashore")


func _helm(b: Dictionary, to: Vector2, want: float, delta: float) -> void:
	var rel := to - (b.pos as Vector2)
	b.yaw = rotate_toward(b.yaw, rel.angle(), 0.95 * delta) if rel.length() > 1.0 else b.yaw
	b.speed = lerpf(b.speed, want * clampf(cos(angle_difference(b.yaw, rel.angle())), 0.3, 1.0), 1.0 - exp(-1.4 * delta))
	var next: Vector2 = (b.pos as Vector2) + Vector2.from_angle(b.yaw) * float(b.speed) * delta
	if g.world.is_sea(next + Vector2.from_angle(b.yaw) * 2.0) or g.world.landing(next, Vector2(0, -1), 3.0) == Vector2.INF:
		b.pos = next


# ————————————————————————— Commun —————————————————————————

func context() -> Array:
	match chapter:
		0:
			if phase == "fetch" and free_hands() and p.pos2.distance_to(at) < 2.0:
				return ["Prendre", "Prendre la caisse, doucement"]
			if phase == "ride" and p.vehicle == null and free_hands() and is_instance_valid(_in_car) and p.pos2.distance_to(_in_car.pos2) < 4.0 and spot_of_host().distance_to(p.pos2) < 60.0:
				return ["Prendre", "Sortir la caisse du coffre"]
			if phase == "carry" and host and near(host, 2.4):
				return ["Donner", "Donner la lentille à Célestin"]
		1:
			var i := _near_lantern()
			if phase == "light" and i >= 0:
				return ["Allumer", "Allumer la lanterne"]
	return []


func action() -> void:
	match chapter:
		0:
			if phase == "carry":
				var q := host.pos2 + (p.pos2 - host.pos2).normalized().orthogonal() * 0.9
				set_down(solid(q), 0.3)
				p.model.hands().begin("stoop", here(q, 0.4))
				poor = _crack >= 0.9
				win()
			else:
				if phase == "ride":
					_in_car.model.pop_boot()
					g.sound.play("boot_close", -10.0)
				p.model.hands().begin("stoop", _box.position + Vector3(0, 0.5, 0), func() -> void:
					_box.visible = true
					lift(_box)
					go("carry"))
		1:
			_light(_near_lantern())


func draw(delta: float) -> void:
	super.draw(delta)
	var now: float = g._time
	for i in _posts.size():
		var post: Dictionary = _posts[i]
		var bob := sin(now * 1.3 + float(post.ph))
		var q: Vector2 = post.at
		(post.node as Node3D).position = Vector3(q.x, Terrain.WATER + 0.1 * bob, q.y)
		(post.node as Node3D).rotation = Vector3(0.07 * sin(now * 1.1 + i), i * 1.3, 0.08 * bob)
		(post.glow as Node3D).position = (post.node as Node3D).transform * Vector3(0, 2.45, 0)
		if post.has("wake"):
			post.wake = maxf(0.0, float(post.wake) - delta)
			if post.wake <= 0.0 and post.light == null:
				post.light = lamp(Color("#ffcf7a"), 17.0, 3.2)
				((post.glow as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color("#fff0b8")
				g.effects.twinkle(q, Terrain.WATER + 1.8)
				g.sound.play("buy", -16.0)
				if _lit.size() < LANTERNS.size():
					g.hud.toast("%d sur %d" % [_lit.size(), LANTERNS.size()], 1.6)
		if post.light:
			(post.light as Node3D).position = (post.glow as Node3D).position
			(post.light as OmniLight3D).light_energy = 3.2 + 0.5 * sin(now * 7.0 + i)
	if _ship:
		var q := _ship_at()
		var ahead := _way_ship.sample_baked(minf(_way_ship.get_baked_length(), _u * _way_ship.get_baked_length() + 4.0), true)
		var yaw := (ahead - q).angle() if ahead.distance_to(q) > 0.5 else -PI / 2.0
		_ship.position = Vector3(q.x, Terrain.WATER + 0.07 * sin(now * 0.9), q.y)
		_ship.basis = Basis(Vector3.UP, -yaw).scaled(Vector3.ONE * 1.35) * Basis(Vector3.RIGHT, 0.03 * sin(now * 0.8))
	if chapter == 2 and not _brother.is_empty():
		_show_boat(_brother, now, 0.5)
		for c in _cutters:
			_show_boat(c, now, 2.6)
			(c.fan as Node3D).visible = phase == "beam"
			(c.fan as Node3D).transform = Transform3D(Basis(Vector3.UP, -float(c.yaw)), Vector3(c.pos.x, Terrain.WATER + 0.35, c.pos.y))
			((c.fan as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color("#cfe6ff").lerp(Color("#ff6a4a"), c.see) * Color(1, 1, 1, 0.24 + 0.3 * float(c.see))
		if phase == "beam":
			var from := Vector3(367.5, _ground_top(), 303.0)
			var to := Vector3(_spot.x, Terrain.WATER, _spot.y)
			var y := (from - to).normalized()
			var x := y.cross(Vector3.UP).normalized()
			_beam.global_transform = Transform3D(Basis(x, y * from.distance_to(to), x.cross(y)), (from + to) / 2.0)
			_pool.global_position = to + Vector3(0, 16.0, 0)
			_pool.global_basis = Basis(Vector3.RIGHT, -PI / 2.0)


func _ground_top() -> float:
	return g._ground_at(Vector2(367.5, 303.0)) + TOP


func _show_boat(b: Dictionary, now: float, up: float) -> void:
	var n: Node3D = b.node
	n.position = Vector3(b.pos.x, Terrain.WATER + 0.06 * sin(now * 1.4 + b.pos.x), b.pos.y)
	n.basis = Basis(Vector3.UP, -float(b.yaw)) * Basis(Vector3.RIGHT, 0.05 * sin(now * 1.1 + b.pos.y))
	(b.lamp as Node3D).position = n.position + Vector3(0, up + 0.9, 0)


func status() -> String:
	match chapter:
		0:
			var glass: String = ["intacte", "un peu fendillée", "fêlée"][clampi(int(_crack * 2.2), 0, 2)]
			return {"fetch": "Va chercher la caisse sur les quais du port", "carry": "Rapporte la lentille à Célestin (%s)" % glass, "ride": "Conduis en douceur (lentille %s)" % glass}.get(phase, "")
		1:
			return {"light": "Allume les lanternes : %d sur %d  (%d s)" % [_lit.size(), LANTERNS.size(), maxi(0, int(TIME - pt))], "pass": "Laisse passer le caboteur", "home": "Retourne voir Célestin"}.get(phase, "")
	return {"walk": "Rejoins Célestin au pied du phare", "beam": "Guide la barque jusqu'au môle, loin des douaniers", "ashore": ""}.get(phase, "")


func gone() -> void:
	super.gone()
	g._sky.mist = 0.0
	if chapter == 2:
		p.acting = false
		p.model.hands().work = ""
		g.camera.photo_at = Vector2.INF
		for c in _cutters:
			if is_instance_valid(c.fan):
				c.fan.queue_free()
