class_name Nightclub
extends GrandPlace
## LE POULPE (étape 41, lot E) : la boîte de nuit des docks. Dehors : la pieuvre du toit bouge ses bras, la file attend, Dédé
## garde la porte (ni arme, ni cagoule, ni police aux trousses). Dedans : la piste s'allume sur les temps, le DJ, le bar, les
## banquettes, et le joueur qui danse (DanceTurn). Réglages et phrases : data/nightclub.gd ; plan : data/grand.gd.

const CLUB := preload("res://data/nightclub.gd")
const LENGTH := CLUB.BEATS * 60.0 / CLUB.BPM
const TILES := Vector2i(10, 8)

var dance: DanceTurn
## Où en est la musique, en battements (ne redescend jamais).
var beat := 0.0
## Couleurs de la piste, éclairs du joueur.
var _flash := 0.0
var _heat := 0.3
var bouncer: Npc
var dj: Npc
var barman: Npc
var _outside: Array[Npc] = []
var _paid := false
var _danced := false
var _hour := -1.0
var _music: AudioStreamPlayer
var _street_music: AudioStreamPlayer
var _tiles: MultiMesh
var _rig: Array[Dictionary] = []
var _specks: MultiMeshInstance3D
var _ball: Node3D
var _cones: Array[Node3D] = []
var _discs: Array[Node3D] = []
var _lamps: Array[OmniLight3D] = []
var _arms: Array[Dictionary] = []
var _roof_ball: Node3D
var _chat := 2.0
var _line_t := 5.0
var _refuse_t := 0.0
var _drawn := -1


func _init(places: Object) -> void:
	super(places, "poulpe")
	if h.is_empty():
		return
	var d: Dictionary = h.shell.def
	h.roof = Vector2(d.x + d.w / 2.0, d.y + d.h / 2.0 + 0.6)
	h.roof_y = g.world.base_at(h.street) + float(d.height) + 0.1


func hook() -> void:
	super()
	g.halls.refuse[hall_id] = _refuse


func open_now() -> bool:
	return g.clock.is_open(CLUB.HOURS)


func floor_rect() -> Rect2:
	return Rect2(spot([s.floor[0], s.floor[1]]), Vector2(s.floor[2] - s.floor[0], s.floor[3] - s.floor[1]))


# ————————————————————————— La porte —————————————————————————

## Pourquoi on n'entre pas ("" : on entre). Appelé quand le joueur pousse la porte.
func _refuse() -> String:
	var why := ""
	if not open_now():
		why = CLUB.SAY.closed
	elif g.police.stars > 0:
		why = CLUB.SAY.wanted
	elif p.mask_on:
		why = CLUB.SAY.mask
	elif p.weapon != "fists":
		why = CLUB.SAY.weapon
	elif not _paid:
		if g.rep.liked("melon"):
			_paid = true
			_door_line(CLUB.SAY.friend)
		elif p.pay(CLUB.ENTRY):
			_paid = true
			p.model.hands().begin("pay")
			g.sound.play("till", -10.0)
			_door_line(pick(CLUB.SAY["in"]))
		else:
			why = CLUB.SAY.poor
	if why != "" and _refuse_t <= 0.0:
		_refuse_t = 3.0
		if calm(bouncer):
			_door_line(why)
			bouncer.model.hands().begin("halt")
			g.sound.play("denied", -12.0)
		else:
			g.hud.toast(why, 2.6)
	return why


func _door_line(text: String) -> void:
	if calm(bouncer):
		bouncer.say(text, 3.0, true)


## La rue devant la boîte : Dédé, la file, la musique étouffée.
func _street(delta: float) -> void:
	_refuse_t -= delta
	var far := p.pos2.distance_to(h.street)
	var want: bool = open_now() and far < 78.0 and not live
	if want and _outside.is_empty() and not ViewFrame.shows(h.street):
		bouncer = _out(h.street + Vector2(1.75, -1.0), _with(CLUB.BOUNCER, {"head": "d", "eyes": "set", "mouth": "setgrim", "body": "b"}), CLUB.BOUNCER_NAME, CLUB.SAY.door)
		bouncer.set_meta("stays", true)
		for k in 4:
			_out(_queue_at(k), _party(look("f" if k % 2 else "m"), k % 2 == 1), "Dans la file", CLUB.SAY.queue)
	elif not _outside.is_empty() and (not want and (far > 78.0 or live or not ViewFrame.shows(h.street))):
		for n in _outside:
			if is_instance_valid(n):
				g.npcs.remove(n)
		_outside.clear()
		bouncer = null
	if _outside.is_empty():
		return
	if calm(bouncer):
		hold(bouncer)
		still(bouncer, delta)
		var close := far < 6.0
		bouncer.facing = rotate_toward(bouncer.facing, (p.pos2 - bouncer.pos2).angle() if close else PI / 2.0 + 0.5 * sin(t * 0.4), 4.0 * delta)
	_line_t -= delta
	var go := _line_t <= 0.0
	if go:
		_line_t = rng.randf_range(11.0, 18.0)
	for k in range(1, _outside.size()):
		var n := _outside[k]
		if not calm(n) or n.has_meta("gone"):
			continue
		hold(n)
		var place: int = n.get_meta("rank")
		if place < 0:
			# Son tour : il passe la porte.
			if not n.has_meta("up"):
				step(n, h.street + Vector2(0, -0.4), 2.2, delta, 0.35)
				if n.pos2.distance_to(h.street + Vector2(0, -0.4)) < 0.5:
					n.set_meta("up", true)
			else:
				n.vel2 = Vector2(0, -2.0)
				n.facing = rotate_toward(n.facing, -PI / 2.0, 9.0 * delta)
				n.step_move(delta)
				if n.pos2.y < (h.porch as Vector2).y + 0.5 or absf(n.vel2.y) < 0.2:
					n.set_meta("gone", true)
					g.npcs.set_present(n, false)
			continue
		if go and place == 0:
			n.set_meta("rank", -1)
			if calm(bouncer):
				bouncer.model.hands().begin("point")
			continue
		if go:
			n.set_meta("rank", place - 1)
		var spot_q := _queue_at(int(n.get_meta("rank")))
		if n.pos2.distance_to(spot_q) > 0.25:
			step(n, spot_q, 1.4, delta, 0.2)
		else:
			still(n, delta)
			face(n, n.pos2 + Vector2(-1.0, 0.25), delta, 3.0)
			# On entend la musique d'ici : ils s'échauffent.
			n.model.hands().work = "groove" if k % 2 == 0 and far < 40.0 else ""
			n.model.hands().turn = fposmod(beat, 64.0)
	# Les places vides se remplissent quand on ne regarde pas.
	if not ViewFrame.shows(_queue_at(3)):
		for k in range(1, _outside.size()):
			var n := _outside[k]
			if n.has_meta("gone"):
				var last := -1
				for j in range(1, _outside.size()):
					last = maxi(last, int(_outside[j].get_meta("rank")))
				n.remove_meta("gone")
				n.remove_meta("up")
				n.set_meta("rank", last + 1)
				n.pos2 = _queue_at(last + 1)
				g.npcs.set_present(n, true)
				break


func _queue_at(k: int) -> Vector2:
	return h.street + Vector2(3.3 + 1.05 * k, -0.55 + (0.12 if k % 2 else -0.12))


func _out(where: Vector2, l: Dictionary, who: String, lines: Array) -> Npc:
	var n := actor(where, l, who, PI)
	people.erase(n)
	n.set_meta("talk_lines", lines)
	n.set_meta("rank", _outside.size() - 1)
	_outside.append(n)
	return n


static func _with(l: Dictionary, over: Dictionary) -> Dictionary:
	var out := l.duplicate(true)
	out.merge(over, true)
	return out


## Tenue de sortie : court, vif, tête nue.
func _party(l: Dictionary, fem: bool) -> Dictionary:
	bare(l)
	var c: String = pick(["#4fc0c9", "#ff7fb0", "#ffd766", "#a274ff", "#fff4dc", "#e8574a", "#5fbf8a"])
	if fem:
		l.merge({"outfit": pick(["dress", "tank"]), "shirt": c, "pants": c if rng.randf() < 0.5 else "#2f2c3a", "shoes": "#2f2c3a"}, true)
	else:
		l.merge({"outfit": pick(["tee", "shirt", "tank"]), "shirt": c, "pants": pick(["#2f2c3a", "#3f5f7a", "#e6dcc8"]), "shoes": "#fff4dc"}, true)
	return l


# ————————————————————————— La salle —————————————————————————

func populate() -> void:
	_heat = 0.3
	dj = one(spot(s.dj), _with(CLUB.DJ, {"head": "b", "eyes": "set"}), CLUB.DJ_NAME, PI / 2.0, CLUB.SAY.dj)
	dj.set_meta("stays", true)
	barman = one(spot(s.bar_man), _party(look("m"), false), "Le barman", PI / 2.0, CLUB.SAY.barman)
	barman.set_meta("stays", true)
	var c := one(spot(s.coats), _party(look("f", "old"), true), "Le vestiaire", PI / 2.0, CLUB.SAY.coats)
	c.set_meta("stays", true)
	c.set_meta("idle", true)
	var f := floor_rect()
	for k in 14:
		# En anneaux, un peu de désordre : personne ne se marche dessus.
		var ring := 1.7 if k < 5 else 3.3
		var a := TAU * (k / 5.0 if k < 5 else (k - 5) / 9.0) + rng.randf_range(-0.12, 0.12)
		var q := f.get_center() + Vector2(cos(a) * ring * 1.22, sin(a) * ring * 0.92)
		var fem := k % 2 == 0
		var n := one(q, _party(look("f" if fem else "m", "old" if k == 6 else ""), fem), "Sur la piste", rng.randf() * TAU, CLUB.SAY.chat)
		n.set_meta("dancer", k)
		n.set_meta("style", ["groove", "groove1", "groove2", "groove3"][(k * 3 + rng.randi() % 2) % 4])
		n.set_meta("ring", a)
	var i := 0
	for q: Array in s.drinkers:
		i += 1
		var n := one(spot(q), _party(look("f" if i % 2 else "m"), i % 2 == 1), "Au bar", -PI / 2.0 + (0.45 if i % 2 else -0.4), CLUB.SAY.chat)
		n.set_meta("sips", true)
	for q: Array in s.sofas:
		i += 1
		var n := one(spot([q[0], q[1]]), _party(look("f" if i % 2 else "m"), i % 2 == 1), "Sur la banquette", deg_to_rad(q[2]), CLUB.SAY.chat)
		n.set_meta("chair", true)
	for q: Array in s.guards:
		var n := one(spot(q), _with(CLUB.BOUNCER, {"head": pick(["a", "d", "e"]), "eyes": "set", "mouth": "setgrim", "skin": pick(["#e4b08b", "#8a5a3c", "#c98f66"]), "tie": "#26232c"}), "Un videur", PI / 2.0)
		n.set_meta("guard", true)
		guards.append(n)
	_lights_on()
	_music = loop("music_club", -7.0, "Musique")
	_music.seek(fposmod(beat * 60.0 / CLUB.BPM, LENGTH))
	loop("party_murmur", -17.0)


func cleared() -> void:
	if dance:
		dance.leave()
		dance = null
	dj = null
	barman = null
	_music = null
	_tiles = null
	_specks = null
	_ball = null
	_rig.clear()
	_cones.clear()
	_discs.clear()
	for l in _lamps:
		if is_instance_valid(l):
			l.queue_free()
	_lamps.clear()


func reset() -> void:
	super()
	for n in _outside:
		if is_instance_valid(n):
			g.npcs.remove(n)
	_outside.clear()
	bouncer = null


# ————————————————————————— À chaque tour —————————————————————————

func physics(delta: float) -> void:
	if h.is_empty():
		return
	var hour: float = g.clock.hour
	if _hour >= 0.0 and _hour < 12.0 and hour >= 12.0:
		_paid = false
		_danced = false
	_hour = hour
	beat += delta * CLUB.BPM / 60.0
	_in_time(delta)
	_street(delta)
	if not live:
		return
	if not inside():
		if not g.halls.busy() and p.pos2.distance_to(h.landing) > 60.0:
			leave()
		return
	if dance:
		dance.update(delta)
		if dance and dance.over:
			dance = null
	_heat = lerpf(_heat, dance.game.heat if dance else 0.3, 1.0 - exp(-1.5 * delta))
	if mood == "panic":
		if dance:
			dance.leave()
			dance = null
		if _music and _music.playing:
			_music.volume_db = move_toward(_music.volume_db, -60.0, 60.0 * delta)
		flee(delta)
		return
	watch(delta, CLUB.SAY.weapon, CLUB.SAY.panic)
	_crowd(delta)


## Le compte des temps colle à ce qu'on entend (pas sur la machine d'essai, qui n'a pas de son).
func _in_time(delta: float) -> void:
	if _music == null or not _music.playing or AudioServer.get_driver_name() == "Dummy":
		return
	var heard := _music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var off := wrapf(heard * CLUB.BPM / 60.0 - fposmod(beat, CLUB.BEATS), -CLUB.BEATS / 2.0, CLUB.BEATS / 2.0)
	if absf(off) > 1.5 and dance == null:
		beat += off if off > 0.0 else off + CLUB.BEATS
	elif absf(off) > 0.02:
		beat += clampf(off, -0.3, 0.3) * minf(1.0, 3.0 * delta)


func _crowd(delta: float) -> void:
	_chat -= delta
	var count := fposmod(beat, 64.0)
	if calm(dj):
		hold(dj)
		still(dj, delta)
		dj.facing = PI / 2.0
		dj.model.hands().work = "dj"
		dj.model.hands().turn = count
	if calm(barman):
		hold(barman)
		still(barman, delta)
		barman.facing = PI / 2.0
		barman.model.hands().work = "shaker"
	var me := dance != null
	for n in people:
		if not calm(n):
			continue
		if n.has_meta("dancer"):
			hold(n)
			n.bump_cooldown = 2.0
			if n.seen and (int(beat / 16.0) + int(n.get_meta("dancer"))) % 3 > 0:
				n.model.vital().feel("happy")
			var home: Vector2 = n.get_meta("home")
			if me:
				# On fait cercle autour de lui.
				var a: float = n.get_meta("ring")
				# Le côté de la caméra (le sud) reste ouvert : personne ne le cache.
				a = PI / 2.0 + 0.75 + fposmod(a - PI / 2.0, TAU) * (TAU - 1.5) / TAU
				var wide := 2.6 if int(n.get_meta("dancer")) < 5 else 3.6
				home = floor_rect().get_center() + Vector2(cos(a) * wide * 1.2, sin(a) * wide * 0.92)
			var hands := n.model.hands()
			if n.pos2.distance_to(home) > 0.3:
				step(n, home, 2.6, delta, 0.25)
				hands.work = ""
			else:
				still(n, delta)
				hands.turn = count + 0.02 * int(n.get_meta("dancer"))
				if me:
					face(n, p.pos2, delta, 5.0)
					hands.work = "clap" if dance.game.combo >= 6 or dance.stage == "end" and float(dance.verdict[0]) > 0.0 else String(n.get_meta("style"))
				else:
					hands.work = n.get_meta("style")
					# Chacun tourne doucement sur lui-même, par phrases de huit temps.
					var turn := float(n.get_meta("ring")) + PI + 0.9 * sin(floorf(beat / 8.0) * 2.4 + int(n.get_meta("dancer")))
					n.facing = rotate_toward(n.facing, turn, 2.0 * delta)
		elif n.has_meta("sips") or n.has_meta("chair"):
			hold(n)
			if n.has_meta("chair"):
				seated(n, delta)
			else:
				still(n, delta)
				face(n, n.pos2 + Vector2.from_angle(float(n.get_meta("way"))), delta, 4.0)
			cup(n, true)
			n.model.hands().work = "sip"
		elif n.has_meta("guard") or n.has_meta("idle"):
			hold(n)
			still(n, delta)
			if _warned <= 0.0:
				n.facing = rotate_toward(n.facing, PI / 2.0 + 0.6 * sin(t * 0.5 + n.get_instance_id() % 7), 1.5 * delta)
			continue
		else:
			continue
		if _chat <= 0.0 and n.seen and not me and rng.randf() < 0.08:
			_chat = rng.randf_range(3.0, 6.0)
			n.say(pick(CLUB.SAY.chat), 2.6, true)


# ————————————————————————— La danse —————————————————————————

func playing() -> Object:
	return dance


func context() -> Array:
	if not live or dance or mood == "panic" or not free_hands() or p.weapon != "fists":
		return []
	if floor_rect().has_point(p.pos2):
		return ["Danser", "Danser"]
	return []


func action() -> void:
	dance = DanceTurn.new(self)


func flash(force: float) -> void:
	_flash = maxf(_flash, force)


## Une belle série : la salle crie.
func shout() -> void:
	g.sound.play("crowd_cheer", -12.0, 0.05)
	var said := 0
	for n in people:
		if calm(n) and n.has_meta("dancer") and said < 2 and rng.randf() < 0.3:
			said += 1
			n.say(pick(CLUB.SAY.ring), 1.5, true)


func applaud(game: BeatGame, verdict: Array) -> void:
	var share := game.share()
	var line: String = CLUB.SAY.win if float(verdict[0]) > 0.8 else (CLUB.SAY.fine if float(verdict[0]) > 0.0 else CLUB.SAY.bad)
	if calm(dj):
		dj.say(line, 3.4, true)
	g.sound.play("crowd_cheer", -6.0 if share > 0.6 else -16.0)
	p.model.vital().feel("happy" if share > 0.4 else "sad")
	if float(verdict[0]) > 0.8:
		g.effects.confetti(p.pos2, g._ground_at(p.pos2), 2.4)
	var prize: int = verdict[1]
	if prize > 0 and not _danced:
		_danced = true
		side.pay(prize, true, p.pos2)
		if float(verdict[0]) > 0.8:
			g.rep.change("melon", 2)
	elif prize > 0:
		g.hud.toast("Un seul prix par nuit : reviens demain.", 2.6)
	g.hud.toast("%s %d %% des pas, %d à la suite." % [verdict[2], roundi(share * 100.0), game.best], 3.4)


func alarmed(from: Vector2) -> void:
	_warned = 0.0
	for n in guards:
		if calm(n):
			n.say(pick(CLUB.SAY.halt), 2.4, true)
		sic(n, from, "")


func sights() -> Array:
	return [[h.street, "club"]] if not h.is_empty() else []


# ————————————————————————— Lumières —————————————————————————

const TONES := [Color("#ff4f9e"), Color("#33d6e0"), Color("#ffd23f"), Color("#8f5bff"), Color("#4fe08a")]

func _lights_on() -> void:
	var f := floor_rect()
	# La piste : 80 dalles lumineuses, une couleur chacune.
	var slab := BoxMesh.new()
	slab.size = Vector3(0.95, 0.05, 0.95)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	slab.material = m
	_tiles = MultiMesh.new()
	_tiles.transform_format = MultiMesh.TRANSFORM_3D
	_tiles.use_colors = true
	_tiles.mesh = slab
	_tiles.instance_count = TILES.x * TILES.y
	for i in _tiles.instance_count:
		var q := f.position + Vector2((i % TILES.x + 0.5) * f.size.x / TILES.x, (i / TILES.x + 0.5) * f.size.y / TILES.y)
		_tiles.set_instance_transform(i, Transform3D(Basis(), here(q, 0.04)))
		_tiles.set_instance_color(i, Color.BLACK)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _tiles
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(mi)
	# Les projecteurs et leurs faisceaux.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.1
	cone.bottom_radius = 0.85
	cone.height = 4.0
	cone.radial_segments = 18
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var pool := QuadMesh.new()
	pool.size = Vector2(2.6, 2.6)
	pool.orientation = PlaneMesh.FACE_Y
	for k in 5:
		# Trois au fond, deux sur les côtés : rien devant la piste, qui cacherait les danseurs.
		var at := f.position + (Vector2(f.size.x * (0.1 + 0.4 * k), f.size.y * 0.02) if k < 3 else Vector2(-1.3 if k == 3 else f.size.x + 1.3, f.size.y * 0.62))
		var head := piece("pl_head_0")
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		beam.material_override = _beam_paint("beam", TONES[k % 5])
		var spot_ := MeshInstance3D.new()
		spot_.mesh = pool
		spot_.material_override = _beam_paint("pool", TONES[k % 5])
		for x: MeshInstance3D in [beam, spot_]:
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(x)
		_rig.append({"at": at, "head": head, "beam": beam, "pool": spot_, "k": k})
	for q: Array in [[0.2, 0.02, 0.0], [0.8, 0.02, 0.0], [-0.13, 0.62, PI / 2.0], [1.13, 0.62, PI / 2.0]]:
		var tr := piece("pl_truss_0")
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		put(tr, f.position + Vector2(f.size.x * float(q[0]), f.size.y * float(q[1])), q[2], 4.05)
	# La boule et ses éclats.
	_ball = piece("pl_ball_0")
	var dot := QuadMesh.new()
	dot.size = Vector2(0.26, 0.2)
	dot.orientation = PlaneMesh.FACE_Y
	dot.material = _beam_paint("dot", Color.WHITE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	mm.instance_count = 60
	for i in 60:
		var r := 1.6 + 7.4 * sqrt(float((i * 37) % 60) / 60.0)
		var a := i * 2.39996
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * r, 0.0, sin(a) * r * 0.8)))
	_specks = MultiMeshInstance3D.new()
	_specks.multimesh = mm
	_specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(_specks)
	for q: Array in s.speakers:
		for z: float in [0.6, 1.42]:
			var c := piece("pl_cone_0")
			c.set_meta("at", [q, z])
			_cones.append(c)
	for sx: float in [-1.0, 1.0]:
		var d := piece("pl_disc_0")
		put(d, spot(s.booth) + Vector2(sx * 0.95 - 0.06, 0.02), 0.0, 1.13)
		_discs.append(d)
	if g.modern:
		for k in 3:
			var o := OmniLight3D.new()
			o.omni_range = 9.0
			o.omni_attenuation = 1.2
			o.light_energy = 1.6
			o.light_specular = 0.4
			g.add_child(o)
			_lamps.append(o)


func _add(n: Node3D) -> void:
	g.add_child(n)
	things.append(n)


static func _beam_paint(kind: String, tone: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/render/club_light.gdshader")
	m.set_shader_parameter("tone", tone)
	m.set_shader_parameter("kind", {"beam": 0, "pool": 1, "dot": 2}[kind])
	return m


# ————————————————————————— À l'écran —————————————————————————

func draw(delta: float) -> void:
	if h.is_empty():
		return
	_roof(delta)
	_hear(delta)
	if not live or _tiles == null:
		return
	super(delta)
	_flash = maxf(0.0, _flash - delta * 2.5)
	var hit := pow(maxf(0.0, cos(fposmod(beat, 1.0) * PI * 0.5)), 2.0)
	_paint_floor(hit)
	var f := floor_rect()
	var up := 4.05
	for r: Dictionary in _rig:
		var k: int = r.k
		var a := beat * 0.4 + k * 1.05
		# Où le faisceau touche la piste : de grands huit, croisés.
		var aim := f.get_center() + Vector2(sin(a) * f.size.x * 0.4, sin(a * 2.0 + k) * f.size.y * 0.34)
		if dance:
			aim = aim.lerp(p.glide.pos if "glide" in p else p.pos2, 0.35 + 0.5 * dance.game.heat)
		var from := here(r.at, up)
		var to := here(aim, 0.05)
		var way := (from - to).normalized()
		var basis := Basis(Quaternion(Vector3.UP, way))
		(r.head as Node3D).transform = Transform3D(basis, from)
		var long := from.distance_to(to)
		(r.beam as Node3D).transform = Transform3D(basis.scaled_local(Vector3(1, long / 4.0, 1)), (from + to) / 2.0)
		(r.pool as Node3D).position = to + Vector3(0, 0.026, 0)
		var tone: Color = TONES[(k + int(beat / 8.0)) % 5]
		var power := (0.5 + 0.5 * hit) * (0.6 + 0.7 * _heat) * (0.0 if mood == "panic" else 1.0)
		for x in ["beam", "pool"]:
			var mat: ShaderMaterial = (r[x] as MeshInstance3D).material_override
			mat.set_shader_parameter("tone", tone)
			mat.set_shader_parameter("power", power)
	_ball.transform = Transform3D(Basis(Vector3.UP, t * 0.7).scaled(Vector3.ONE * 1.1), here(f.get_center() + Vector2(0, -2.6), 3.7))
	_specks.transform = Transform3D(Basis(Vector3.UP, t * 0.22), here(f.get_center(), 0.082))
	(_specks.multimesh.mesh as QuadMesh).material.set_shader_parameter("power", 0.5 if mood == "" else 0.0)
	for c in _cones:
		var q: Array = c.get_meta("at")
		c.transform = Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.0) * (0.95 if q[1] < 1.0 else 0.8)), here(spot(q[0]) + Vector2(0, 0.46 + 0.05 * hit * (0.0 if mood == "panic" else 1.0)), q[1]))
	for d in _discs:
		d.rotation.y -= delta * 3.4 * (0.0 if mood == "panic" else 1.0)
	for k in _lamps.size():
		var a := beat * 0.25 + k * TAU / 3.0
		_lamps[k].position = here(f.get_center() + Vector2(cos(a) * 5.4, sin(a) * 3.6), 2.6)
		_lamps[k].light_color = TONES[(k * 2 + int(beat / 4.0)) % 5]
		_lamps[k].light_energy = (0.7 + 1.5 * hit) * (0.7 + 0.8 * _heat) if mood == "" else 0.2


## Les dalles changent sur chaque temps ; le dessin change toutes les deux mesures, et s'emballe avec l'ambiance.
func _paint_floor(hit: float) -> void:
	var now := int(beat * (2.0 if _heat > 0.75 else 1.0))
	var mid := Vector2(TILES.x - 1, TILES.y - 1) / 2.0
	var kind := int(beat / 8.0) % 4
	for i in _tiles.instance_count:
		var c := Vector2(i % TILES.x, i / TILES.x)
		var tone: Color
		var on := 1.0
		match kind:
			0:
				tone = TONES[(int(c.x) + int(c.y) + now) % 4]
				on = 1.0 if (int(c.x) + int(c.y) + now) % 2 == 0 else 0.35
			1:
				var ring := int(maxf(absf(c.x - mid.x), absf(c.y - mid.y)))
				tone = TONES[posmod(ring - now, 4)]
			2:
				tone = TONES[(int(c.x) / 2 + now) % 5]
				on = 1.0 if (int(c.x) + now) % 4 < 2 else 0.3
			_:
				tone = TONES[(i * 7 + now * 3) % 5]
				on = 0.4 + 0.6 * float((i * 13 + now * 5) % 3) / 2.0
		var lit := (0.2 + 0.5 * on * (0.55 + 0.45 * hit)) * (0.85 + 0.35 * _heat)
		if dance:
			# Sous les pieds du danseur : une onde à chaque pas réussi.
			var away := absf(c.distance_to(mid) - (1.0 - _flash) * 5.0)
			tone = tone.lerp(Color.WHITE, clampf(_flash * (1.4 - away), 0.0, 0.8))
		if mood == "panic":
			tone = Color("#d23b3b")
			lit = 0.25
		_tiles.set_instance_color(i, Color(tone.r * lit, tone.g * lit, tone.b * lit).srgb_to_linear() if g.modern else Color(tone.r * lit, tone.g * lit, tone.b * lit))


## La pieuvre du toit : ses bras ondulent, celui de droite fait tourner une boule à facettes.
func _roof(delta: float) -> void:
	var c: Vector2 = h.roof
	var close: bool = g.player.vehicle == null and p.pos2.distance_to(c) < 75.0 or p.pos2.distance_to(c) < 95.0
	if close == _arms.is_empty():
		for a in _arms:
			a.node.queue_free()
		_arms.clear()
		if _roof_ball:
			_roof_ball.queue_free()
			_roof_ball = null
		if close:
			# [modèle, angle autour du corps, miroir]
			for q: Array in [["pl_arm_0", -0.42, 1.0], ["pl_arm_0", 0.42, -1.0], ["pl_arm_1", 0.98, 1.0], ["pl_arm_2", -1.15, -1.0], ["pl_arm_2", 1.9, 1.0], ["pl_arm_2", -2.1, -1.0]]:
				var mi := MeshInstance3D.new()
				mi.mesh = side.mesh(q[0], {"paint": Color.WHITE})
				mi.material_override = g._decor.decor_material()
				g.add_child(mi)
				_arms.append({"node": mi, "a": q[1], "flip": q[2], "kind": q[0]})
			_roof_ball = MeshInstance3D.new()
			(_roof_ball as MeshInstance3D).mesh = side.mesh("pl_ball_0")
			(_roof_ball as MeshInstance3D).material_override = g._decor.decor_material()
			g.add_child(_roof_ball)
	if _arms.is_empty():
		return
	var party: bool = open_now()
	var base := Vector3(c.x, float(h.roof_y), c.y)
	# La maison s'efface quand elle cache la rue : les bras avec elle.
	var shown := true
	for iv: Dictionary in g._decor.interiors:
		if is_same(iv.interior, h.shell):
			shown = float(iv.opacity) > 0.55
	var k := 0
	for a: Dictionary in _arms:
		k += 1
		var beatw := beat * PI * 0.5 if party else t * 0.6
		var sway := (0.1 if party else 0.05) * sin(beatw + k * 1.3)
		var lift := (0.07 if party else 0.03) * sin(beatw * 0.5 + k * 2.1)
		var b := Basis(Vector3.UP, float(a.a) + sway) * Basis(Vector3.RIGHT, lift)
		var from := base + Vector3(sin(float(a.a)) * 1.2, 0.0, cos(float(a.a)) * 1.2)
		var node: MeshInstance3D = a.node
		node.visible = shown
		node.transform = Transform3D(b.scaled_local(Vector3(float(a.flip), 1, 1)), from)
		if a.kind == "pl_arm_1":
			_roof_ball.visible = shown
			_roof_ball.transform = Transform3D(Basis(Vector3.UP, t * 1.1).scaled(Vector3.ONE * 1.15), from + b * Vector3(0.15, 4.65, 1.35))


## Dehors, on entend la basse à travers le mur.
func _hear(delta: float) -> void:
	var far := p.pos2.distance_to(h.street)
	var want: bool = open_now() and not live and far < 34.0
	if want and _street_music == null:
		_street_music = AudioStreamPlayer.new()
		_street_music.bus = Settings.bus("Ambiance")
		var w: AudioStreamWAV = load("res://assets/sounds/music_club.wav").duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
		_street_music.stream = w
		_street_music.volume_db = -50.0
		g.add_child(_street_music)
		_street_music.play(fposmod(beat * 60.0 / CLUB.BPM, LENGTH))
	elif not want and _street_music:
		_street_music.queue_free()
		_street_music = null
	if _street_music:
		_street_music.volume_db = move_toward(_street_music.volume_db, lerpf(-17.0, -44.0, clampf(far / 34.0, 0.0, 1.0)), 40.0 * delta)


func trial(what: String) -> void:
	if what == "door":
		p.pos2 = h.street + Vector2(0, 2.5)
		return
	if what == "go":
		if dance:
			dance._step("spin")
		else:
			action()
		return
	if dance and what in ["left", "right", "up", "down"]:
		dance._step(what)
		return
	_paid = true
	p.pos2 = {"floor": floor_rect().get_center() + Vector2(0, 2.0), "bar": spot([4.0, 5.2]), "sofas": spot([24.0, 9.0])}.get(what, h.landing - Vector2(0, 1.6))
	g.halls.settle(h, true)
	enter()


func to_save() -> Dictionary:
	return {"paid": _paid, "danced": _danced}


func from_save(d: Dictionary) -> void:
	_paid = d.get("paid", false)
	_danced = d.get("danced", false)
