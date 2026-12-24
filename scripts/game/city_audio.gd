class_name CityAudio
extends Node3D
## Sons de la ville (étape 18) : moteurs selon la vitesse et la boîte de vitesses simulée, pneus qui
## crissent ou chuintent sous la pluie, pas selon le sol, ambiances de quartier qui se fondent
## (port, plage, jardins, biscuiterie, nuit, intérieur), pluie, vent et tonnerre.
## Les sons sont fabriqués par tools/audio/make_sounds.py (assets/sounds/).
## L'oreille (AudioListener3D) suit le joueur et tourne avec la caméra : un moteur à gauche de
## l'écran s'entend à gauche.

const VEHICLES := preload("res://data/vehicles.gd")
const DIR := "res://assets/sounds/"
## Ambiance de base de chaque quartier (id → {couche: niveau}).
const DISTRICT_LAYERS := {
	"carillon": {"city": 1.0},
	"quais": {"port": 1.0, "city": 0.55},
	"port": {"port": 0.8, "docks": 1.0},
	"biscuit": {"industry": 0.9, "city": 0.45},
	"plage": {"beach": 1.0, "city": 0.3},
	"calanques": {"beach": 0.9, "birds": 0.5},
	"pralines": {"birds": 1.0, "city": 0.35},
	"campagne": {"cicadas": 1.0, "birds": 0.45},
	"plaine": {"cicadas": 0.7, "birds": 0.6},
	"village": {"birds": 0.8, "cicadas": 0.4, "city": 0.2},
}
## Couches qui se taisent la nuit (les autres restent).
const DAY_LAYERS := ["city", "birds", "industry", "cicadas"]
## Niveau maximal (dB) de chaque couche d'ambiance.
const LAYER_DB := {"city": -15.0, "port": -14.0, "beach": -12.0, "birds": -17.0, "industry": -18.0, "docks": -15.0, "cicadas": -19.0,
	"night": -16.0, "indoor": -20.0, "rain": -8.0, "wind": -12.0}
const STEP_KINDS := ["stone", "asphalt", "grass", "sand", "wood", "tile", "puddle"]
## Sols de la campagne : ils empruntent les pas d'un sol voisin.
const STEP_LIKE := {"field": "grass", "dirt": "sand"}
## Voitures proches qu'on entend (en plus de la sienne).
const NEAR_CARS := 4
const NEAR_RANGE := 42.0

var world: ZoneWorld
## Le port travaille (1) ou se tait : nuit et pauses (0).
var port_busy := 1.0
var zone: Dictionary
## Météo, donnée par le jeu : pluie 0…1, vent 0…1, sol mouillé 0…1.
var rain := 0.0
var wind := 0.0
var wet := 0.0

var _listener: AudioListener3D
var _layers := {}
var _streams := {}
var _engine: AudioStreamPlayer
var _engine_kind := ""
var _skid: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _near: Array[AudioStreamPlayer3D] = []
var _steps: Array[AudioStreamPlayer] = []
var _step_i := 0
var _stride := 0.0
var _rng := RandomNumberGenerator.new()
var _cough := 0.0
var _shot: AudioStreamPlayer
var _thunder_t := -1.0
## Musique (étape 20) : flânerie et poursuite, en fondu de l'une à l'autre.
var _music := {}


func _init(w: ZoneWorld) -> void:
	world = w
	zone = w.zone
	name = "SonsDeLaVille"
	_rng.seed = 77


func _ready() -> void:
	_listener = AudioListener3D.new()
	add_child(_listener)
	_listener.make_current()
	for id: String in LAYER_DB:
		var file := {"rain": "rain", "wind": "wind", "indoor": "amb_indoor"}.get(id, "amb_" + id) as String
		var p := _looping(file)
		p.volume_db = -80.0
		p.bus = Settings.bus("Ambiance")
		_layers[id] = {"player": p, "level": 0.0}
	_engine = _looping("engine_car")
	_skid = _looping("tire_skid")
	_hiss = _looping("tire_wet")
	for i in NEAR_CARS:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 7.0
		p.max_distance = NEAR_RANGE + 8.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p.stream = _stream("engine_car", true)
		p.volume_db = -80.0
		p.bus = Settings.bus("Effets")
		add_child(p)
		p.set_meta("kind", "engine_car")
		_near.append(p)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = Settings.bus("Effets")
		add_child(p)
		_steps.append(p)
	_shot = AudioStreamPlayer.new()
	_shot.bus = Settings.bus("Effets")
	add_child(_shot)
	for id in ["calm", "chase"]:
		var m := _looping("music_" + id)
		m.bus = Settings.bus("Musique")
		# Elle continue sous l'écran titre et le menu pause.
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.volume_db = -80.0
		m.play()
		_music[id] = {"player": m, "level": 0.0}


func _stream(file: String, loop: bool) -> AudioStream:
	var key := file + ("~" if loop else "")
	if not _streams.has(key):
		var s: AudioStreamWAV = load(DIR + file + ".wav")
		if loop:
			s = s.duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		_streams[key] = s
	return _streams[key]


func _looping(file: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = Settings.bus("Effets")
	p.stream = _stream(file, true)
	p.volume_db = -80.0
	add_child(p)
	return p


## Musique : « calm » (en ville), « chase » (recherché), « quiet » (à l'intérieur : flânerie plus bas).
func set_music(mode: String, delta: float) -> void:
	for id in _music:
		var m: Dictionary = _music[id]
		var want := 0.0
		if id == "chase" and mode == "chase":
			want = 1.0
		elif id == "calm" and not mode in ["chase", "radio"]:
			want = 0.55 if mode == "quiet" else 1.0
		m.level = move_toward(m.level, want, delta * (0.6 if want > m.level else 0.35))
		(m.player as AudioStreamPlayer).volume_db = linear_to_db(maxf(m.level, 0.0001)) - (8.0 if id == "calm" else 5.0)


## Un son ponctuel (clochette de porte, porte, tonnerre).
func play(file: String, volume_db := -10.0, pitch := 1.0) -> void:
	_shot.stream = _stream(file, false)
	_shot.volume_db = volume_db
	_shot.pitch_scale = pitch
	_shot.play()


## Un bruit venu d'un endroit de la ville (grues du port…) : plus faible avec la distance, muet au loin.
func play_at(file: String, at: Vector2, volume_db: float, ear: Vector2, reach := 75.0) -> void:
	var d := at.distance_to(ear)
	if d < reach:
		play(file, volume_db - 22.0 * d / reach, _rng.randf_range(0.94, 1.06))


static func district_id(map: Dictionary, p: Vector2) -> String:
	for d in map.get("districts", []):
		if Rect2(d.x, d.y, d.w, d.h).has_point(p):
			# (Le village, posé dans la campagne, est rangé avant elle.)
			return String(d.get("id", ""))
	return ""


## Une image : player (Player), yaw de la caméra, voitures, nuit 0…1, dedans (bool).
func update(delta: float, player: Player, yaw: float, vehicles: Array[Vehicle], night: float, inside: bool) -> void:
	_listener.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(player.pos2.x, 1.6, player.pos2.y))
	_ambience(delta, player.pos2, night, inside)
	_own_vehicle(delta, player.vehicle)
	_near_vehicles(player, vehicles)
	_footsteps(delta, player)
	_thunder(delta)


# ————————————————————————— Ambiances —————————————————————————

func _ambience(delta: float, at: Vector2, night: float, inside: bool) -> void:
	var want := {}
	var base: Dictionary = DISTRICT_LAYERS.get(district_id(zone, at), {"city": 0.8})
	for id: String in base:
		var v: float = base[id]
		if id == "docks":
			v *= port_busy
		if id in DAY_LAYERS:
			v *= 1.0 - 0.75 * night
		want[id] = v
	want["night"] = night * 0.9
	# Dans une boutique : la rue s'éloigne, la vitrine réfrigérée ronronne.
	var outdoor := 0.22 if inside else 1.0
	for id: String in want:
		want[id] = float(want[id]) * outdoor
	want["indoor"] = 1.0 if inside else 0.0
	want["rain"] = rain * (0.35 if inside else 1.0)
	want["wind"] = wind * (0.2 if inside else 1.0) * 0.9
	for id: String in _layers:
		var l: Dictionary = _layers[id]
		l.level = move_toward(l.level, float(want.get(id, 0.0)), delta * 0.6)
		var p: AudioStreamPlayer = l.player
		if l.level < 0.01:
			if p.playing:
				p.stop()
			continue
		p.volume_db = float(LAYER_DB[id]) + linear_to_db(l.level)
		if not p.playing:
			# Les boucles ne commencent pas toutes au même endroit.
			p.play(_rng.randf() * p.stream.get_length() * 0.8)


## Un éclair vient de tomber : le tonnerre gronde un peu après (la lumière va plus vite que le son).
func thunder_after(delay: float) -> void:
	_thunder_t = delay


func _thunder(delta: float) -> void:
	if _thunder_t < 0.0:
		return
	_thunder_t -= delta
	if _thunder_t < 0.0:
		play("thunder", -6.0 - _rng.randf() * 6.0, _rng.randf_range(0.85, 1.1))


# ————————————————————————— Moteurs —————————————————————————

## Fichier de moteur d'un modèle de véhicule.
static func engine_of(style: String) -> String:
	if VEHICLES.spec(style).get("electric", false):
		return "engine_whine"
	match style:
		"camionnette", "pickup", "garrigue", "cigale", "maquis", "bus":
			return "engine_diesel"
		"vedette", "douane":
			return "engine_boat"
		"chalutier", "remorqueur":
			return "engine_diesel"
		"tracteur":
			return "engine_tractor"
		"cabriolet", "police", "fleche":
			return "engine_sport"
		"libellule":
			return "engine_scooter"
		"rascasse", "chevrette":
			return "engine_moto"
		"dorade":
			return "engine_jet"
		"velo":
			return "bike_freewheel"
		"trottinette", "chariot":
			return "engine_whine"
	return "engine_car"


## Hauteur du moteur : un électrique monte d'un trait, sans vitesses ; un bus gronde plus bas.
static func _pitch(v: Vehicle, throttle: float) -> float:
	if v.spec.get("electric", false):
		return 0.55 + 1.15 * clampf(absf(v.speed) / float(v.spec.max_speed), 0.0, 1.0) + 0.1 * clampf(throttle, 0.0, 1.0)
	return rpm_pitch(v.speed, float(v.spec.max_speed), throttle) * (0.72 if v.style == "bus" else 1.0)


## Régime simulé (hauteur du son) : quatre rapports, le régime monte puis retombe au passage
## de la vitesse supérieure. Renvoie un facteur de hauteur (0,75 au ralenti … 2,2).
static func rpm_pitch(speed: float, max_speed: float, throttle: float) -> float:
	var f := clampf(absf(speed) / maxf(max_speed, 1.0), 0.0, 1.0)
	var gears := 4.0
	var g := minf(floorf(f * gears), gears - 1.0)
	var inside := f * gears - g
	var top := 1.25 + g * 0.22
	return 0.78 + (top - 0.78) * inside * (0.55 + 0.45 * f) + 0.12 * clampf(throttle, 0.0, 1.0) + (0.12 if g > 0 else 0.0)


func _own_vehicle(delta: float, v: Vehicle) -> void:
	if v == null or v.wrecked or v.burnt:
		for p in [_engine, _skid, _hiss, _gravel, _scrape]:
			if p and p.playing:
				p.stop()
		_gear = 1
		return
	var kind := engine_of(v.style)
	if kind != _engine_kind:
		_engine_kind = kind
		_engine.stream = _stream(kind, true)
		_engine.play()
	if not _engine.playing:
		_engine.play()
	var s := absf(v.speed)
	var max_s: float = float(v.spec.max_speed)
	var throttle := clampf(v.accel / maxf(float(v.spec.accel), 1.0), 0.0, 1.0)
	if v.two_wheels and not v.motorbike:
		# Deux-roues sans moteur : le son vient de la vitesse ; à l'arrêt, plus rien.
		var k := clampf(s / max_s, 0.0, 1.0)
		_engine.pitch_scale = 0.7 + 0.8 * k
		_engine.volume_db = -80.0 if k < 0.04 else lerpf(-26.0, -12.0, k)
	else:
		_engine.pitch_scale = _pitch(v, throttle)
		var vol := lerpf(-15.0, -6.0, clampf(throttle * 0.6 + s / max_s * 0.5, 0.0, 1.0))
		# Moteur malade : il tousse et s'étouffe par moments.
		if v.health < Vehicle.STALL_AT:
			_cough -= delta
			if _cough < -0.25:
				_cough = _rng.randf_range(0.4, 1.4)
			if _cough < 0.0:
				vol -= 14.0
		_engine.volume_db = vol
	var skid := SkidMarks.marking(v) != "" and (not v.two_wheels or v.motorbike)
	var skid_db := -10.0
	if v.sim:
		skid = _car_sound(v, delta) > 0.12
		skid_db = _skid_db
	_skid.volume_db = move_toward(_skid.volume_db, skid_db if skid else -60.0, delta * 160.0)
	if _skid.volume_db > -55.0 and not _skid.playing:
		_skid.play()
	elif _skid.volume_db <= -55.0 and _skid.playing:
		_skid.stop()
	var jet: bool = v.spec.get("jet", false)
	if jet != _jet:
		# Le jet-ski : l'eau crachée derrière lui, à la place du chuintement des pneus.
		_jet = jet
		_hiss.stream = _stream("water_jet" if jet else "tire_wet", true)
	var hiss := smoothstep(1.0, 16.0, s) * (1.0 if (v as Boat).hop <= 0.05 else 0.1) if jet else wet * clampf(s / 15.0, 0.0, 1.0)
	if hiss > 0.03:
		_hiss.volume_db = (-13.0 if jet else -22.0) + linear_to_db(hiss)
		if not _hiss.playing:
			_hiss.play()
	elif _hiss.playing:
		_hiss.stop()


var _skid_db := -12.0
var _jet := false
var _gravel: AudioStreamPlayer
var _scrape: AudioStreamPlayer
var _gear := 1
## Passage de rapport ou retour de flamme à jouer (lu puis vidé par le jeu).
var car_event := ""


## La voiture du joueur (étape 32) : le moteur suit le vrai régime de la boîte et le pied sur la pédale,
## les pneus crient selon ce qu'ils glissent, le sol meuble crépite. Renvoie la force du crissement (0…1).
func _car_sound(v: Vehicle, delta: float) -> float:
	var sim := v.sim
	var gas := clampf(sim._gas, 0.0, 1.0)
	if int(sim.h.gears) > 1:
		var low := 0.72 if v.style == "bus" else 1.0
		_engine.pitch_scale = (0.72 + 1.3 * sim.rpm + 0.06 * gas) * low
		if sim.gear != _gear:
			car_event = "shift_up" if sim.gear > _gear else ""
			_gear = sim.gear
	else:
		_engine.pitch_scale = 0.5 + 1.35 * clampf(sim.vel.length() / float(v.spec.max_speed), 0.0, 1.0) + 0.1 * gas
	if v.health >= Vehicle.STALL_AT:
		var push := gas * (0.35 if sim.shift > 0.0 else 1.0)
		_engine.volume_db = lerpf(_engine.volume_db, lerpf(-17.0, -5.0, clampf(push * 0.65 + sim.rpm * 0.4, 0.0, 1.0)), minf(1.0, delta * 14.0))
	var most := 0.0
	for m in sim.marks:
		most = maxf(most, m)
	if sim.air > 0.05:
		most = 0.0
	var loose := DriveFx.DIRT.has(sim.surface)
	var roll := smoothstep(1.5, 14.0, sim.vel.length()) * (1.0 if loose else 0.0) + (most * 0.5 if loose else 0.0)
	if sim.air > 0.05:
		roll = 0.0
	if _gravel == null:
		_gravel = _looping("tire_gravel")
	_gravel.volume_db = move_toward(_gravel.volume_db, -9.0 + linear_to_db(clampf(roll, 0.02, 1.0)) if roll > 0.02 else -60.0, delta * 120.0)
	_gravel.pitch_scale = 0.8 + 0.4 * smoothstep(0.0, 25.0, sim.vel.length())
	if _gravel.volume_db > -50.0 and not _gravel.playing:
		_gravel.play()
	elif _gravel.volume_db <= -50.0 and _gravel.playing:
		_gravel.stop()
	if _scrape == null:
		_scrape = _looping("car_scrape")
	_scrape.volume_db = move_toward(_scrape.volume_db, -9.0 + linear_to_db(sim.scrape) if sim.scrape > 0.05 else -60.0, delta * 260.0)
	if _scrape.volume_db > -50.0 and not _scrape.playing:
		_scrape.play()
	elif _scrape.volume_db <= -50.0 and _scrape.playing:
		_scrape.stop()
	# Sous la pluie et hors du bitume, les pneus ne crient presque plus.
	var cry := most * (0.0 if loose else 1.0 - 0.75 * wet)
	_skid_db = lerpf(-24.0, -8.0, cry)
	_skid.pitch_scale = clampf(0.82 + 0.25 * cry + 0.012 * sim.vel.length() - 0.08 * (float(sim.h.mass) - 1.0) / 2.0, 0.6, 1.5)
	return cry


func _near_vehicles(player: Player, vehicles: Array[Vehicle]) -> void:
	var list: Array = []
	for v: Vehicle in vehicles:
		if v == player.vehicle or v.wrecked or v.burnt or (v.two_wheels and not v.motorbike):
			continue
		if v.driver.is_empty() and not v.occupied:
			continue
		var d := v.pos2.distance_to(player.pos2)
		if d < NEAR_RANGE:
			list.append([d, v])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for i in _near.size():
		var p := _near[i]
		if i >= list.size():
			if p.playing:
				p.stop()
			continue
		var v: Vehicle = list[i][1]
		var kind := engine_of(v.style)
		if p.get_meta("kind") != kind:
			p.set_meta("kind", kind)
			p.stream = _stream(kind, true)
		p.global_position = Vector3(v.pos2.x, 0.8, v.pos2.y)
		var thr := clampf(v.accel / maxf(float(v.spec.accel), 1.0), 0.0, 1.0)
		p.pitch_scale = _pitch(v, thr)
		p.volume_db = lerpf(-16.0, -8.0, clampf(absf(v.speed) / 15.0, 0.0, 1.0))
		if not p.playing:
			p.play(_rng.randf())


# ————————————————————————— Pas —————————————————————————

## Variante de pas pour un sol, mouillé ou non (une fois sur trois une flaque sous la pluie).
func step_file(surface: String, wet_amount: float) -> String:
	var kind: String = STEP_LIKE.get(surface, surface if surface in STEP_KINDS else "stone")
	if wet_amount > 0.4 and surface in ["stone", "asphalt"] and _rng.randf() < wet_amount * 0.45:
		kind = "puddle"
	return "step_%s_%d" % [kind, _rng.randi() % 3]


func _footsteps(delta: float, player: Player) -> void:
	if player.vehicle or not player.alive or player.air > 0.0 or player.jumping:
		_stride = 0.0
		return
	var s := player.vel2.length()
	if s < 0.4:
		_stride = 0.0
		return
	var running := s > Player.WALK * 1.25
	var length := 1.05 if running else 0.72
	_stride += s * delta
	if _stride < length:
		return
	_stride -= length
	_step(player, -13.0 if running else -19.0)


## Un pas tout de suite (retombée d'un saut), plus ou moins lourd (0…1).
func step_now(player: Player, weight: float) -> void:
	_stride = 0.0
	_step(player, lerpf(-19.0, -8.0, weight))


func _step(player: Player, volume: float) -> void:
	var surface := world.surface_at(player.pos2)
	var p := _steps[_step_i]
	_step_i = (_step_i + 1) % _steps.size()
	p.stream = _stream(step_file(surface, wet if surface != "tile" else 0.0), false)
	p.volume_db = volume + _rng.randf_range(-1.5, 1.5)
	p.pitch_scale = _rng.randf_range(0.92, 1.08)
	p.play()
