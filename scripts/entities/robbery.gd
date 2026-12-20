class_name Robbery
extends RefCounted
## Braquage d'un commerce : on menace le marchand avec une arme, il lève les mains et vide la caisse
## petit à petit ; l'alarme sonne au bout de quelques secondes. Partir plus tôt = partir avec moins.
## Ensuite la caisse reste vide un moment. Pas d'affichage ici : update() renvoie des événements.

const RULES := preload("res://data/rules.gd")
const LINES := {
	"start": ["D'accord, d'accord ! Ne tire pas !", "Prends tout, mais ne me fais pas de mal !", "Du calme, je vide la caisse !"],
	"hurry": ["Je fais aussi vite que je peux !", "C'est tout ce que j'ai !"],
	"done": ["Voilà, c'est tout ! Va-t'en !", "Il n'y a plus rien !"],
	"left": ["Et ne reviens pas !", "La police va te trouver !"],
	"empty": ["Encore toi ?! La caisse est vide !", "Il n'y a plus rien à prendre, file !"],
}

## Caisses vides : id du commerce → secondes avant qu'elle se remplisse.
var cooldowns := {}
## Braquage en cours : {interior, keeper, t, total, taken, alarm} ou vide.
var active := {}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


func robbable(interior: Dictionary) -> bool:
	return interior.def.has("robbery") and active.is_empty()


func empty(interior: Dictionary) -> bool:
	return float(cooldowns.get(interior.def.id, 0.0)) > 0.0


## Arme en main, dans un commerce à braquer, marchand présent.
func start(interior: Dictionary, keeper: Npc) -> void:
	if empty(interior):
		keeper.say(keeper.pick_line(LINES.empty), 2.5, true)
		return
	var r: Dictionary = interior.def.robbery
	active = {"interior": interior, "keeper": keeper, "t": 0.0, "taken": 0,
		"total": rng.randi_range(int(r.cash_min), int(r.cash_max)), "alarm": false}
	keeper.set_meta("hands_up", true)
	keeper.say(keeper.pick_line(LINES.start), 2.5, true)


## inside : l'intérieur où se trouve le joueur (ou null).
## Renvoie : [{kind: "cash", amount} | {kind: "alarm", pos} | {kind: "done"} | {kind: "left"}].
func update(delta: float, player: Player, inside) -> Array:
	for id in cooldowns.keys():
		cooldowns[id] = maxf(0.0, cooldowns[id] - delta)
		if cooldowns[id] <= 0.0:
			cooldowns.erase(id)
	if active.is_empty():
		return []
	var events := []
	var keeper: Npc = active.keeper
	active.t += delta
	if not active.alarm and active.t >= RULES.ROBBERY_ALARM:
		active.alarm = true
		events.append({"kind": "alarm", "pos": keeper.pos2})
		keeper.say(keeper.pick_line(LINES.hurry), 2.0, true)
	# On part, on range son arme, on tombe : le braquage s'arrête là.
	if inside != active.interior or player.weapon == "fists" or not player.alive or player.vehicle:
		keeper.say(keeper.pick_line(LINES.left), 2.5, true)
		events.append({"kind": "left", "taken": active.taken})
		_finish()
		return events
	var due := int(active.total * minf(1.0, active.t / RULES.ROBBERY_TIME))
	if due > active.taken:
		events.append({"kind": "cash", "amount": due - active.taken})
		active.taken = due
	if active.t >= RULES.ROBBERY_TIME:
		keeper.say(keeper.pick_line(LINES.done), 2.5, true)
		events.append({"kind": "done", "taken": active.taken})
		_finish()
	return events


func _finish() -> void:
	var it: Dictionary = active.interior
	cooldowns[it.def.id] = RULES.ROBBERY_COOLDOWN
	var keeper: Npc = active.keeper
	if is_instance_valid(keeper):
		keeper.remove_meta("hands_up")
	active = {}
