class_name Sound
extends Node
## Sons synthétisés en code (aucun fichier audio) : klaxon, coups, tirs, taser, caisse.

const RATE := 22050

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _siren: AudioStreamPlayer


func _ready() -> void:
	name = "Sons"
	_streams = {
		"horn": _horn(), "punch": _punch(), "pistol": _shot(0.16, 0.55), "shotgun": _shot(0.32, 0.8),
		"taser": _buzz(), "buy": _chime(), "boom": _boom(), "crash": _crash(),
	}
	_siren = AudioStreamPlayer.new()
	_siren.stream = _siren_loop()
	_siren.volume_db = -80.0
	_siren.bus = Settings.bus("Effets")
	add_child(_siren)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		p.bus = Settings.bus("Effets")
		add_child(p)
		_pool.append(p)


func play(id: String, volume_db := -8.0) -> void:
	if not _streams.has(id):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[id]
	p.volume_db = volume_db
	p.play()


## Sirène de police : distance de la voiture la plus proche (INF = aucune, on coupe).
func siren(distance: float) -> void:
	if distance > 60.0:
		if _siren.playing:
			_siren.stop()
		return
	_siren.volume_db = lerpf(-12.0, -34.0, clampf(distance / 45.0, 0.0, 1.0))
	if not _siren.playing:
		_siren.play()


func honk() -> void:
	play("horn")


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size())
	for i in samples.size():
		data[i] = int(clampf(samples[i], -1, 1) * 100.0) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS
	w.mix_rate = RATE
	w.data = data
	return w


## Deux « tuut » en onde carrée douce.
static func _horn() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for part in 2:
		for i in int(RATE * 0.13):
			var t := float(i) / RATE
			var env := minf(1.0, t / 0.02) * minf(1.0, (0.13 - t) / 0.03)
			s.append(((1.0 if fmod(t * 520.0, 1.0) < 0.5 else -1.0) * 0.5 + sin(TAU * 780.0 * t) * 0.2) * env * 0.9)
		for i in int(RATE * 0.04):
			s.append(0.0)
	return _wav(s)


## « Paf » sourd : sinus grave qui chute, un peu de bruit.
static func _punch() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in int(RATE * 0.12):
		var t := float(i) / RATE
		var env := exp(-t * 35.0)
		s.append((sin(TAU * (140.0 - t * 500.0) * t) * 0.8 + rng.randf_range(-0.3, 0.3)) * env)
	return _wav(s)


## Détonation : bruit qui décroît, avec un « boum » grave. length : durée, body : part du grave.
static func _shot(length: float, body: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var low := 0.0
	for i in int(RATE * length):
		var t := float(i) / RATE
		var env := exp(-t * (14.0 / length * 0.16))
		var n := rng.randf_range(-1, 1)
		low = lerpf(low, n, 0.08)
		s.append((n * (1.0 - body) + low * body * 3.0 + sin(TAU * 70.0 * t) * body * 0.4) * env)
	return _wav(s)


## Explosion : souffle grave et long, grondement qui roule.
static func _boom() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var low := 0.0
	var lower := 0.0
	for i in int(RATE * 1.6):
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.01) * exp(-t * 2.6)
		var n := rng.randf_range(-1, 1)
		low = lerpf(low, n, 0.05)
		lower = lerpf(lower, low, 0.05)
		s.append((low * 2.2 + lower * 5.0 + sin(TAU * (48.0 - t * 12.0) * t) * 0.5 + n * 0.25 * exp(-t * 9.0)) * env)
	return _wav(s)


## Choc de tôle : bruit métallique bref.
static func _crash() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in int(RATE * 0.35):
		var t := float(i) / RATE
		var env := exp(-t * 11.0)
		var ring := sin(TAU * 410.0 * t) * 0.3 + sin(TAU * 645.0 * t) * 0.22 + sin(TAU * 1130.0 * t) * 0.12
		s.append((rng.randf_range(-1, 1) * 0.6 + ring) * env)
	return _wav(s)


static func _buzz() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for i in int(RATE * 0.35):
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.01) * minf(1.0, (0.35 - t) / 0.05)
		s.append((1.0 if fmod(t * 180.0, 1.0) < 0.3 else -0.6) * 0.45 * env * (0.7 + 0.3 * sin(TAU * 31.0 * t)))
	return _wav(s)


## « Ding » de caisse : deux notes claires.
static func _chime() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for note in [1046.5, 1568.0]:
		for i in int(RATE * 0.14):
			var t := float(i) / RATE
			s.append(sin(TAU * note * t) * exp(-t * 14.0) * 0.6)
	return _wav(s)


## « Pin-pon » doux qui tourne en boucle : deux notes qui alternent.
static func _siren_loop() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var phase := 0.0
	for note in [740.0, 554.0]:
		for i in int(RATE * 0.5):
			var t := float(i) / RATE
			phase += note / RATE
			var tri := absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0
			s.append(tri * 0.55 * minf(1.0, t / 0.02) * minf(1.0, (0.5 - t) / 0.02))
	var w := _wav(s)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = s.size()
	return w
