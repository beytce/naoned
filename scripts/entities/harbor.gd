class_name Harbor
extends RefCounted
## Les navires du port (étape 22) : à quai à heures fixes, ils larguent les amarres, partent au large par
## l'est et reviennent. Logique seule : PortView les dessine, PortGame fait monter le joueur à bord.
## Horaires et trajets : « ships » de data/zones/port.gd (stay : heures à quai ; lane : y du chenal).

## Durée des manœuvres, en secondes (une heure de jeu = 45 s).
const LEAVE_TIME := 72.0
const ARRIVE_TIME := 108.0
## Le large : au-delà, le navire n'est plus visible.
const FAR_X := 1190.0
const HOUR := 45.0

## {def, i, state ("docked", "leaving", "away", "arriving"), u (0…1), pos, heading, hold (on l'attend)}.
var ships: Array[Dictionary] = []
## Événements du tour : [{kind: "leaving"|"away"|"arriving"|"docked", i}].
var events: Array = []
var _hour := -1.0


func _init(data: Dictionary, hour := 9.0) -> void:
	for i in data.get("ships", []).size():
		ships.append({"def": data.ships[i], "i": i, "state": "docked", "u": 0.0, "pos": Vector2.ZERO, "heading": 0.0, "hold": false})
	jump(hour)


static func due(s: Dictionary, hour: float) -> bool:
	return DayClock.open_at(hour, s.def.stay)


## Heures avant le départ prévu (0 s'il n'est pas à quai).
func hours_left(i: int, hour: float) -> float:
	var s := ships[i]
	return fposmod(float(s.def.stay[1]) - hour, 24.0) if s.state == "docked" and due(s, hour) else 0.0


func docked(i: int) -> bool:
	return ships[i].state == "docked"


## Peut-on charger ou décharger ? (à quai, et pas sur le départ)
func ready(i: int) -> bool:
	return docked(i) and (ships[i].hold or hours_left(i, _hour) > 0.3)


## L'heure a sauté (nuit de sommeil, chargement) : chaque navire est là où il doit être.
func jump(hour: float) -> void:
	_hour = hour
	for s in ships:
		s.u = 0.0
		if due(s, hour):
			s.state = "docked"
		else:
			var gone := fposmod(hour - float(s.def.stay[1]), 24.0) * HOUR
			var back := fposmod(float(s.def.stay[0]) - hour, 24.0) * HOUR
			if gone < LEAVE_TIME:
				s.merge({"state": "leaving", "u": gone / LEAVE_TIME}, true)
			elif back < ARRIVE_TIME:
				s.merge({"state": "arriving", "u": 1.0 - back / ARRIVE_TIME}, true)
			else:
				s.state = "away"
		_pose(s)


func update(delta: float, hour: float) -> void:
	events.clear()
	if absf(wrapf(hour - _hour, -12.0, 12.0)) > 0.2:
		var before := ships.map(func(s): return s.state)
		jump(hour)
		for s in ships:
			if s.state == "docked" and before[s.i] != "docked":
				events.append({"kind": "docked", "i": s.i})
		return
	_hour = hour
	for s in ships:
		var was: String = s.state
		match was:
			"docked":
				if not due(s, hour) and not s.hold:
					s.state = "leaving"
					s.u = 0.0
			"leaving":
				s.u += delta / LEAVE_TIME
				if s.u >= 1.0:
					s.state = "away"
			"away":
				if due(s, hour) or fposmod(float(s.def.stay[0]) - hour, 24.0) * HOUR < ARRIVE_TIME:
					s.state = "arriving"
					s.u = 0.0
			"arriving":
				s.u += delta / ARRIVE_TIME
				if s.u >= 1.0:
					s.state = "docked"
					s.u = 0.0
		if s.state != was:
			events.append({"kind": s.state, "i": s.i})
		_pose(s)


## Où est le navire : il s'écarte du quai, file vers l'est ; au retour il fait demi-tour devant le port
## (l'étrave regarde toujours le large) puis se range contre le quai.
func _pose(s: Dictionary) -> void:
	var d: Dictionary = s.def
	var dock := Vector2(d.x, d.y)
	var u: float = clampf(s.u, 0.0, 1.0)
	match String(s.state):
		"docked":
			s.pos = dock
			s.heading = 0.0
		"away":
			s.pos = Vector2(FAR_X, d.lane)
			s.heading = 0.0
		"leaving":
			var off := smoothstep(0.0, 0.34, u)
			var run := clampf((u - 0.22) / 0.78, 0.0, 1.0)
			s.pos = Vector2(lerpf(dock.x, FAR_X, run * run), lerpf(dock.y, float(d.lane), off))
			s.heading = 0.0
		"arriving":
			var turn := Vector2(dock.x + 8.0, d.lane)
			if u < 0.5:
				var k := 1.0 - u / 0.5
				s.pos = Vector2(lerpf(turn.x, FAR_X, k * k), d.lane)
				s.heading = PI
			elif u < 0.8:
				s.pos = turn
				s.heading = wrapf(PI + PI * smoothstep(0.0, 1.0, (u - 0.5) / 0.3), -PI, PI)
			else:
				var k := smoothstep(0.0, 1.0, (u - 0.8) / 0.2)
				s.pos = turn.lerp(dock, k)
				s.heading = 0.0


# ————————————————————————— À bord —————————————————————————

func to_local(i: int, p: Vector2) -> Vector2:
	var s := ships[i]
	return (p - (s.pos as Vector2)).rotated(-float(s.heading))


func to_world(i: int, local: Vector2) -> Vector2:
	var s := ships[i]
	return (s.pos as Vector2) + local.rotated(float(s.heading))


static func _in_deck(def: Dictionary, p: Vector2) -> bool:
	for r: Array in def.walk:
		if p.x >= r[0] and p.x <= r[0] + r[2] and p.y >= r[1] and p.y <= r[1] + r[3]:
			return true
	return false


## Un pas sur le pont (repère du navire) : on glisse le long des bords et des panneaux de cale.
func deck_step(i: int, from: Vector2, step: Vector2) -> Vector2:
	var def: Dictionary = ships[i].def
	for t: Vector2 in [step, Vector2(step.x, 0), Vector2(0, step.y)]:
		if _in_deck(def, from + t):
			return from + t
	# Un passage tout proche (coursive un peu décalée) : on s'y glisse au lieu de buter dans le coin.
	var pace := step.length()
	var along := 0 if absf(step.x) > absf(step.y) else 1
	for r: Array in def.walk:
		var ahead: float = from[along] + signf(step[along]) * 0.15
		if ahead < float(r[along]) or ahead > float(r[along]) + float(r[along + 2]):
			continue
		var side := from
		side[1 - along] = move_toward(from[1 - along], clampf(from[1 - along], float(r[1 - along]) + 0.03, float(r[1 - along]) + float(r[3 - along]) - 0.03), pace)
		if absf(from[1 - along] - clampf(from[1 - along], float(r[1 - along]), float(r[1 - along]) + float(r[3 - along]))) < 1.3 and side != from and _in_deck(def, side):
			return side
	return from


## Pied et haut de la passerelle (carte), le navire étant à quai.
func gangway_foot(i: int) -> Vector2:
	var d: Dictionary = ships[i].def
	return Vector2(float(d.x) + float(d.gangway[1]), 226.9)


func gangway_top(i: int) -> Vector2:
	var d: Dictionary = ships[i].def
	return Vector2(d.gangway[0], -float(d.half) + 0.75)


# ————————————————————————— Coques —————————————————————————

## Repousse un cercle (p, r) hors des coques : vecteur à ajouter (ZERO : rien).
func push_out(p: Vector2, r: float) -> Vector2:
	for s in ships:
		if s.state == "away" or p.distance_squared_to(s.pos) > 3600.0:
			continue
		var q := to_local(s.i, p)
		var hl: float = s.def.length / 2.0
		var hw: float = s.def.half
		# L'étrave s'affine.
		if q.x > hl * 0.6:
			hw *= clampf(1.0 - (q.x - hl * 0.6) / (hl * 0.42), 0.05, 1.0)
		var inside := Vector2(clampf(q.x, -hl, hl), clampf(q.y, -hw, hw))
		var d := q - inside
		if d == Vector2.ZERO:
			return Vector2(0, (hw + r - absf(q.y)) * (signf(q.y) if q.y != 0.0 else 1.0)).rotated(float(s.heading))
		if d.length() < r:
			return (d.normalized() * (r - d.length())).rotated(float(s.heading))
	return Vector2.ZERO
