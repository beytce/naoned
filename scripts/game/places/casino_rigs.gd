class_name CasinoRigs
extends RefCounted
## Ce qui bouge sur les tables du casino (étape 41, lot E) : rouleaux et bras des machines, plateau et bille des
## roulettes, cartes qui glissent. Aucune règle ici : on leur dit quoi montrer, ils y vont sans à-coup.

const DATA := preload("res://data/casino.gd")


## Une machine à sous : trois rouleaux et un bras.
class Slot:
	var place: GrandPlace
	var c := Vector2.ZERO
	var reels: Array[MeshInstance3D] = []
	var lever: MeshInstance3D
	var from := [0.0, 0.0, 0.0]
	var to := [0.0, 0.0, 0.0]
	var t := 9.0
	var stops: Array = DATA.REELS
	var pull := 0.0
	## Celui qui y joue (null : libre).
	var who: Npc
	var face := [0, 1, 2]

	func _init(p: GrandPlace, at: Vector2) -> void:
		place = p
		c = at
		for k in 3:
			var r := p.piece("cs_reel_0")
			r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			r.position = p.here(at, 1.12) + Vector3((k - 1) * 0.25, 0, 0.0)
			face[k] = p.rng.randi() % 6
			to[k] = TAU * float(face[k]) / 12.0
			from[k] = to[k]
			r.rotation.x = to[k]
			reels.append(r)
		lever = p.piece("cs_lever_0")
		lever.position = p.here(at, 0.98) + Vector3(0.47, 0, 0.08)

	func spin(result: Array, fast := 1.0) -> void:
		t = 0.0
		stops = DATA.REELS.map(func(x: float) -> float: return x * fast)
		for k in 3:
			from[k] = fposmod(reels[k].rotation.x, TAU)
			face[k] = result[k]
			# Au moins trois tours, puis le bon signe devant.
			to[k] = TAU * float(result[k]) / 12.0 + TAU * (3.0 + k)
			if to[k] - from[k] > TAU * (3.4 + k):
				to[k] -= PI

	func spinning() -> bool:
		return t < float(stops[2]) + 0.12

	## Rend le nombre de rouleaux qui viennent de s'arrêter.
	func update(delta: float) -> int:
		pull = move_toward(pull, 0.0, delta * 2.6)
		lever.rotation.x = 1.15 * sin(minf(pull, 1.0) * PI * 0.5)
		if t > float(stops[2]) + 0.5:
			return 0
		var was := t
		t += delta
		var out := 0
		for k in 3:
			var end: float = stops[k]
			if t < end:
				var u := t / end
				reels[k].rotation.x = lerpf(from[k], to[k], 1.0 - pow(1.0 - u, 1.35))
			else:
				if was < end:
					out += 1
				var left := t - end
				# Il dépasse d'un cran de souris et revient.
				reels[k].rotation.x = to[k] + 0.09 * sin(left * 26.0) * exp(-left * 11.0)
		return out


## Une roulette : le plateau, la bille.
class Wheel:
	var place: GrandPlace
	var c := Vector2.ZERO
	var disc: MeshInstance3D
	var ball: MeshInstance3D
	var speed := 0.25
	var t := 99.0
	var long := DATA.BALL
	var pocket := 0
	var up := 0.0
	var man: Npc
	var sound := false

	func _init(p: GrandPlace, at: Vector2) -> void:
		place = p
		c = at + Vector2(-0.88, 0.0)
		disc = p.piece("cs_wheel_0")
		disc.position = p.here(c, 0.93)
		ball = p.piece("cs_ball_0")
		pocket = p.rng.randi() % 19

	func spin(n: int) -> void:
		t = 0.0
		pocket = n
		speed = 3.4

	func spinning() -> bool:
		return t < long

	func update(delta: float) -> bool:
		var was := t
		t += delta
		speed = lerpf(speed, 0.25, 1.0 - exp(-0.55 * delta))
		disc.rotation.y = fposmod(disc.rotation.y + speed * delta, TAU)
		var u := clampf(t / long, 0.0, 1.0)
		var a := disc.rotation.y + TAU * (pocket + 0.5) / 19.0 - pow(1.0 - u, 1.8) * TAU * 7.0
		var fall := smoothstep(0.7, 0.93, u)
		var hop := absf(sin(u * 60.0)) * 0.05 * smoothstep(0.7, 0.78, u) * (1.0 - smoothstep(0.86, 0.99, u))
		var r := lerpf(0.55, 0.365, fall)
		ball.position = place.here(c, lerpf(1.03, 0.975, fall) + hop) + Vector3(cos(a) * r, 0, -sin(a) * r)
		return was < long and t >= long


## Une table de vingt-et-un : les cartes posées sur le tapis.
class Felt:
	var place: GrandPlace
	var c := Vector2.ZERO
	var man: Npc
	var cards: Array[Dictionary] = []
	var chips: Array[MeshInstance3D] = []
	var busy := 0.0

	func _init(p: GrandPlace, at: Vector2) -> void:
		place = p
		c = at

	## Pose une carte : row « you » ou « bank », la k-ième ; hidden : sur le ventre.
	func deal(row: String, k: int, card: Array, hidden := false) -> void:
		var red: bool = int(card[1]) % 2 == 0
		var mi := place.piece("cs_card_0", {"paint": Color("#c5303c") if red else Color("#22202a")})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var spot := Vector2(-0.3 + 0.17 * k, -0.16) if row == "bank" else Vector2(0.4 + 0.12 * k, 0.24 + 0.03 * k)
		cards.append({"mesh": mi, "from": Vector3(0.9, 1.1, -0.24), "to": Vector3(spot.x, 0.95 + 0.003 * cards.size(), spot.y), "t": 0.0, "row": row,
			"back": 1.0 if hidden else 0.0, "want": 1.0 if hidden else 0.0, "yaw": 0.0 if row == "bank" else -0.45, "gone": -1.0})
		busy = DATA.DEAL
		place.sound_at("card", c, -8.0)

	func reveal() -> void:
		for d in cards:
			d.want = 0.0

	func sweep() -> void:
		for d in cards:
			d.gone = 0.0
			d.from = d.to
			d.to = Vector3(-0.85, 0.96, -0.2)
			d.t = 0.0

	func bet(level: int) -> void:
		clear_chips()
		for k in level + 1:
			var mi := place.piece("cs_chips_0")
			mi.position = place.here(c, 0.945) + Vector3(0.62 + 0.13 * k, 0, 0.52 - 0.05 * k)
			mi.rotation.y = k * 1.3
			chips.append(mi)

	func clear_chips() -> void:
		for mi in chips:
			place.drop(mi)
		chips.clear()

	func update(delta: float) -> void:
		busy = maxf(0.0, busy - delta)
		for d in cards.duplicate():
			d.t = float(d.t) + delta / DATA.DEAL
			var u := smoothstep(0.0, 1.0, clampf(d.t, 0.0, 1.0))
			d.back = move_toward(float(d.back), float(d.want), delta * 4.0)
			var at3: Vector3 = (d.from as Vector3).lerp(d.to, u)
			var flip: float = float(d.back) * PI
			at3.y += sin(flip) * 0.09 + sin(u * PI) * 0.03
			var mi: MeshInstance3D = d.mesh
			mi.global_transform = Transform3D(Basis(Vector3.UP, float(d.yaw) * u + (1.0 - u) * 1.2) * Basis(Vector3.BACK, flip), place.here(c) + at3)
			if float(d.gone) >= 0.0 and float(d.t) >= 1.0:
				place.drop(mi)
				cards.erase(d)
