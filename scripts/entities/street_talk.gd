class_name StreetTalk
extends RefCounted
## Les phrases des passants : choisies selon ce qui se passe (police, arme, météo, heure, quartier, réputation), sans répéter
## les dernières. Le jeu tient `now` à jour ; textes : data/street_talk.gd.

const DATA := preload("res://data/street_talk.gd")

## Étiquettes vraies en ce moment (« rain », « night », « Les Quais »…).
var now: Array[String] = []
var rng := RandomNumberGenerator.new()
## Les dernières phrases dites, pour ne pas les répéter.
var _said: Array[String] = []
## Conversations en cours : [{a, b, lines, i, t}].
var _chats: Array[Dictionary] = []


## Ce qu'un passant répond quand on lui parle.
func line() -> String:
	for tag: String in DATA.URGENT:
		if now.has(tag):
			return _fresh(DATA.URGENT[tag])
	var pool: Array = []
	if rng.randf() < DATA.NOW:
		for tag in now:
			pool.append_array(DATA.NOW_LINES.get(tag, []))
	# (Tout a déjà été dit sur le moment : on parle d'autre chose.)
	return _fresh(pool if pool.any(func(l: String) -> bool: return not _said.has(l)) else DATA.ANY)


func _fresh(from: Array) -> String:
	var left := from.filter(func(l: String) -> bool: return not _said.has(l))
	if left.is_empty():
		left = from
	var l: String = left[rng.randi() % left.size()]
	_said.append(l)
	if _said.size() > 14:
		_said.pop_front()
	return l


## Deux passants entament une conversation.
func begin(a: Npc, b: Npc) -> float:
	var fit := DATA.CHATS.filter(func(c: Dictionary) -> bool: return (not c.has("when") or now.has(c.when)) and not _said.has(c.lines[0]))
	if fit.is_empty():
		return 0.0
	var c: Dictionary = fit[rng.randi() % fit.size()]
	_said.append(c.lines[0])
	if _said.size() > 14:
		_said.pop_front()
	_chats.append({"a": a, "b": b, "lines": c.lines, "i": 0, "t": 0.4})
	return 1.2 + 2.5 * c.lines.size()


func update(delta: float) -> void:
	for c in _chats.duplicate():
		if not is_instance_valid(c.a) or not is_instance_valid(c.b) or c.a.state != Npc.State.CHAT or c.b.state != Npc.State.CHAT or c.i >= c.lines.size():
			_chats.erase(c)
			continue
		c.t -= delta
		if c.t > 0.0:
			continue
		var who: Npc = c.a if int(c.i) % 2 == 0 else c.b
		who.say(c.lines[c.i], 2.3, true)
		c.i += 1
		c.t = 2.5
