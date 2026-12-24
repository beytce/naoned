class_name HeistTouch
extends RefCounted
## Les gestes des casses, à la main et sur le vif (étape 38, décision du porteur) : crocheter une serrure, trouver la
## combinaison d'un coffre à l'oreille, doser la perceuse ou le coupe-verre. La ville continue de vivre pendant ce temps.
## Logique seule : l'écran est dans scripts/ui/touch_panel.gd. step() renvoie ce qui vient d'arriver :
## « click » (bien joué), « slip » (raté : un petit bruit), « noise » (raté fort), « done ».

## code : quatre touches usées sur un clavier ; choisir au stick, appuyer, retrouver dans quel ordre.
## pick : l'aiguille va et vient, appuyer dans le vert, une fois par goupille.
## dial : tourner la molette ; ça vibre de plus en plus près du bon cran ; appuyer dessus.
## drill, cut : tenir le bouton pour monter, le lâcher pour redescendre ; rester dans la bonne zone.
var kind := ""
## Avancement 0…1, et nombre de goupilles ou de chiffres trouvés.
var progress := 0.0
var step_at := 0
var steps := 1
## Aiguille (pick), cran de la molette 0…1 (dial), chaleur ou vitesse 0…1 (drill, cut).
var value := 0.0
## Zone à viser : milieu et largeur (0…1). Pour la molette elle est secrète (l'écran ne montre que l'écho).
var goal := 0.5
var width := 0.2
## dial : 0…1, ce que l'on entend et sent sous les doigts.
var echo := 0.0
## Rate de peu : le geste est bloqué un instant (s).
var stuck := 0.0
var slips := 0
var speed := 1.0
var _way := 1.0
var _time := 1.0
var rng := RandomNumberGenerator.new()
## code : les quatre chiffres usés, l'ordre à retrouver (rangs), celui sous le doigt, ceux déjà essayés à cette place.
var digits: Array[int] = []
var order: Array[int] = []
var sel := 0
var tried: Array[int] = []
var _flick := 0.0


## known : on connaît déjà le premier chiffre (repéré, ou tuyau).
static func code(known := false) -> HeistTouch:
	var t := HeistTouch.new()
	t.kind = "code"
	t.steps = 4
	t.rng.randomize()
	var pool := range(1, 10)
	while t.digits.size() < 4:
		t.digits.append(pool.pop_at(t.rng.randi() % pool.size()))
	t.digits.sort()
	var left := [0, 1, 2, 3]
	while not left.is_empty():
		t.order.append(left.pop_at(t.rng.randi() % left.size()))
	if known:
		t.step_at = 1
		t.progress = 0.25
	t._free_key(1)
	return t


## Le doigt glisse jusqu'à la prochaine touche pas encore trouvée.
func _free_key(way: int) -> void:
	for i in 4:
		sel = posmod(sel + way, 4)
		if not order.slice(0, step_at).has(sel):
			return


static func pick(pins: int, green: float) -> HeistTouch:
	var t := HeistTouch.new()
	t.kind = "pick"
	t.steps = pins
	t.width = green
	t.speed = 0.75
	t._aim()
	return t


## given : chiffres déjà connus (le code de La Fouine).
static func dial(numbers: int, near: float, given := 0) -> HeistTouch:
	var t := HeistTouch.new()
	t.kind = "dial"
	t.steps = numbers
	t.width = near / 100.0
	t.step_at = mini(given, numbers - 1)
	t.progress = float(t.step_at) / numbers
	t._aim()
	return t


## time : secondes dans la bonne zone pour finir ; from : déjà fait (la perceuse posée continue seule).
static func hold(what: String, time: float, band: float, from := 0.0) -> HeistTouch:
	var t := HeistTouch.new()
	t.kind = what
	t._time = time
	t.width = band
	t.goal = 0.64
	t.progress = from
	return t


func _aim() -> void:
	var was := goal
	for i in 12:
		goal = rng.randf_range(0.12, 0.88)
		if absf(goal - was) > 0.18 and absf(goal - value) > 0.15:
			return


func in_zone() -> bool:
	return absf(value - goal) <= width / 2.0


## turn : stick de gauche à droite (-1…1) ; press : on vient d'appuyer ; held : on tient le bouton.
func step(delta: float, turn: float, press: bool, held: bool) -> Array:
	var out := []
	if stuck > 0.0:
		stuck -= delta
		return out
	match kind:
		"pick":
			value += _way * speed * delta
			if value > 1.0 or value < 0.0:
				value = clampf(value, 0.0, 1.0)
				_way = -_way
			if press:
				if in_zone():
					step_at += 1
					progress = float(step_at) / steps
					speed += 0.12
					out.append("done" if step_at >= steps else "click")
					_aim()
				else:
					slips += 1
					stuck = 0.5
					out.append("slip")
		"dial":
			# Doucement au bord du stick, vite à fond : on balaie, puis on affine.
			value = clampf(value + signf(turn) * (absf(turn) ** 2.2) * 0.42 * delta, 0.0, 1.0)
			echo = clampf(1.0 - (absf(value - goal) - width / 2.0) / 0.16, 0.0, 1.0)
			if press:
				if in_zone():
					step_at += 1
					progress = float(step_at) / steps
					out.append("done" if step_at >= steps else "click")
					_aim()
				else:
					slips += 1
					stuck = 0.7
					out.append("slip")
		"code":
			_flick = maxf(0.0, _flick - delta)
			if absf(turn) < 0.35:
				_flick = 0.0
			elif _flick <= 0.0:
				_flick = 0.24
				_free_key(1 if turn > 0.0 else -1)
				out.append("tick")
			if press:
				if order[step_at] == sel:
					step_at += 1
					progress = float(step_at) / steps
					tried.clear()
					out.append("done" if step_at >= steps else "click")
					if step_at < steps:
						_free_key(1)
				else:
					slips += 1
					stuck = 0.45
					if not tried.has(sel):
						tried.append(sel)
					out.append("slip")
		"drill", "cut":
			value = clampf(value + (0.62 if held else -0.75) * delta, 0.0, 1.0)
			if value >= 0.999:
				slips += 1
				stuck = 2.0
				value = 0.0
				out.append("noise")
				return out
			if held or value > 0.05:
				var k := 1.0 if in_zone() else (0.35 if value < goal else 0.6)
				progress += k * delta / _time
			if progress >= 1.0:
				progress = 1.0
				out.append("done")
	return out


## Vibration à sentir dans la manette : [léger, fort].
func buzz() -> Vector2:
	if stuck > 0.0:
		return Vector2.ZERO
	match kind:
		"dial":
			return Vector2(0.9 if in_zone() else echo * echo * 0.45, 0.35 if in_zone() else 0.0)
		"drill":
			return Vector2(0.3 + value * 0.3, 0.7 if value > goal + width / 2.0 else 0.15)
		"cut":
			return Vector2(0.12 + value * 0.4, 0.5 if value > goal + width / 2.0 else 0.0)
	return Vector2.ZERO
