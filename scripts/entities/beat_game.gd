class_name BeatGame
extends RefCounted
## La danse du Poulpe (étape 41, lot E), règles seulement : une suite de pas posés sur les temps de la musique ; on pousse le
## stick (ou on saute, pour le tour) quand le pas arrive. Réglages : data/nightclub.gd.

const DATA := preload("res://data/nightclub.gd")
const DIRS := ["left", "up", "right", "down"]

## Les pas : {beat, move, got: 0 à venir, 1 raté, 2 bien, 3 parfait}.
var notes: Array = []
var combo := 0
var best := 0
## Ambiance de la salle, 0 à 1 : monte avec les pas réussis, retombe avec les ratés.
var heat := 0.25
var next := 0


## from : temps (en battements) où commence le premier pas.
func _init(rng: RandomNumberGenerator, from: float) -> void:
	var was := ""
	for bar in 12:
		var steps: Array = [[0, 2], [0, 1, 2], [0, 1, 2, 3], [0, 1, 1.5, 2, 3]][bar / 3]
		for s in steps:
			var move: String = DIRS[rng.randi() % 4]
			# Jamais trois fois le même de suite, et les doubles pas se répondent.
			if move == was:
				move = DIRS[(DIRS.find(move) + 1 + rng.randi() % 3) % 4]
			was = move
			if bar % 3 == 2 and s == steps.back():
				move = "spin"
			notes.append({"beat": from + bar * 4.0 + float(s), "move": move, "got": 0})


func length() -> float:
	return notes.back().beat + 1.0 if not notes.is_empty() else 0.0


static func seconds(beats: float) -> float:
	return beats * 60.0 / DATA.BPM


## Un pas est tenté : rend "perfect", "good", "bad" (mauvais sens ou trop tôt), "" (rien d'assez proche : sans conséquence).
func step(move: String, beat: float) -> String:
	if next >= notes.size():
		return ""
	var n: Dictionary = notes[next]
	var off := absf(seconds(float(n.beat) - beat))
	if off > DATA.GOOD:
		return ""
	next += 1
	if n.move != move:
		_miss(n)
		return "bad"
	n.got = 3 if off <= DATA.PERFECT else 2
	combo += 1
	best = maxi(best, combo)
	heat = minf(1.0, heat + (0.05 if n.got == 3 else 0.03))
	return "perfect" if n.got == 3 else "good"


## Le temps passe : combien de pas viennent d'être manqués.
func pass_by(beat: float) -> int:
	var lost := 0
	while next < notes.size() and seconds(beat - float(notes[next].beat)) > DATA.GOOD:
		_miss(notes[next])
		next += 1
		lost += 1
	return lost


func _miss(n: Dictionary) -> void:
	n.got = 1
	combo = 0
	heat = maxf(0.05, heat - 0.07)


func over(beat: float) -> bool:
	return beat > length()


## Part des pas réussis (un « bien » compte pour 0,75).
func share() -> float:
	var sum := 0.0
	for n: Dictionary in notes:
		sum += [0.0, 0.0, 0.75, 1.0][int(n.got)]
	return sum / maxf(1.0, notes.size())


func prize() -> Array:
	for k: Array in DATA.PRIZES:
		if share() >= float(k[0]):
			return k
	return DATA.PRIZES.back()
