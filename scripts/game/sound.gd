class_name Sound
extends Node
## Sons synthétisés en code (aucun fichier audio) : pour l'instant, le klaxon.

var _player := AudioStreamPlayer.new()


func _ready() -> void:
	name = "Sons"
	_player.stream = _horn()
	_player.volume_db = -8.0
	add_child(_player)


func honk() -> void:
	_player.play()


## Deux « tuut » en onde carrée douce.
static func _horn() -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	for part in 2:
		for i in int(rate * 0.13):
			var t := float(i) / rate
			var env := minf(1.0, t / 0.02) * minf(1.0, (0.13 - t) / 0.03)
			var s := (1.0 if fmod(t * 520.0, 1.0) < 0.5 else -1.0) * 0.5 + sin(TAU * 780.0 * t) * 0.2
			data.append(int(clampf(s * env, -1, 1) * 90.0) & 0xFF)
		for i in int(rate * 0.04):
			data.append(0)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS
	w.mix_rate = rate
	w.data = data
	return w
