class_name CarRadio
extends RefCounted
## La radio de bord (étape 41, lot C) : elle s'allume quand on démarre, sur la station de la voiture ; croix droite (ou R) :
## station suivante, puis silence. L'animateur parle de temps en temps, et raconte les exploits du joueur.
## Stations et phrases : data/radio.gd.

const DATA := preload("res://data/radio.gd")
const DB := -9.0

var g: Node
var p: Player
## Station en cours (-1 : éteinte).
var index := -1
## Le joueur a coupé la radio : elle ne se rallume pas toute seule dans la voiture suivante.
var muted := false
## Texte de l'animateur affiché, et depuis quand la plaque se montre.
var line := ""
var shown := 0.0
var _player: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _streams := {}
## Où en est chaque station : elles continuent sans nous.
var _clock := 0.0
var _car: Vehicle = null
var _level := 0.0
var _duck := 0.0
var _talk := 0.0
var _next := 30.0
var _pending: Array[String] = []
var _last_told := {}
var _said := {}
var _rng := RandomNumberGenerator.new()


func _init(game: Node) -> void:
	g = game
	p = game.player
	_rng.randomize()
	_player = AudioStreamPlayer.new()
	_player.bus = Settings.bus("Musique")
	_player.volume_db = -80.0
	g.add_child(_player)
	_voice = AudioStreamPlayer.new()
	_voice.bus = Settings.bus("Musique")
	_voice.volume_db = -11.0
	g.add_child(_voice)


## La voiture a-t-elle une radio ?
static func has_radio(v: Vehicle) -> bool:
	return v != null and not v is Boat and not v.two_wheels and not v.style in DATA.NONE and not v.spec.get("rescue", false) and not v.wrecked


func on() -> bool:
	return index >= 0 and has_radio(p.vehicle) and not p.riding


func station() -> Dictionary:
	return DATA.STATIONS[index] if index >= 0 else {}


func physics(delta: float) -> void:
	_clock += delta
	shown = maxf(0.0, shown - delta)
	var v: Vehicle = p.vehicle if has_radio(p.vehicle) and not p.riding else null
	if v != _car:
		_car = v
		line = ""
		_talk = 0.0
		_voice.stop()
		if v and not muted:
			_switch(_tuned(v))
		elif v == null:
			shown = 0.0
	if v and Controls.just("radio") and g._busted < 0:
		next()
	var want := 1.0 if v and index >= 0 else 0.0
	_level = move_toward(_level, want, delta * (1.6 if want > _level else 2.8))
	_duck = move_toward(_duck, 1.0 if _talk > 0.0 else 0.0, delta * 3.0)
	_player.volume_db = linear_to_db(maxf(0.0001, _level * lerpf(1.0, 0.32, _duck))) + DB
	if _level <= 0.0 and _player.playing:
		_player.stop()
	if want > 0.0:
		_host(delta)


func _tuned(v: Vehicle) -> int:
	if v.has_meta("station"):
		return int(v.get_meta("station"))
	var id := String(DATA.TUNED.get(v.style, ""))
	for i in DATA.STATIONS.size():
		if DATA.STATIONS[i].id == id:
			return i
	return absi(hash(v.id)) % DATA.STATIONS.size()


## Station suivante ; après la dernière, silence, puis la première.
func next() -> void:
	var i := index + 1
	muted = i >= DATA.STATIONS.size()
	g.sound.play("radio_tune", -14.0, 0.05)
	_switch(-1 if muted else i)
	if _car:
		_car.set_meta("station", index)


func _switch(i: int) -> void:
	index = i
	shown = 4.0
	line = ""
	_talk = 0.0
	_voice.stop()
	if i < 0:
		return
	var id := String(DATA.STATIONS[i].id)
	if not _streams.has(id):
		var s: AudioStreamOggVorbis = load("res://assets/sounds/radio_%s.ogg" % id)
		s.loop = true
		_streams[id] = s
	_player.stream = _streams[id]
	# On prend la chanson en cours de route.
	_player.play(fmod(_clock + i * 11.0, (_streams[id] as AudioStream).get_length()))
	_next = _rng.randf_range(12.0, 30.0) if _pending.is_empty() else _rng.randf_range(4.0, 8.0)


## Le joueur vient de faire quelque chose dont on parlera.
func tell(kind: String) -> void:
	if not DATA.NEWS.has(kind) or _clock - float(_last_told.get(kind, -999.0)) < 90.0 or _pending.has(kind):
		return
	_last_told[kind] = _clock
	_pending.append(kind)
	if _pending.size() > 3:
		_pending.pop_front()
	_next = minf(_next, _rng.randf_range(DATA.HOT[0], DATA.HOT[1]))


func _host(delta: float) -> void:
	if _talk > 0.0:
		_talk -= delta
		shown = maxf(shown, 0.6)
		if _talk <= 0.0:
			line = ""
			_voice.stop()
		return
	_next -= delta
	if _next > 0.0 or _level < 0.9:
		return
	_next = _rng.randf_range(DATA.EVERY[0], DATA.EVERY[1])
	if not _pending.is_empty():
		var kind: String = _pending.pop_front()
		line = "Flash info : " + _choose(kind, DATA.NEWS[kind])
		if not _pending.is_empty():
			_next = 14.0
	else:
		line = _choose(station().id, DATA.CHAT[station().id])
	_talk = DATA.FLASH
	_voice.stream = _babble()
	_voice.pitch_scale = [1.0, 0.92, 1.08, 0.86, 1.14][index % 5]
	_voice.play()


## Jamais deux fois la même phrase de suite.
func _choose(key: String, lines: Array) -> String:
	var i: int = (int(_said.get(key, _rng.randi() % lines.size())) + 1) % lines.size()
	_said[key] = i
	return lines[i]


func _babble() -> AudioStream:
	if not _streams.has("babble"):
		_streams["babble"] = load("res://assets/sounds/radio_babble.wav")
	return _streams["babble"]


func to_save() -> Dictionary:
	return {"muted": muted}


func from_save(d: Dictionary) -> void:
	muted = bool(d.get("muted", false))
