class_name Economy
extends RefCounted
## Les commerces du joueur (étape 37) : achat, travaux, gérant, recette qui s'accumule en caisse, argent sale
## qu'on y dépose et qui en ressort propre. Réglages dans data/economy.gd. Logique seule, aucun affichage.

const DATA := preload("res://data/economy.gd")
const DAY := preload("res://data/rules.gd").DAY_LENGTH

## id → {level, manager, till (€ propres en caisse), stock (€ sales à blanchir), hide (attente de la cachette)}
var owned := {}
## Temps joué pas encore « dormi » : le sommeil fait travailler les commerces, mais jamais plus que le temps
## vraiment passé à jouer (sinon il suffirait de dormir pour s'enrichir).
var awake := 0.0
## Temps avant la prochaine paie des gérants.
var payday := DAY
## Le plus haut titre atteint (on ne le perd pas).
var rank := 0


func has(id: String) -> bool:
	return owned.has(id)


static func known(id: String) -> bool:
	return DATA.BUSINESSES.has(id)


func gain(id: String) -> float:
	return float(DATA.LEVELS[int(owned[id].level)].gain) if owned.has(id) else 1.0


## Recette par journée ; share : ce qu'en laisse la bande du quartier (1 en temps normal).
func income(id: String, share := 1.0) -> float:
	return float(DATA.BUSINESSES[id].income) * gain(id) * share


func wash(id: String) -> float:
	return float(DATA.BUSINESSES[id].wash) * gain(id)


## Ce que la lessiveuse peut contenir en tout.
func stock_cap(id: String) -> int:
	return int(wash(id) * DATA.STOCK_DAYS)


func stock_room(id: String) -> int:
	return maxi(0, stock_cap(id) - ceili(owned[id].stock)) if owned.has(id) else 0


## "" si c'est fait, sinon pourquoi pas.
func buy(id: String, player: Player) -> String:
	if has(id):
		return "C'est déjà à toi."
	var b: Dictionary = DATA.BUSINESSES[id]
	var why := _pay(player, int(b.price), b.get("any", false))
	if why == "":
		owned[id] = {"level": 0, "manager": false, "till": 0.0, "stock": 0.0, "hide": 0.0}
	return why


func upgrade(id: String, player: Player) -> String:
	var next := int(owned[id].level) + 1
	if next >= DATA.LEVELS.size():
		return "On ne peut pas faire mieux."
	var why := _pay(player, DATA.level_cost(id, next), false)
	if why == "":
		owned[id].level = next
	return why


func hire(id: String, player: Player) -> String:
	if owned[id].manager:
		return "Il y a déjà un gérant."
	var why := _pay(player, DATA.manager_cost(id), false)
	if why == "":
		owned[id].manager = true
	return why


static func _pay(player: Player, price: int, any: bool) -> String:
	if player.pay(price, not any):
		return ""
	if not any and player.purse() >= price:
		return "Le notaire ne prend que de l'argent propre. Il t'en manque %d €." % (price - player.money)
	return "Il te manque %d €." % (price - (player.purse() if any else player.money))


## Ramasse la caisse (argent propre). Renvoie la somme.
func collect(id: String, player: Player) -> int:
	var sum := int(owned[id].till)
	owned[id].till -= sum
	player.money += sum
	return sum


## Dépose de l'argent sale (autant que possible). Renvoie la somme.
func deposit(id: String, player: Player, amount := 1 << 30) -> int:
	var sum := mini(mini(amount, player.dirty), stock_room(id))
	player.dirty -= sum
	owned[id].stock += sum
	return sum


## Reprendre l'argent sale pas encore blanchi.
func withdraw(id: String, player: Player) -> int:
	var sum := int(owned[id].stock)
	owned[id].stock -= sum
	player.dirty += sum
	return sum


## Les commerces travaillent pendant tant de secondes. share(id) → part de recette (bande hostile).
## Renvoie ce que les gérants viennent de verser (0 la plupart du temps) ; le jeu le remet au joueur.
func work(seconds: float, share := Callable()) -> int:
	var days := seconds / DAY
	for id: String in owned:
		var o: Dictionary = owned[id]
		o.hide = maxf(0.0, float(o.hide) - seconds)
		var day := income(id, float(share.call(id)) if share.is_valid() else 1.0)
		# La caisse pleine n'arrête que la recette ; ce qui sort de la lessiveuse s'y ajoute toujours.
		var top := day * DATA.TILL_DAYS
		if o.till < top or o.manager:
			o.till += minf(day * days, INF if o.manager else maxf(0.0, top - float(o.till)))
		var washed := minf(float(o.stock), wash(id) * days)
		o.stock -= washed
		o.till += washed * (1.0 - DATA.WASH_TAX)
	payday -= seconds
	var paid := 0
	while payday <= 0.0:
		payday += DAY
		for id: String in owned:
			if owned[id].manager:
				paid += int(float(owned[id].till) * (1.0 - float(DATA.MANAGER.cut)))
				owned[id].till = 0.0
	return paid


## Une journée ordinaire : on joue.
func play(seconds: float, share := Callable()) -> int:
	awake += seconds
	return work(seconds, share)


## Le temps saute (sommeil, bus) : jamais plus que ce qu'on a joué depuis le dernier saut.
func skip(seconds: float, share := Callable()) -> int:
	var t := minf(seconds, awake)
	awake -= t
	return work(t, share)


## La caisse est-elle pleine (elle ne gagne plus rien) ?
func full(id: String, share := 1.0) -> bool:
	return owned.has(id) and not owned[id].manager and float(owned[id].till) >= income(id, share) * DATA.TILL_DAYS - 1.0


## Ce que valent les commerces (prix, travaux) et ce qui dort dedans.
func worth() -> int:
	var sum := 0
	for id: String in owned:
		sum += int(DATA.BUSINESSES[id].price) + int(owned[id].till) + int(owned[id].stock)
		for k in range(1, int(owned[id].level) + 1):
			sum += DATA.level_cost(id, k)
	return sum


func day_total() -> int:
	var sum := 0.0
	for id: String in owned:
		sum += income(id)
	return int(sum)


## Nouveau titre atteint : renvoie son rang, -1 sinon.
func promote(fortune: int) -> int:
	var r := DATA.rank_of(fortune)
	if r <= rank:
		return -1
	rank = r
	return r


## Amende à l'arrestation : selon les étoiles, sur l'argent propre, plafonnée.
static func fine(stars: int, clean: int) -> int:
	return mini(int(DATA.FINES[clampi(stars, 0, DATA.FINES.size() - 1)]), int(clean * DATA.FINE_SHARE))


func to_save() -> Dictionary:
	return {"owned": owned.duplicate(true), "awake": awake, "payday": payday, "rank": rank}


## d : déjà nettoyé par SaveManager.
func from_save(d: Dictionary) -> void:
	owned = d.get("owned", {}).duplicate(true)
	awake = float(d.get("awake", 0.0))
	payday = float(d.get("payday", DAY))
	rank = int(d.get("rank", 0))


## Relit une sauvegarde : commerces connus, nombres sensés.
static func clean(raw) -> Dictionary:
	var out := {"owned": {}, "awake": 0.0, "payday": DAY, "rank": 0}
	if not raw is Dictionary:
		return out
	var num := func(d: Dictionary, k: String, top: float) -> float:
		var v = d.get(k)
		return clampf(float(v), 0.0, top) if (v is float or v is int) and is_finite(float(v)) else 0.0
	if raw.get("owned") is Dictionary:
		for id in raw.owned:
			var o = raw.owned[id]
			if id is String and known(id) and o is Dictionary:
				out.owned[id] = {"level": int(num.call(o, "level", DATA.LEVELS.size() - 1)), "manager": o.get("manager") == true,
					"till": num.call(o, "till", 1e7), "stock": num.call(o, "stock", 1e7), "hide": num.call(o, "hide", DATA.HIDE_WAIT)}
	out.awake = num.call(raw, "awake", 1e6)
	out.payday = maxf(1.0, num.call(raw, "payday", DAY)) if raw.has("payday") else DAY
	out.rank = int(num.call(raw, "rank", DATA.RANKS.size() - 1))
	return out
