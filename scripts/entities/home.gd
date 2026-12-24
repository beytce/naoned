class_name Home
extends RefCounted
## Le studio du joueur (étape 19) : acheté une fois pour toutes (data/home.gd). On y dort (le temps
## passe, la santé revient, la police perd la trace), on range armes et butin dans le coffre-fort
## (jamais perdus), on se change avec ses vêtements, et une voiture garée sur sa place est gardée
## (Vehicle.kind « home », sauvegardée avec les autres voitures).
## Logique seule : game.gd ouvre les menus, WorldBuilder et ShopDoors dessinent.

const DATA := preload("res://data/home.gd")
## Portée des meubles (m) : on agit en étant tout près.
const REACH := 1.6

var it: Dictionary = {}
var def: Dictionary = {}
var owned := false
## Coffre-fort : armes (id → balles), butin des casses.
var stash := {"weapons": {}, "loot": {"jewels": 0, "cash": 0, "gold": 0}, "gold_piles": 0, "dirty": 0}


func _init(world: ZoneWorld) -> void:
	for i in world.interiors:
		if i.def.get("home", false):
			it = i
			def = i.def
			break


func enabled() -> bool:
	return not def.is_empty()


func key() -> String:
	return String(def.id) + ":home_door"


## Achat : "" si c'est fait, sinon la raison du refus.
func buy(player: Player) -> String:
	if owned:
		return "Il est déjà à toi."
	if not player.pay(int(def.price), true):
		return ("Il manque %d € d'argent propre : le notaire ne prend rien d'autre." if player.purse() >= int(def.price) else "Il te manque %d €.") % (int(def.price) - player.money)
	owned = true
	return ""


## Centre d'un meuble du studio (bed, wardrobe, safe…).
func spot(kind: String) -> Vector2:
	for f: Dictionary in def.get("furniture", []):
		if f.kind == kind:
			return Vector2(f.x + f.w / 2.0, f.y + f.h / 2.0)
	return Vector2.INF


## Le meuble à portée de p ("" si aucun) : on peut s'en servir.
func furniture_at(p: Vector2) -> String:
	if not owned:
		return ""
	for kind in ["bed", "wardrobe", "safe"]:
		for f: Dictionary in def.furniture:
			if f.kind == kind and Rect2(f.x, f.y, f.w, f.h).grow(REACH * 0.6).has_point(p):
				return kind
	return ""


func inside(p: Vector2) -> bool:
	return enabled() and (it.inner as Rect2).has_point(p)


## La place de garage (où garer la voiture qu'on veut garder).
func bay() -> Rect2:
	var b: Dictionary = def.garage.bay
	return Rect2(b.x, b.y, b.w, b.h)


func in_bay(v: Vehicle) -> bool:
	return owned and v != null and (not v.two_wheels or v.motorbike) and not v.wrecked and bay().has_point(v.pos2)


## Heures de sommeil jusqu'au prochain réveil (7 h ou 20 h).
static func sleep_hours(hour: float) -> float:
	var best := 99.0
	for w: float in DATA.WAKE_HOURS:
		var d := fposmod(w - hour, 24.0)
		if d < 0.5:
			d += 24.0
		best = minf(best, d)
	return best


## Ranger une arme (avec ses balles) dans le coffre.
func store_weapon(player: Player, id: String) -> bool:
	if id == "fists" or not player.owns(id):
		return false
	stash.weapons[id] = int(stash.weapons.get(id, 0)) + int(player.ammo.get(id, 0))
	player.weapons.erase(id)
	player.ammo.erase(id)
	if player.weapon == id:
		player.weapon = "fists"
	return true


func take_weapon(player: Player, id: String) -> bool:
	if not stash.weapons.has(id):
		return false
	player.give_weapon(id, int(stash.weapons[id]))
	stash.weapons.erase(id)
	return true


func store_loot(player: Player) -> int:
	var had := player.loot_total()
	for k in ["jewels", "cash", "gold"]:
		stash.loot[k] = int(stash.loot[k]) + int(player.loot[k])
	stash.gold_piles = int(stash.gold_piles) + player.gold_piles
	player.loot = {"jewels": 0, "cash": 0, "gold": 0}
	player.gold_piles = 0
	return had


## Argent sale (étape 37) : tout ranger, ou tout reprendre.
func move_dirty(player: Player, store: bool) -> void:
	if store:
		stash.dirty = int(stash.get("dirty", 0)) + player.dirty
		player.dirty = 0
	else:
		player.dirty += int(stash.get("dirty", 0))
		stash.dirty = 0


## Reprendre le butin (autant que le sac en contient ; le reste attend dans le coffre).
func take_loot(player: Player) -> int:
	var taken := 0
	for k in ["cash", "jewels", "gold"]:
		var v := mini(int(stash.loot[k]), player.bag_room())
		if v <= 0:
			continue
		player.loot[k] = int(player.loot[k]) + v
		stash.loot[k] = int(stash.loot[k]) - v
		taken += v
		if k == "gold":
			var piles := int(stash.gold_piles)
			var moved := piles if int(stash.loot.gold) == 0 else mini(piles, maxi(1, piles * v / maxi(1, v + int(stash.loot.gold))))
			player.gold_piles += moved
			stash.gold_piles = piles - moved
	return taken


func stash_loot() -> int:
	return int(stash.loot.jewels) + int(stash.loot.cash) + int(stash.loot.gold)


func snapshot() -> Dictionary:
	return {"owned": owned, "stash": stash.duplicate(true)}


func apply_save(d: Dictionary) -> void:
	if d.is_empty():
		return
	owned = bool(d.get("owned", false))
	var s: Dictionary = d.get("stash", {})
	stash = {"weapons": s.get("weapons", {}).duplicate(), "loot": {"jewels": 0, "cash": 0, "gold": 0}, "gold_piles": int(s.get("gold_piles", 0)), "dirty": int(s.get("dirty", 0))}
	for k in ["jewels", "cash", "gold"]:
		stash.loot[k] = int(s.get("loot", {}).get(k, 0))
