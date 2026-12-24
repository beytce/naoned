class_name TableGames
extends RefCounted
## Les règles des jeux du casino (étape 41, lot E), sans affichage : machine à sous, roulette, vingt-et-un. Chances et
## gains : data/casino.gd. Un test joue des milliers de tours pour vérifier ce que garde la maison.

const DATA := preload("res://data/casino.gd")


# ————————————————————————— Machine à sous —————————————————————————

## Un tour : {reels: trois signes (0 à 5), times: gain en fois la mise}.
static func spin(rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randf() * 1000.0
	for id: String in DATA.SLOTS:
		r -= float(DATA.SLOTS[id][1])
		if r < 0.0:
			var k := DATA.SYMBOLS.find(id)
			return {"reels": [k, k, k], "times": int(DATA.SLOTS[id][0])}
	if r < DATA.PAIR:
		var odd := 1 + rng.randi() % 5
		var out := [0, 0, 0]
		out[rng.randi() % 3] = odd
		return {"reels": out, "times": 1}
	# Perdu : jamais trois pareils, ni deux mirabelles.
	while true:
		var out := [rng.randi() % 6, rng.randi() % 6, rng.randi() % 6]
		if out.count(0) < 2 and not (out[0] == out[1] and out[1] == out[2]):
			return {"reels": out, "times": 0}
	return {}


# ————————————————————————— Roulette —————————————————————————

const POCKETS := 19

static func wheel(rng: RandomNumberGenerator) -> int:
	return rng.randi() % POCKETS


## Le pari k (DATA.ROULETTE) gagne-t-il quand la bille tombe en n ? Rend le gain en fois la mise.
static func roulette_pays(k: int, n: int) -> int:
	var b: Array = DATA.ROULETTE[k]
	var good := false
	if b[2] is Array:
		good = n >= int(b[2][0]) and n <= int(b[2][1])
	else:
		good = n > 0 and (n % 2 == 1) == (b[2] == "odd")
	return int(b[1]) if good else 0


# ————————————————————————— Vingt-et-un —————————————————————————

## Une partie : cartes [valeur 1 à 13, couleur 0 à 3].
class TwentyOne:
	var rng: RandomNumberGenerator
	var shoe: Array = []
	var you: Array = []
	var bank: Array = []
	## "play" (à toi), "bank" (à la banque), "done".
	var phase := "play"
	var doubled := false

	func _init(r: RandomNumberGenerator) -> void:
		rng = r

	func shuffle() -> void:
		shoe.clear()
		for k in 104:
			shoe.append([k % 13 + 1, (k / 13) % 4])
		for k in range(shoe.size() - 1, 0, -1):
			var j := rng.randi() % (k + 1)
			var c: Array = shoe[k]
			shoe[k] = shoe[j]
			shoe[j] = c

	func start() -> void:
		if shoe.size() < 26:
			shuffle()
		you = [shoe.pop_back()]
		bank = [shoe.pop_back()]
		you.append(shoe.pop_back())
		bank.append(shoe.pop_back())
		doubled = false
		phase = "bank" if natural(you) else "play"

	func hit() -> void:
		if phase != "play":
			return
		you.append(shoe.pop_back())
		if total(you) >= 21:
			phase = "bank"

	func stand() -> void:
		if phase == "play":
			phase = "bank"

	func double_up() -> void:
		if phase == "play" and you.size() == 2:
			doubled = true
			you.append(shoe.pop_back())
			phase = "bank"

	## La banque joue une carte ; faux quand elle a fini.
	func bank_step() -> bool:
		if phase != "bank":
			return false
		if total(you) > 21 or natural(you) or total(bank) >= 17:
			phase = "done"
			return false
		bank.append(shoe.pop_back())
		return true

	static func total(hand: Array) -> int:
		var sum := 0
		var aces := 0
		for c: Array in hand:
			sum += mini(int(c[0]), 10)
			aces += 1 if int(c[0]) == 1 else 0
		return sum + 10 if aces > 0 and sum <= 11 else sum

	static func natural(hand: Array) -> bool:
		return hand.size() == 2 and total(hand) == 21

	## Gain en fois la mise de départ (la mise doublée compte pour deux).
	func pays() -> float:
		var stake := 2.0 if doubled else 1.0
		var a := total(you)
		var b := total(bank)
		if a > 21:
			return 0.0
		if natural(you):
			return 1.0 if natural(bank) else 2.5
		if natural(bank):
			return 0.0
		if b > 21 or a > b:
			return 2.0 * stake
		return stake if a == b else 0.0
